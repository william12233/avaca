import 'dart:io';
import 'dart:typed_data';

import 'package:avaca/core/database.dart';
import 'package:avaca/models/scrape_source_settings.dart';
import 'package:avaca/models/scrape_work_category.dart';
import 'package:avaca/models/scraped_actress_details.dart';
import 'package:avaca/models/work_scrape_options.dart';
import 'package:avaca/services/catalog/fc2_source.dart';
import 'package:avaca/services/catalog/public_western_catalog.dart';
import 'package:avaca/services/javbus/work_image_downloader.dart';
import 'package:avaca/services/javbus/work_image_policy.dart';
import 'package:avaca/services/javbus/work_image_route_resolver.dart';
import 'package:avaca/services/javbus/javbus_verification.dart';
import 'package:avaca/services/scrape/scrape_models.dart';
import 'package:avaca/services/scrape/scrape_source.dart';
import 'package:avaca/services/scrape_run_observer.dart';
import 'package:avaca/services/scrape/work_code_canonicalizer.dart';
import 'package:avaca/services/works_scrape_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as image;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test(
    'fills a missing portrait and uses a secondary profile for missing data',
    () async {
      sqfliteFfiInit();
      final directory = await Directory.systemTemp.createTemp(
        'avaca_profile_fallback_',
      );
      final db = AppDatabase.forTesting(
        baseDir: directory.path,
        databaseFactory: databaseFactoryFfi,
      );
      await db.init();
      addTearDown(() async {
        await db.close();
        await directory.delete(recursive: true);
      });
      await db.addActress(
        name: '河北彩花',
        mainType: '有碼',
        imgPath: '${directory.path}/missing.jpg',
      );
      final actress = (await db.getAllActresses()).single['id'] as int;
      final avatar = Uri.parse('https://av-wiki.net/profile.jpg');
      final primary = _FakeScrapeSource(
        id: ScrapeSourceId.avwiki,
        detailBirthDate: '1999-04-24',
        detailAvatarUrl: avatar,
        works: [],
        detailsByCode: {},
      );
      var searches = 0;
      final secondary = _FakeScrapeSource(
        id: ScrapeSourceId.avbase,
        detailBirthDate: '1999-01-01',
        detailCup: 'E',
        beforeSearch: () async {
          searches++;
        },
        works: [],
        detailsByCode: {},
      );
      final downloader = _RecordingPortraitDownloader();
      final service = WorksScrapeService(
        db: db,
        sources: {primary.id: primary, secondary.id: secondary},
        actressImageDownloader: downloader,
      );
      addTearDown(service.close);
      Future<WorksScrapeResult> scrape() => service.scrape(
        actressId: actress,
        actressName: '河北彩花',
        options: const WorkScrapeOptions(),
        sourceSettings: const ScrapeSourceSettings(
          worksSources: [ScrapeSourceId.avwiki],
        ),
      );
      final result = await scrape();
      final saved = (await db.getActressById(actress))!;
      expect(saved['birth_date'], '1999-04-24');
      expect(saved['cup'], 'E');
      expect(File(saved['img_path'] as String).existsSync(), isTrue);
      expect(result.actressImageStatus, ActressImageSyncStatus.replaced);
      expect(downloader.requested, [avatar]);
      expect(searches, 1);
      await scrape();
      expect(downloader.requested, [avatar]);
      expect(
        (await db.getActressById(actress))?['img_path'],
        saved['img_path'],
      );
    },
  );

  test('mixed scrape jobs only replace portraits from enabled groups', () async {
    sqfliteFfiInit();
    final directory = await Directory.systemTemp.createTemp(
      'avaca_group_portraits_',
    );
    final db = AppDatabase.forTesting(
      baseDir: directory.path,
      databaseFactory: databaseFactoryFfi,
    );
    await db.init();
    addTearDown(() async {
      await db.close();
      await directory.delete(recursive: true);
    });
    const japanese = ScrapeWorksGroup.japanese;
    const fc2 = ScrapeWorksGroup.fc2;
    const western = ScrapeWorksGroup.western;
    const japaneseSource = ScrapeSourceId.avwiki;
    const fc2Source = ScrapeSourceId.fc2db;
    final japanesePortrait = Uri.parse('https://av-wiki.net/profile.jpg');
    final seedImage = image.encodePng(image.Image(width: 16, height: 16));
    const settings = ScrapeSourceSettings(
      worksSources: [japaneseSource, fc2Source, perverzijaSource],
      confirmedPerformers: {fc2Source: '3', perverzijaSource: 'example'},
    );
    final scenarios = [
      (name: 'legacy', rules: null, japaneseImage: false, expected: 'original'),
      (
        name: 'all off',
        rules: {japanese: false, fc2: false, western: false},
        japaneseImage: true,
        expected: 'original',
      ),
      (
        name: 'fc2 only',
        rules: {japanese: false, fc2: true, western: false},
        japaneseImage: true,
        expected: 'fc2',
      ),
      (
        name: 'western fallback',
        rules: {japanese: true, fc2: false, western: true},
        japaneseImage: false,
        expected: 'western',
      ),
      (
        name: 'japanese first',
        rules: {japanese: true, fc2: true, western: true},
        japaneseImage: true,
        expected: 'japanese',
      ),
    ];
    for (final scenario in scenarios) {
      final name = 'Performer ${scenario.name}';
      final seed = File('${directory.path}/${scenario.name}.png');
      await seed.writeAsBytes(seedImage);
      await db.addActress(
        name: name,
        mainType: '有碼,FC2,Western',
        imgPath: seed.path,
      );
      final actress = (await db.getAllActresses()).singleWhere(
        (row) => row['name'] == name,
      );
      final originalPath = actress['img_path'];
      final downloaded = <String>[];
      final portraitDownloader = _RecordingPortraitDownloader();
      await http.runWithClient(
        () async {
          final service = WorksScrapeService(
            db: db,
            actressImageDownloader: portraitDownloader,
            sources: {
              japaneseSource: _FakeScrapeSource(
                id: japaneseSource,
                detailBirthDate: '1999-01-01',
                detailAvatarUrl: scenario.japaneseImage
                    ? japanesePortrait
                    : null,
                works: [],
                detailsByCode: {},
              ),
              fc2Source: Fc2Source(Fc2CatalogClient(), fc2Source, '3'),
              perverzijaSource: PerverzijaSource(
                PublicWesternCatalogClient(perverzijaSource),
                'example',
              ),
            },
          );
          try {
            final result = await service.scrape(
              actressId: actress['id'] as int,
              actressName: name,
              sourceSettings: settings,
              options: WorkScrapeOptions(
                syncDetails: false,
                replaceActressImage: scenario.rules == null,
                replaceActressImageByGroup: scenario.rules,
              ),
            );
            final updated = await db.getActressById(actress['id'] as int);
            if (scenario.expected == 'original') {
              expect(updated?['img_path'], originalPath, reason: scenario.name);
            } else {
              expect(
                result.actressImageStatus,
                ActressImageSyncStatus.replaced,
                reason: scenario.name,
              );
              expect(updated?['img_path'], isNot(originalPath));
            }
          } finally {
            service.close();
          }
        },
        () => MockClient((request) async {
          switch (request.url.path) {
            case '/actress/3/':
              return http.Response(
                '<main><h1>$name</h1><img class="w-24 h-24 rounded-full object-cover" src="https://img.fc2db.net/fc2.png"></main>',
                200,
              );
            case '/v1/performers/example':
              return http.Response(
                '{"data":{"slug":"example","image":"https://db.perverzija.com/western.png"}}',
                200,
              );
            case '/v1/performers/example/scenes':
              return http.Response(
                '{"meta":{"page":1,"pages":1},"data":[]}',
                200,
              );
            case '/fc2.png':
            case '/western.png':
              downloaded.add(request.url.path);
              return http.Response.bytes(
                image.encodePng(image.Image(width: 80, height: 96)),
                200,
              );
            default:
              return http.Response('', 404);
          }
        }),
      );
      expect(downloaded, switch (scenario.expected) {
        'fc2' => ['/fc2.png'],
        'western' => ['/western.png'],
        _ => isEmpty,
      }, reason: scenario.name);
      expect(
        portraitDownloader.requested,
        scenario.expected == 'japanese' ? [japanesePortrait] : isEmpty,
      );
    }
  });

  test('keeps image failures separate and unique from work failures', () async {
    final directory = await Directory.systemTemp.createTemp(
      'avaca_canonical_image_failure_test_',
    );
    final database = AppDatabase.forTesting(
      baseDir: directory.path,
      databaseFactory: databaseFactoryFfi,
    );
    addTearDown(() async {
      await database.close();
      await directory.delete(recursive: true);
    });
    await database.init();
    await database.addActress(name: '河北彩花');
    final actressId =
        (await (await database.database).query('actresses')).single['id']
            as int;
    final source = _FakeScrapeSource(
      id: ScrapeSourceId.avwiki,
      detailBirthDate: '1999-01-01',
      works: [
        ScrapeWorkSummary(
          source: ScrapeSourceId.avwiki,
          code: 'SSIS-875',
          title: 'SSIS 875',
          detailUri: Uri.parse('https://av-wiki.net/ssis875.html'),
        ),
      ],
      detailsByCode: {
        'SSIS-875': const ScrapeWorkDetails(
          source: ScrapeSourceId.avwiki,
          code: 'SSIS-875',
          title: 'SSIS 875 detail',
          performerCount: 1,
        ),
      },
    );
    final service = WorksScrapeService(
      db: database,
      sources: {ScrapeSourceId.avwiki: source},
      workImageDownloader: _FailingWorkImageDownloader(),
      imageDirectory: directory.path,
    );

    final result = await service.scrape(
      actressId: actressId,
      actressName: '河北彩花',
      options: const WorkScrapeOptions(syncDetails: false),
      sourceSettings: const ScrapeSourceSettings(
        actressDetailsSource: ScrapeSourceId.avwiki,
        worksSources: [ScrapeSourceId.avwiki],
      ),
    );

    expect(result.saved, 1);
    expect(result.failed, 0);
    expect(result.failedWorks, isEmpty);
    expect(result.imageFailures, hasLength(1));
    expect(result.imageFailures.single.code, 'SSIS-875');
    expect(
      result.imageFailures.single.variants,
      containsAll([WorkImageVariant.card, WorkImageVariant.detail]),
    );
  });

  test('details-only source cannot mask a failed works source', () async {
    final directory = await Directory.systemTemp.createTemp(
      'avaca_multi_source_failure_state_test_',
    );
    final database = AppDatabase.forTesting(
      baseDir: directory.path,
      databaseFactory: databaseFactoryFfi,
    );
    addTearDown(() async {
      await database.close();
      await directory.delete(recursive: true);
    });
    await database.init();
    await database.addActress(name: '河北彩花');
    final actressId =
        (await (await database.database).query('actresses')).single['id']
            as int;

    final avwiki = _FakeScrapeSource(
      id: ScrapeSourceId.avwiki,
      detailBirthDate: '1999-01-01',
      works: const [],
      detailsByCode: const {},
    );
    final javbus = _FakeScrapeSource(
      id: ScrapeSourceId.javbus,
      detailBirthDate: '1999-01-01',
      works: const [],
      detailsByCode: const {},
      failWorks: true,
    );
    final service = WorksScrapeService(
      db: database,
      sources: {ScrapeSourceId.avwiki: avwiki, ScrapeSourceId.javbus: javbus},
      workImageDownloader: _FakeWorkImageDownloader(),
      imageDirectory: directory.path,
    );

    await expectLater(
      service.scrape(
        actressId: actressId,
        actressName: '河北彩花',
        options: const WorkScrapeOptions(),
        sourceSettings: const ScrapeSourceSettings(
          actressDetailsSource: ScrapeSourceId.avwiki,
          worksSources: [ScrapeSourceId.javbus],
        ),
      ),
      throwsA(isA<WorksScrapeException>()),
    );
  });

  test(
    'new scraper collapses V T VT editions and fetches the ordinary page',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'avaca_special_edition_code_test_',
      );
      final database = AppDatabase.forTesting(
        baseDir: directory.path,
        databaseFactory: databaseFactoryFfi,
      );
      addTearDown(() async {
        await database.close();
        await directory.delete(recursive: true);
      });
      await database.init();
      await database.addActress(name: '小湊よつ葉');
      final actressId =
          (await (await database.database).query('actresses')).single['id']
              as int;
      final specialUri = Uri.parse('https://www.javbus.com/START-053-VT');
      final ordinaryUri = Uri.parse('https://www.javbus.com/START-053');
      final source = _FakeScrapeSource(
        id: ScrapeSourceId.javbus,
        detailBirthDate: '1997-01-01',
        works: [
          ScrapeWorkSummary(
            source: ScrapeSourceId.javbus,
            code: 'START-053-VT',
            title: '特典版',
            detailUri: specialUri,
          ),
          ScrapeWorkSummary(
            source: ScrapeSourceId.javbus,
            code: 'START-053',
            title: '一般版',
            detailUri: ordinaryUri,
          ),
        ],
        detailsByCode: const {},
        detailsByUri: {
          specialUri.toString(): const ScrapeWorkDetails(
            source: ScrapeSourceId.javbus,
            code: 'START-053-VT',
            rawCode: 'START-053-VT',
            title: '特典版',
            performerCount: 1,
          ),
          ordinaryUri.toString(): const ScrapeWorkDetails(
            source: ScrapeSourceId.javbus,
            code: 'START-053',
            rawCode: 'START-053',
            title: '一般版',
            performerCount: 1,
          ),
        },
      );
      final service = WorksScrapeService(
        db: database,
        sources: {ScrapeSourceId.javbus: source},
        workImageDownloader: _FakeWorkImageDownloader(),
        imageDirectory: directory.path,
      );

      final result = await service.scrape(
        actressId: actressId,
        actressName: '小湊よつ葉',
        options: const WorkScrapeOptions(syncDetails: false),
        sourceSettings: const ScrapeSourceSettings(
          actressDetailsSource: ScrapeSourceId.javbus,
          worksSources: [ScrapeSourceId.javbus],
        ),
      );

      expect(result.saved, 1);
      expect(source.detailUris, [ordinaryUri.toString()]);
      expect(
        (await database.getWorksForActress(actressId)).single['code'],
        'START-053',
      );
      expect(
        (await database.getWorksForActress(actressId)).single['title'],
        '一般版',
      );
    },
  );

  test(
    'unions source-scoped catalog evidence before the final decision',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'avaca_catalog_evidence_union_test_',
      );
      final database = AppDatabase.forTesting(
        baseDir: directory.path,
        databaseFactory: databaseFactoryFfi,
      );
      addTearDown(() async {
        await database.close();
        await directory.delete(recursive: true);
      });
      await database.init();
      await database.addActress(name: '新井リマ');
      final actressId =
          (await (await database.database).query('actresses')).single['id']
              as int;

      final javbus = _FakeScrapeSource(
        id: ScrapeSourceId.javbus,
        detailBirthDate: '2000-01-01',
        works: [
          ScrapeWorkSummary(
            source: ScrapeSourceId.javbus,
            code: 'MIZD-270',
            title: '普通作品名',
            detailUri: Uri.parse('https://www.javbus.com/MIZD-270'),
          ),
        ],
        detailsByCode: const {
          'MIZD-270': ScrapeWorkDetails(
            source: ScrapeSourceId.javbus,
            code: 'MIZD-270',
            title: '普通作品名',
            performerCount: 1,
          ),
        },
      );
      final avbase = _FakeScrapeSource(
        id: ScrapeSourceId.avbase,
        detailBirthDate: '2000-01-01',
        works: [
          ScrapeWorkSummary(
            source: ScrapeSourceId.avbase,
            code: 'MIZD-270',
            title: '普通作品名',
            detailUri: Uri.parse(
              'https://www.avbase.net/works/moodyz:MIZD-270',
            ),
            catalogEvidence: const [
              ScrapeCatalogWorkEvidence(
                source: ScrapeSourceId.avbase,
                code: 'MIZD-270',
                title: '普通作品名',
                manufacturer: 'MOODYZ',
                series: 'MOODYZ BEST',
              ),
            ],
          ),
        ],
        detailsByCode: const {
          'MIZD-270': ScrapeWorkDetails(
            source: ScrapeSourceId.avbase,
            code: 'MIZD-270',
            title: '普通作品名',
          ),
        },
      );
      final observer = _RecordingScrapeObserver();
      final service = WorksScrapeService(
        db: database,
        sources: {ScrapeSourceId.javbus: javbus, ScrapeSourceId.avbase: avbase},
        workImageDownloader: _FakeWorkImageDownloader(),
        imageDirectory: directory.path,
      );

      final result = await service.scrape(
        actressId: actressId,
        actressName: '新井リマ',
        options: const WorkScrapeOptions(
          syncDetails: false,
          selectedCategories: [ScrapeWorkCategory.retrospective],
        ),
        sourceSettings: const ScrapeSourceSettings(
          actressDetailsSource: ScrapeSourceId.javbus,
          worksSources: [ScrapeSourceId.javbus, ScrapeSourceId.avbase],
        ),
        observer: observer,
      );

      expect(result.saved, 1);
      expect(result.excluded, 0);
      expect(result.review, 0);
      expect(javbus.detailRequests, ['MIZD-270']);
      expect(avbase.detailRequests, ['MIZD-270']);
      expect(
        result.sourceResults[ScrapeSourceId.javbus]?.state,
        ScrapeSourceRunState.success,
      );
      expect(
        result.sourceResults[ScrapeSourceId.avbase]?.state,
        ScrapeSourceRunState.success,
      );
      expect(observer.outcomes, hasLength(1));
      final metadata = observer.outcomes.single.metadata;
      expect(metadata['finalAction'], 'keep');
      expect(metadata['categoryEvidenceState'], 'matched');
      expect(metadata['evidenceSources'], containsAll(['javbus', 'avbase']));
      expect(metadata['primarySource'], 'javbus');
    },
  );

  test('escalates suspicion-only family evidence to the next source', () async {
    final directory = await Directory.systemTemp.createTemp(
      'avaca_provisional_evidence_escalation_test_',
    );
    final database = AppDatabase.forTesting(
      baseDir: directory.path,
      databaseFactory: databaseFactoryFfi,
    );
    addTearDown(() async {
      await database.close();
      await directory.delete(recursive: true);
    });
    await database.init();
    await database.addActress(name: '沢北みなみ');
    final actressId =
        (await (await database.database).query('actresses')).single['id']
            as int;

    final javbus = _FakeScrapeSource(
      id: ScrapeSourceId.javbus,
      detailBirthDate: '2000-01-01',
      works: [
        ScrapeWorkSummary(
          source: ScrapeSourceId.javbus,
          code: 'ATKD-001',
          title: '普通作品名',
          detailUri: Uri.parse('https://www.javbus.com/ATKD-001'),
        ),
      ],
      detailsByCode: const {
        'ATKD-001': ScrapeWorkDetails(
          source: ScrapeSourceId.javbus,
          code: 'ATKD-001',
          title: '普通作品名',
          studio: 'Attackers',
          performerCount: 1,
        ),
      },
    );
    final avbase = _FakeScrapeSource(
      id: ScrapeSourceId.avbase,
      detailBirthDate: '2000-01-01',
      works: [
        ScrapeWorkSummary(
          source: ScrapeSourceId.avbase,
          code: 'ATKD-001',
          title: '普通作品名',
          detailUri: Uri.parse(
            'https://www.avbase.net/works/attackers:ATKD-001',
          ),
        ),
      ],
      detailsByCode: const {
        'ATKD-001': ScrapeWorkDetails(
          source: ScrapeSourceId.avbase,
          code: 'ATKD-001',
          title: '普通作品名',
          studio: 'Attackers',
          genres: ['單體'],
          provenanceFacts: ScrapeWorkProvenanceFacts(
            explicitOriginalProduction: true,
          ),
          performerCount: 1,
        ),
      },
    );
    final service = WorksScrapeService(
      db: database,
      sources: {ScrapeSourceId.javbus: javbus, ScrapeSourceId.avbase: avbase},
      workImageDownloader: _FakeWorkImageDownloader(),
      imageDirectory: directory.path,
    );

    final result = await service.scrape(
      actressId: actressId,
      actressName: '沢北みなみ',
      options: const WorkScrapeOptions(
        syncDetails: false,
        selectedCategories: [ScrapeWorkCategory.single],
      ),
      sourceSettings: const ScrapeSourceSettings(
        actressDetailsSource: ScrapeSourceId.javbus,
        worksSources: [ScrapeSourceId.javbus, ScrapeSourceId.avbase],
      ),
    );

    expect(result.saved, 1);
    expect(result.excluded, 0);
    expect(result.review, 0);
    expect(javbus.detailRequests, ['ATKD-001']);
    expect(avbase.detailRequests, ['ATKD-001']);
    expect(
      (await database.getWorksForActress(actressId)).single['code'],
      'ATKD-001',
    );
  });

  test(
    'marks JavBus verification cancellation while continuing other sources',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'avaca_verification_cancellation_source_test_',
      );
      final database = AppDatabase.forTesting(
        baseDir: directory.path,
        databaseFactory: databaseFactoryFfi,
      );
      addTearDown(() async {
        await database.close();
        await directory.delete(recursive: true);
      });
      await database.init();
      await database.addActress(name: '新井リマ');
      final actressId =
          (await (await database.database).query('actresses')).single['id']
              as int;

      final javbus = _FakeScrapeSource(
        id: ScrapeSourceId.javbus,
        detailBirthDate: '2000-01-01',
        works: const [],
        detailsByCode: const {},
        worksError: const JavBusVerificationCancelledException(),
      );
      final avbase = _FakeScrapeSource(
        id: ScrapeSourceId.avbase,
        detailBirthDate: '2000-01-01',
        works: [
          ScrapeWorkSummary(
            source: ScrapeSourceId.avbase,
            code: 'SAFE-001',
            title: '另一來源的新作',
            detailUri: Uri.parse('https://www.avbase.net/works/safe:SAFE-001'),
          ),
        ],
        detailsByCode: const {
          'SAFE-001': ScrapeWorkDetails(
            source: ScrapeSourceId.avbase,
            code: 'SAFE-001',
            title: '另一來源的新作',
            performerCount: 1,
          ),
        },
      );
      final service = WorksScrapeService(
        db: database,
        sources: {ScrapeSourceId.javbus: javbus, ScrapeSourceId.avbase: avbase},
        workImageDownloader: _FakeWorkImageDownloader(),
        imageDirectory: directory.path,
      );

      final result = await service.scrape(
        actressId: actressId,
        actressName: '新井リマ',
        options: const WorkScrapeOptions(syncDetails: false),
        sourceSettings: const ScrapeSourceSettings(
          actressDetailsSource: ScrapeSourceId.avbase,
          worksSources: [ScrapeSourceId.javbus, ScrapeSourceId.avbase],
        ),
      );

      expect(result.cancelled, isFalse);
      expect(result.partialSuccess, isTrue);
      expect(result.saved, 1);
      expect(
        result.sourceResults[ScrapeSourceId.javbus]?.state,
        ScrapeSourceRunState.cancelled,
      );
      expect(
        result.sourceResults[ScrapeSourceId.javbus]?.error,
        isA<JavBusVerificationCancelledException>(),
      );
      expect(
        result.sourceResults[ScrapeSourceId.avbase]?.state,
        ScrapeSourceRunState.success,
      );
      expect(
        (await database.getWorksForActress(actressId)).single['code'],
        'SAFE-001',
      );
    },
  );
}

final class _FakeScrapeSource implements ScrapeSource {
  _FakeScrapeSource({
    required this.id,
    required this.detailBirthDate,
    required this.works,
    required this.detailsByCode,
    this.detailsByUri = const {},
    this.failWorks = false,
    this.worksError,
    this.beforeSearch,
    this.detailAvatarUrl,
    this.detailCup,
  });

  @override
  final ScrapeSourceId id;
  final String detailBirthDate;
  final List<ScrapeWorkSummary> works;
  final Map<String, ScrapeWorkDetails> detailsByCode;
  final Map<String, ScrapeWorkDetails> detailsByUri;
  final bool failWorks;
  final Object? worksError;
  final Future<void> Function()? beforeSearch;
  final Uri? detailAvatarUrl;
  final String? detailCup;
  final detailRequests = <String>[];
  final detailUris = <String>[];

  @override
  Future<List<ScrapeActressSearchResult>> searchActresses(String name) async {
    await beforeSearch?.call();
    return [
      ScrapeActressSearchResult(
        source: id,
        name: name,
        uri: Uri.parse(
          id == ScrapeSourceId.avwiki
              ? 'https://av-wiki.net/actress618082.html'
              : 'https://www.javbus.com/star/618082',
        ),
      ),
    ];
  }

  @override
  Future<ScrapeActressPage> fetchActressPage(
    ScrapeActressSearchResult actress,
  ) async {
    return ScrapeActressPage(
      source: id,
      details: ScrapedActressDetails(
        name: '小湊よつ葉',
        birthDate: detailBirthDate,
        avatarUrl: detailAvatarUrl,
        cup: detailCup,
      ),
      works: works,
    );
  }

  @override
  Future<List<ScrapeWorkSummary>> fetchActressWorks(
    ScrapeActressSearchResult actress, {
    required ScrapeActressPage firstPage,
    bool Function()? isCancelled,
    void Function(ScrapeCollectionProgress progress)? onProgress,
    bool Function(List<ScrapeWorkSummary> pageWorks)? shouldStopAfterPage,
  }) async {
    if (worksError != null) {
      throw worksError!;
    }
    if (failWorks) {
      throw StateError('simulated works traversal failure');
    }
    return firstPage.works;
  }

  @override
  Future<ScrapeWorkDetails> fetchWorkDetails(ScrapeWorkSummary work) async {
    final code = canonicalizeWorkCode(work.code) ?? '';
    detailRequests.add(code);
    detailUris.add(work.detailUri.toString());
    final details =
        detailsByUri[work.detailUri.toString()] ?? detailsByCode[code];
    if (details == null) {
      throw StateError('missing fake details');
    }
    return details;
  }

  @override
  bool acceptsImageUri(Uri uri) =>
      uri.host == 'av-wiki.net' ||
      uri.host == 'www.av-wiki.net' ||
      uri.host == 'www.javbus.com';

  @override
  void close() {}
}

final class _RecordingScrapeObserver extends ScrapeRunObserver {
  final outcomes =
      <
        ({
          String code,
          ScrapeSourceId source,
          ScrapeWorkOutcomeState outcome,
          Map<String, Object?> metadata,
        })
      >[];

  @override
  void onWorkOutcome({
    required String code,
    required ScrapeSourceId source,
    required ScrapeWorkOutcomeState outcome,
    Object? error,
    String? reason,
    Iterable<String> imageFailureVariants = const <String>[],
    Map<String, Object?> metadata = const <String, Object?>{},
  }) {
    outcomes.add((
      code: code,
      source: source,
      outcome: outcome,
      metadata: Map.unmodifiable(metadata),
    ));
  }
}

class _FakeWorkImageDownloader extends WorkImageDownloader {
  _FakeWorkImageDownloader() : super(transport: _NoBinaryTransport());

  @override
  Future<DownloadedWorkImage> downloadToFile({
    required String code,
    String? studio,
    String? publisher,
    List<Uri> originalImageEvidenceUris = const [],
    WorkImageRouteResolution? route,
    required WorkImageVariant variant,
    required String targetPath,
  }) async {
    final file = File(targetPath);
    await file.parent.create(recursive: true);
    await file.writeAsBytes([1, 2, 3]);
    return DownloadedWorkImage(
      bytes: Uint8List.fromList([1, 2, 3]),
      sourceUri: Uri.parse('https://example.test/$code.jpg'),
    );
  }
}

final class _FailingWorkImageDownloader extends WorkImageDownloader {
  _FailingWorkImageDownloader() : super(transport: _NoBinaryTransport());

  @override
  Future<DownloadedWorkImage> downloadToFile({
    required String code,
    String? studio,
    String? publisher,
    List<Uri> originalImageEvidenceUris = const [],
    WorkImageRouteResolution? route,
    required WorkImageVariant variant,
    required String targetPath,
  }) {
    throw StateError('simulated image failure');
  }
}

final class _NoBinaryTransport implements BinaryTransport {
  @override
  Future<BinaryResponse> get(Uri uri) =>
      throw StateError('unexpected binary request: $uri');
}

final class _RecordingPortraitDownloader implements ActressImageDownloader {
  final requested = <Uri>[];

  @override
  Future<String> download(Uri uri, String targetPath) async {
    requested.add(uri);
    final file = File(targetPath);
    await file.create(recursive: true);
    return file.path;
  }
}
