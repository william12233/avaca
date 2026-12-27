import 'dart:async';
import 'dart:io';

import 'package:avaca/core/database.dart';
import 'package:avaca/models/scrape_source_settings.dart';
import 'package:avaca/models/scraped_actress_details.dart';
import 'package:avaca/models/work_scrape_options.dart';
import 'package:avaca/services/scrape/scrape_models.dart';
import 'package:avaca/services/scrape/scrape_source.dart';
import 'package:avaca/services/scrape_job_coordinator.dart';
import 'package:avaca/services/works_scrape_service.dart';
import 'package:avaca/services/works_scrape_session_factory.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory directory;
  late AppDatabase db;
  late _GatedSource source;
  late ScrapeJobCoordinator coordinator;

  setUp(() async {
    sqfliteFfiInit();
    directory = await Directory.systemTemp.createTemp('avaca_coord_');
    db = AppDatabase.forTesting(
      baseDir: directory.path,
      databaseFactory: databaseFactoryFfi,
    );
    await db.init();
    source = _GatedSource();
    coordinator = ScrapeJobCoordinator(
      db: db,
      sessionFactory: _FakeSessionFactory(db, source),
    );
  });

  tearDown(() async {
    coordinator.dispose();
    await db.close();
    await directory.delete(recursive: true);
  });

  Future<int> addActress(String name) async {
    await db.addActress(name: name, mainType: '有碼', imgPath: '');
    final rows = await db.getAllActresses();
    return rows.firstWhere((row) => row['name'] == name)['id'] as int;
  }

  Future<void> enqueue(int id, String name, {required bool tracking}) =>
      coordinator.enqueue(
        actressId: id,
        actressName: name,
        options: WorkScrapeOptions(
          syncDetails: false,
          scrapeAliases: false,
          trackingCheck: tracking,
        ),
        sourceSettings: const ScrapeSourceSettings(
          worksSources: [ScrapeSourceId.javbus],
        ),
      );

  Future<void> waitFor(bool Function() condition) async {
    final deadline = DateTime.now().add(const Duration(seconds: 10));
    while (!condition()) {
      if (DateTime.now().isAfter(deadline)) {
        fail('timed out; started=${source.started}');
      }
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  test('two tracking jobs run at once; a manual job waits for them to '
      'drain and blocks tracking behind it', () async {
    final a = await addActress('A甲');
    final b = await addActress('B乙');
    final c = await addActress('C丙');
    final d = await addActress('D丁');

    await enqueue(a, 'A甲', tracking: true);
    await enqueue(b, 'B乙', tracking: true);
    await enqueue(c, 'C丙', tracking: true);
    await waitFor(() => source.started.length == 2);
    expect(source.started, ['A甲', 'B乙']);
    expect(coordinator.runningJobIds, hasLength(2));

    // A slot frees: the third tracking job starts.
    source.release('A甲');
    await waitFor(() => source.started.length == 3);
    expect(source.started.last, 'C丙');

    // Manual job queued behind running tracking: it must not start
    // until both drain, even when one slot frees.
    await enqueue(d, 'D丁', tracking: false);
    source.release('B乙');
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(source.started, isNot(contains('D丁')));

    source.release('C丙');
    await waitFor(() => source.started.contains('D丁'));
    source.release('D丁');
    await waitFor(() => coordinator.runningJobIds.isEmpty);
  });
}

final class _FakeSessionFactory extends WorksScrapeSessionFactory {
  _FakeSessionFactory(AppDatabase db, this.source) : super(db: db);

  final ScrapeSource source;

  @override
  Future<WorksScrapeSession> create(
    job, {
    verificationHandler,
    isCancelled,
  }) async => WorksScrapeSession(
    service: WorksScrapeService(
      db: db,
      sources: {source.id: source},
      javBusDetailDelay: Duration.zero,
    ),
    javBusTransport: null,
  );
}

/// Search blocks on a per-name gate so job overlap is observable. The
/// scrape then fails with "not found", which is fine for scheduling.
final class _GatedSource implements ScrapeSource {
  final started = <String>[];
  final _gates = <String, Completer<void>>{};

  void release(String name) => _gates[name]?.complete();

  @override
  ScrapeSourceId get id => ScrapeSourceId.javbus;

  @override
  Future<List<ScrapeActressSearchResult>> searchActresses(String name) async {
    started.add(name);
    await (_gates[name] ??= Completer<void>()).future;
    return const [];
  }

  @override
  Future<ScrapeActressPage> fetchActressPage(
    ScrapeActressSearchResult actress,
  ) async =>
      ScrapeActressPage(source: id, details: const ScrapedActressDetails());

  @override
  Future<List<ScrapeWorkSummary>> fetchActressWorks(
    ScrapeActressSearchResult actress, {
    required ScrapeActressPage firstPage,
    bool Function()? isCancelled,
    void Function(ScrapeCollectionProgress progress)? onProgress,
    bool Function(List<ScrapeWorkSummary> pageWorks)? shouldStopAfterPage,
  }) async => const [];

  @override
  Future<ScrapeWorkDetails> fetchWorkDetails(ScrapeWorkSummary work) =>
      throw StateError('no details in scheduling test');

  @override
  bool acceptsImageUri(Uri uri) => false;

  @override
  void close() {}
}
