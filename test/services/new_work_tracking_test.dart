import 'dart:io';

import 'package:avaca/core/database.dart';
import 'package:avaca/models/new_work_tracking.dart';
import 'package:avaca/models/scrape_source_settings.dart';
import 'package:avaca/models/scrape_work_category.dart';
import 'package:avaca/models/scraped_actress_details.dart';
import 'package:avaca/models/work.dart';
import 'package:avaca/models/work_scrape_options.dart';
import 'package:avaca/services/catalog/confirmed_catalog_source.dart';
import 'package:avaca/services/javbus/work_image_downloader.dart';
import 'package:avaca/services/new_work_tracking_repository.dart';
import 'package:avaca/services/scrape/scrape_models.dart';
import 'package:avaca/services/scrape/scrape_source.dart';
import 'package:avaca/services/works_scrape_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory directory;
  late AppDatabase db;
  late NewWorkTrackingRepository repository;

  setUp(() async {
    sqfliteFfiInit();
    directory = await Directory.systemTemp.createTemp('avaca_tracking_');
    db = AppDatabase.forTesting(
      baseDir: directory.path,
      databaseFactory: databaseFactoryFfi,
    );
    await db.init();
    repository = NewWorkTrackingRepository(db: db);
  });

  tearDown(() async {
    await db.close();
    await directory.delete(recursive: true);
  });

  Future<int> addActress(String name) async {
    await db.addActress(name: name, mainType: '有碼', imgPath: '');
    final rows = await db.getAllActresses();
    return rows.firstWhere((row) => row['name'] == name)['id'] as int;
  }

  Future<void> linkWork(int actressId, String code) => db.upsertActressWork(
    actressId: actressId,
    work: Work(code: code, title: 'title $code', releaseDate: '2026-01-01'),
  );

  test('batch percent counts settled actresses over the total', () async {
    final a = await addActress('甲');
    final b = await addActress('乙');
    final batch = await repository.createBatch([
      (actressId: a, actressName: '甲'),
      (actressId: b, actressName: '乙'),
    ]);
    expect(batch.percent, 0);
    expect(batch.totalCount, 2);

    final item = batch.items.firstWhere((item) => item.actressId == a);
    await repository.updateItem(
      item.copyWith(state: TrackingItemState.completed),
    );
    final reloaded = await repository.latestBatch();
    expect(reloaded!.settledCount, 1);
    expect(reloaded.percent, 50);
  });

  test(
    'interrupted batch recovers as paused with the running item pending',
    () async {
      final a = await addActress('甲');
      final batch = await repository.createBatch([
        (actressId: a, actressName: '甲'),
      ]);
      await repository.updateItem(
        batch.items.single.copyWith(
          state: TrackingItemState.running,
          jobId: 'job-1',
          baselineCodes: const ['OLD-001'],
        ),
      );

      final interrupted = await repository.recoverInterruptedBatch();
      expect(interrupted.single.actressId, a);
      expect(interrupted.single.jobId, 'job-1');
      expect(interrupted.single.baselineCodes, ['OLD-001']);

      final recovered = await repository.latestBatch();
      expect(recovered!.state, TrackingBatchState.paused);
      expect(recovered.state.isResumable, isTrue);
      expect(recovered.items.single.state, TrackingItemState.pending);
      expect(recovered.items.single.jobId, isNull);
    },
  );

  test('inbox diff counts newly linked works, including ones known via '
      'another actress, and skips dismissed codes', () async {
    final a = await addActress('甲');
    final b = await addActress('乙');
    await linkWork(a, 'OLD-001');
    await linkWork(b, 'SHARED-001');
    final baseline = await repository.linkedCodes(a);

    await linkWork(a, 'NEW-001');
    await linkWork(a, 'SHARED-001');
    await linkWork(a, 'DISMISSED-001');
    // Dismiss DISMISSED-001 before it is ever collected.
    final database = await db.database;
    await database.insert('new_work_ignores', {
      'actress_id': a,
      'code': 'DISMISSED-001',
      'created_at': DateTime.now().toUtc().toIso8601String(),
    });

    final added = await repository.collectNewWorks(
      actressId: a,
      baselineCodes: baseline,
      batchId: 'batch-1',
    );
    expect(added, 2);
    final inbox = await repository.listInbox();
    expect(inbox.map((entry) => entry.code).toSet(), {'NEW-001', 'SHARED-001'});
    expect(await repository.unseenCount(), 2);

    // Collecting again with the same baseline adds nothing twice.
    expect(
      await repository.collectNewWorks(
        actressId: a,
        baselineCodes: baseline,
        batchId: 'batch-1',
      ),
      0,
    );
  });

  test('dismissed work never reappears, even after the work is deleted and '
      'rediscovered', () async {
    final a = await addActress('甲');
    await linkWork(a, 'NEW-001');
    await repository.collectNewWorks(
      actressId: a,
      baselineCodes: const [],
      batchId: 'batch-1',
    );
    final entry = (await repository.listInbox()).single;
    await repository.dismiss(entry);
    expect(await repository.listInbox(), isEmpty);
    expect(await repository.knownCodeKeys(a), contains('NEW-001'));

    // Delete the work entirely, then rediscover and re-link it.
    final database = await db.database;
    await database.delete('works', where: 'code = ?', whereArgs: ['NEW-001']);
    await linkWork(a, 'NEW-001');
    final added = await repository.collectNewWorks(
      actressId: a,
      baselineCodes: const [],
      batchId: 'batch-2',
    );
    expect(added, 0);
    expect(await repository.listInbox(), isEmpty);
  });

  test('seen state, mark all seen, and clear seen', () async {
    final a = await addActress('甲');
    await linkWork(a, 'NEW-001');
    await linkWork(a, 'NEW-002');
    await repository.collectNewWorks(
      actressId: a,
      baselineCodes: const [],
      batchId: 'batch-1',
    );
    final inbox = await repository.listInbox();
    await repository.markSeen(inbox.first.id);
    expect(await repository.unseenCount(), 1);
    await repository.markAllSeen();
    expect(await repository.unseenCount(), 0);
    await repository.clearSeen();
    expect(await repository.listInbox(), isEmpty);
  });

  test('tracking scrape pages until an all-known page and only fetches '
      'details for unknown works', () async {
    final a = await addActress('甲');
    await linkWork(a, 'OLD-001');
    await linkWork(a, 'OLD-002');
    final source = _PagedSource(
      pages: const [
        ['NEW-001', 'OLD-001'],
        ['OLD-002'],
        ['OLD-003'],
      ],
    );
    final service = WorksScrapeService(
      db: db,
      sources: {source.id: source},
      workImageDownloader: _NoImageDownloader(),
      actressImageDownloader: _NoPortraitDownloader(),
    );
    addTearDown(service.close);

    final result = await service.scrape(
      actressId: a,
      actressName: '甲',
      options: const WorkScrapeOptions(
        syncDetails: false,
        replaceActressImageByGroup: {
          ScrapeWorksGroup.japanese: false,
          ScrapeWorksGroup.fc2: false,
          ScrapeWorksGroup.western: false,
        },
        trackingCheck: true,
      ),
      sourceSettings: const ScrapeSourceSettings(
        worksSources: [ScrapeSourceId.javbus],
      ),
    );

    expect(result.cancelled, isFalse);
    // Page 2 is all known, so page 3 is never read.
    expect(source.pagesRead, 2);
    // Known works get no detail fetch; only the new candidate does.
    expect(source.detailRequests, ['NEW-001']);
    final codes = await repository.linkedCodes(a);
    expect(codes, containsAll(['OLD-001', 'OLD-002', 'NEW-001']));
    expect(codes, isNot(contains('OLD-003')));
  });

  test('tracking scrape treats dismissed works as known', () async {
    final a = await addActress('甲');
    final database = await db.database;
    await database.insert('new_work_ignores', {
      'actress_id': a,
      'code': 'GONE-001',
      'created_at': DateTime.now().toUtc().toIso8601String(),
    });
    final source = _PagedSource(
      pages: const [
        ['GONE-001'],
        ['NEW-001'],
      ],
    );
    final service = WorksScrapeService(
      db: db,
      sources: {source.id: source},
      workImageDownloader: _NoImageDownloader(),
      actressImageDownloader: _NoPortraitDownloader(),
    );
    addTearDown(service.close);

    await service.scrape(
      actressId: a,
      actressName: '甲',
      options: const WorkScrapeOptions(
        syncDetails: false,
        replaceActressImageByGroup: {
          ScrapeWorksGroup.japanese: false,
          ScrapeWorksGroup.fc2: false,
          ScrapeWorksGroup.western: false,
        },
        trackingCheck: true,
      ),
      sourceSettings: const ScrapeSourceSettings(
        worksSources: [ScrapeSourceId.javbus],
      ),
    );

    // First page is only the dismissed work: paging stops, nothing saved.
    expect(source.pagesRead, 1);
    expect(source.detailRequests, isEmpty);
    expect(await repository.linkedCodes(a), isEmpty);
  });

  test('excluded works are known under the same category settings and '
      're-evaluated when settings change', () async {
    final a = await addActress('甲');
    const options = WorkScrapeOptions(
      selectedCategories: [ScrapeWorkCategory.single],
      trackingCheck: true,
    );
    await repository.recordSeenExcluded(
      actressId: a,
      code: 'EXC-001',
      settingsKey: trackingSeenSettingsKey(
        options: options,
        worksSources: const [ScrapeSourceId.javbus],
        evidenceSources: const [],
      ),
    );
    final same = await repository.knownCodeKeys(
      a,
      options: options,
      worksSources: const [ScrapeSourceId.javbus],
    );
    expect(same, contains('EXC-001'));
    final changed = await repository.knownCodeKeys(
      a,
      options: const WorkScrapeOptions(
        selectedCategories: [
          ScrapeWorkCategory.single,
          ScrapeWorkCategory.retrospective,
        ],
        trackingCheck: true,
      ),
      worksSources: const [ScrapeSourceId.javbus],
    );
    expect(changed, isNot(contains('EXC-001')));
  });

  test(
    'past job exclusions seed the known set under matching settings',
    () async {
      final a = await addActress('甲');
      final database = await db.database;
      final now = DateTime.now().toUtc().toIso8601String();
      await database.insert('scrape_jobs', {
        'id': 'past-job',
        'actress_id': a,
        'actress_name_snapshot': '甲',
        'state': 'succeeded',
        'phase': 'completed',
        'options_snapshot': const WorkScrapeOptions(
          selectedCategories: [ScrapeWorkCategory.single],
        ).encode(),
        'source_settings_snapshot': const ScrapeSourceSettings(
          worksSources: [ScrapeSourceId.javbus, ScrapeSourceId.avbase],
        ).encode(),
        'rules_version_snapshot': 'test',
        'rules_snapshot': '{}',
        'created_at': now,
        'updated_at': now,
      });
      await database.insert('scrape_job_items', {
        'job_id': 'past-job',
        'canonical_code': 'EXC-002',
        'state': 'excluded',
        'created_at': now,
        'updated_at': now,
      });
      final known = await repository.knownCodeKeys(
        a,
        options: const WorkScrapeOptions(
          selectedCategories: [ScrapeWorkCategory.single],
          trackingCheck: true,
        ),
        worksSources: const [ScrapeSourceId.javbus],
      );
      expect(known, contains('EXC-002'));
      final changed = await repository.knownCodeKeys(
        a,
        options: const WorkScrapeOptions(trackingCheck: true),
        worksSources: const [ScrapeSourceId.javbus],
      );
      expect(changed, isNot(contains('EXC-002')));
    },
  );

  test('tracking scrape records exclusions so the next check stops on '
      'the first page without detail fetches', () async {
    final a = await addActress('甲');
    await linkWork(a, 'OLD-001');
    await linkWork(a, 'OLD-002');
    Future<_PagedSource> run() async {
      final source = _PagedSource(
        pages: const [
          ['EXC-001', 'OLD-001'],
          ['OLD-002'],
        ],
        genresByCode: const {
          'EXC-001': ['総集編'],
        },
      );
      final service = WorksScrapeService(
        db: db,
        sources: {source.id: source},
        workImageDownloader: _NoImageDownloader(),
        actressImageDownloader: _NoPortraitDownloader(),
      );
      addTearDown(service.close);
      final result = await service.scrape(
        actressId: a,
        actressName: '甲',
        options: const WorkScrapeOptions(
          syncDetails: false,
          replaceActressImageByGroup: {
            ScrapeWorksGroup.japanese: false,
            ScrapeWorksGroup.fc2: false,
            ScrapeWorksGroup.western: false,
          },
          selectedCategories: [ScrapeWorkCategory.single],
          trackingCheck: true,
        ),
        sourceSettings: const ScrapeSourceSettings(
          worksSources: [ScrapeSourceId.javbus],
        ),
      );
      expect(result.excluded, source.detailRequests.isEmpty ? 0 : 1);
      return source;
    }

    // First check: EXC-001 is unknown, so paging continues past page 1
    // and its detail is fetched and excluded.
    final first = await run();
    expect(first.pagesRead, 2);
    expect(first.detailRequests, ['EXC-001']);
    expect(await repository.linkedCodes(a), isNot(contains('EXC-001')));

    // Second check: the recorded exclusion makes page 1 all-known.
    final second = await run();
    expect(second.pagesRead, 1);
    expect(second.detailRequests, isEmpty);
  });

  test(
    'confirmed catalog sources (FC2/western) stop after an all-known page',
    () async {
      final source = _FakeCatalogSource(
        pages: const [
          ['FC2-PPV-3000002', 'FC2-PPV-3000001'],
          ['FC2-PPV-3000000'],
          ['FC2-PPV-2999999'],
        ],
      );
      const known = {'FC2-PPV-3000001', 'FC2-PPV-3000000'};
      final works = await source.fetchActressWorks(
        ScrapeActressSearchResult(
          source: source.id,
          name: '甲',
          uri: Uri.parse('https://example.test/performer/1'),
        ),
        firstPage: ScrapeActressPage(
          source: source.id,
          details: const ScrapedActressDetails(name: '甲'),
        ),
        shouldStopAfterPage: (pageWorks) =>
            pageWorks.isNotEmpty &&
            pageWorks.every((work) => known.contains(work.code)),
      );
      expect(source.pagesRead, [1, 2]);
      expect(works.map((work) => work.code), [
        'FC2-PPV-3000002',
        'FC2-PPV-3000001',
        'FC2-PPV-3000000',
      ]);
    },
  );
}

/// A newest-first paged catalog honoring the tracking early stop the same
/// way the real sources do.
final class _PagedSource implements ScrapeSource {
  _PagedSource({required this.pages, this.genresByCode = const {}});

  final List<List<String>> pages;
  final Map<String, List<String>> genresByCode;
  int pagesRead = 0;
  final detailRequests = <String>[];

  @override
  ScrapeSourceId get id => ScrapeSourceId.javbus;

  ScrapeWorkSummary _summary(String code) => ScrapeWorkSummary(
    source: id,
    code: code,
    title: 'title $code',
    detailUri: Uri.parse('https://www.javbus.com/$code'),
    releaseDate: '2026-01-01',
  );

  @override
  Future<List<ScrapeActressSearchResult>> searchActresses(String name) async =>
      [
        ScrapeActressSearchResult(
          source: id,
          name: name,
          uri: Uri.parse('https://www.javbus.com/star/test'),
        ),
      ];

  @override
  Future<ScrapeActressPage> fetchActressPage(
    ScrapeActressSearchResult actress,
  ) async => ScrapeActressPage(
    source: id,
    details: const ScrapedActressDetails(name: '甲'),
    works: pages.first.map(_summary).toList(growable: false),
    pageCount: pages.length,
  );

  @override
  Future<List<ScrapeWorkSummary>> fetchActressWorks(
    ScrapeActressSearchResult actress, {
    required ScrapeActressPage firstPage,
    bool Function()? isCancelled,
    void Function(ScrapeCollectionProgress progress)? onProgress,
    bool Function(List<ScrapeWorkSummary> pageWorks)? shouldStopAfterPage,
  }) async {
    final works = <ScrapeWorkSummary>[];
    for (final page in pages) {
      if (isCancelled?.call() ?? false) break;
      pagesRead++;
      final summaries = page.map(_summary).toList(growable: false);
      works.addAll(summaries);
      onProgress?.call(
        ScrapeCollectionProgress(
          currentPage: pagesRead,
          totalPages: pages.length,
          discovered: works.length,
          newWorks: summaries,
        ),
      );
      if (shouldStopAfterPage?.call(summaries) ?? false) break;
    }
    return works;
  }

  @override
  Future<ScrapeWorkDetails> fetchWorkDetails(ScrapeWorkSummary work) async {
    detailRequests.add(work.code!);
    return ScrapeWorkDetails(
      source: id,
      code: work.code!,
      title: work.title,
      releaseDate: work.releaseDate,
      performers: const [WorkPerformer(name: '甲')],
      genres: genresByCode[work.code] ?? const [],
    );
  }

  @override
  bool acceptsImageUri(Uri uri) => false;

  @override
  void close() {}
}

final class _FakeCatalogSource extends ConfirmedCatalogSource {
  _FakeCatalogSource({required this.pages})
    : super(ScrapeSourceId.fc2db, Uri.parse('https://example.test/p/1'));

  final List<List<String>> pages;
  final pagesRead = <int>[];

  @override
  Future<CatalogWorksPage> readWorksPage(int page) async {
    pagesRead.add(page);
    final codes = pages[page - 1];
    return CatalogWorksPage(
      [
        for (final code in codes)
          ScrapeWorkSummary(
            source: id,
            code: code,
            title: 'title $code',
            detailUri: Uri.parse('https://example.test/works/$code'),
          ),
      ],
      nextPage: page < pages.length ? page + 1 : null,
      lastPage: pages.length,
    );
  }

  @override
  Future<ScrapeWorkDetails> fetchWorkDetails(ScrapeWorkSummary work) =>
      throw UnimplementedError();

  @override
  bool acceptsImageUri(Uri uri) => false;

  @override
  void close() {}
}

class _NoImageDownloader extends WorkImageDownloader {
  _NoImageDownloader() : super(transport: _NoBinaryTransport());
}

final class _NoBinaryTransport implements BinaryTransport {
  @override
  Future<BinaryResponse> get(Uri uri) =>
      throw StateError('unexpected binary request: $uri');
}

final class _NoPortraitDownloader implements ActressImageDownloader {
  @override
  Future<String> download(Uri uri, String targetPath) =>
      throw StateError('unexpected portrait download: $uri');
}
