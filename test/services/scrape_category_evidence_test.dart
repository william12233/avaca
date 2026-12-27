import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:avaca/core/database.dart';
import 'package:avaca/models/scrape_job.dart';
import 'package:avaca/models/scrape_source_settings.dart';
import 'package:avaca/models/scrape_work_category.dart';
import 'package:avaca/models/scraped_actress_details.dart';
import 'package:avaca/models/work.dart';
import 'package:avaca/models/work_scrape_options.dart';
import 'package:avaca/services/avbase/avbase_client.dart';
import 'package:avaca/services/avbase/avbase_scrape_source.dart';
import 'package:avaca/services/avbase/avbase_transport.dart';
import 'package:avaca/services/avwiki/avwiki_client.dart';
import 'package:avaca/services/avwiki/avwiki_scrape_source.dart';
import 'package:avaca/services/avwiki/avwiki_transport.dart';
import 'package:avaca/services/javbus/javbus_client.dart';
import 'package:avaca/services/javbus/javbus_verification.dart';
import 'package:avaca/services/javbus/work_image_downloader.dart';
import 'package:avaca/services/javbus/work_image_policy.dart';
import 'package:avaca/services/javbus/work_image_route_resolver.dart';
import 'package:avaca/services/avwiki/avwiki_models.dart';
import 'package:avaca/services/scrape/scrape_models.dart';
import 'package:avaca/services/scrape/scrape_source.dart';
import 'package:avaca/services/scrape_job_coordinator.dart';
import 'package:avaca/services/scrape_run_observer.dart';
import 'package:avaca/services/works_scrape_service.dart';
import 'package:avaca/services/works_scrape_session_factory.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as image;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test(
    'scrapes and repairs a known FC2 cover from a Japanese catalog',
    () async {
      final dir = await Directory.systemTemp.createTemp(
        'avaca-fc2-cover-retry-',
      );
      final db = AppDatabase.forTesting(
        baseDir: dir.path,
        databaseFactory: databaseFactoryFfi,
      );
      addTearDown(() async {
        await db.close();
        await dir.delete(recursive: true);
      });
      await db.init();
      await db.addActress(name: '測試出演者');
      final actressId =
          (await (await db.database).query('actresses')).single['id'] as int;
      const code = 'FC2-PPV-2589532';
      const cover = 'https://img.fc2db.net/2589532.png';
      final bytes = image.encodePng(image.Image(width: 36, height: 30));
      final source = _CategoryEvidenceSource(
        id: ScrapeSourceId.avwiki,
        works: [
          ScrapeWorkSummary(
            source: ScrapeSourceId.avwiki,
            code: code,
            title: '目錄作品',
            detailUri: Uri.https('av-wiki.net', '/fc2-ppv-2589532/'),
          ),
        ],
        detailsByCode: const {
          code: ScrapeWorkDetails(
            source: ScrapeSourceId.avwiki,
            code: code,
            title: '目錄作品',
            genres: ['VR'],
          ),
        },
      );
      final japaneseImages = _FakeWorkImageDownloader();
      final service = WorksScrapeService(
        db: db,
        sources: {source.id: source},
        workImageDownloader: japaneseImages,
      );
      addTearDown(service.close);
      var requestsForCover = 0;
      await http.runWithClient(
        () async {
          final result = await service.scrape(
            actressId: actressId,
            actressName: '測試出演者',
            options: const WorkScrapeOptions(
              syncDetails: false,
              selectedCategories: [ScrapeWorkCategory.single],
            ),
            sourceSettings: const ScrapeSourceSettings(
              actressDetailsSource: ScrapeSourceId.avwiki,
              worksSources: [ScrapeSourceId.avwiki],
            ),
          );
          expect(result.saved, 1);
          expect(result.imageFailures, isEmpty);
          final work = (await db.getCollectedWork(code))!;
          final card = File(work['card_image_path'] as String);
          final detail = File(work['detail_image_path'] as String);
          expect(await card.readAsBytes(), bytes);
          expect(await detail.readAsBytes(), bytes);
          await detail.delete();

          final remaining = await service.repairWorkImages(
            actressId: actressId,
            code: code,
            variants: WorkImageVariant.values.toSet(),
            cancellationToken: WorksScrapeCancellationToken(),
          );
          expect(remaining, isEmpty);
          final updated = (await db.getCollectedWork(code))!;
          expect(updated['card_image_path'], card.path);
          expect(updated['title'], '目錄作品');
          expect(
            await File(updated['detail_image_path'] as String).readAsBytes(),
            bytes,
          );
          expect(requestsForCover, 2);
          expect(japaneseImages.variants, isEmpty);
        },
        () => MockClient((request) async {
          if (request.url.toString() == 'https://fc2db.net/work/2589532/') {
            return http.Response(
              '<script type="application/ld+json">'
              '{"@type":"VideoObject","url":"https://fc2db.net/work/2589532/",'
              '"thumbnailUrl":"$cover"}</script>',
              200,
            );
          }
          if (request.url.toString() == cover) {
            requestsForCover++;
            return http.Response.bytes(bytes, 200);
          }
          return http.Response('', 404);
        }),
      );
    },
  );

  test(
    'missing-only mode classifies a complete existing work when filtering',
    () async {
      final dir = await Directory.systemTemp.createTemp(
        'avaca-existing-category-',
      );
      final db = AppDatabase.forTesting(
        baseDir: dir.path,
        databaseFactory: databaseFactoryFfi,
      );
      addTearDown(() async {
        await db.close();
        await dir.delete(recursive: true);
      });
      await db.init();
      await db.addActress(name: '測試出演者');
      final actressId =
          (await (await db.database).query('actresses')).single['id'] as int;
      const code = 'SIVR-316';
      final card = await File('${dir.path}/card.jpg').writeAsBytes([1]);
      final detail = await File('${dir.path}/detail.jpg').writeAsBytes([2]);
      await db.upsertActressWork(
        actressId: actressId,
        work: Work(
          code: code,
          title: '本地標題',
          releaseDate: '2024-01-27',
          durationMinutes: 90,
          studio: '片商',
          publisher: '發行',
          series: '系列',
          cardImagePath: card.path,
          detailImagePath: detail.path,
        ),
      );
      final source = _CategoryEvidenceSource(
        id: ScrapeSourceId.avwiki,
        works: [
          ScrapeWorkSummary(
            source: ScrapeSourceId.avwiki,
            code: code,
            title: '目錄作品',
            detailUri: Uri.https('av-wiki.net', '/sivr-316/'),
          ),
        ],
        detailsByCode: const {
          code: ScrapeWorkDetails(
            source: ScrapeSourceId.avwiki,
            code: code,
            title: '目錄作品',
            genres: ['單體', 'VR'],
          ),
        },
      );
      final images = _FakeWorkImageDownloader();
      final service = WorksScrapeService(
        db: db,
        sources: {source.id: source},
        workImageDownloader: images,
      );
      addTearDown(service.close);
      final result = await service.scrape(
        actressId: actressId,
        actressName: '測試出演者',
        options: const WorkScrapeOptions(
          syncDetails: false,
          fillMissingOnly: true,
          selectedCategories: [ScrapeWorkCategory.single],
        ),
        sourceSettings: const ScrapeSourceSettings(
          actressDetailsSource: ScrapeSourceId.avwiki,
          worksSources: [ScrapeSourceId.avwiki],
        ),
      );
      expect(source.detailRequests, [code]);
      expect(result.excluded, 1);
      expect(result.saved, 0);
      expect(images.variants, isEmpty);
      final existing = (await db.getCollectedWork(code))!;
      expect(existing['title'], '本地標題');
      expect(existing['card_image_path'], card.path);
      expect(existing['detail_image_path'], detail.path);
    },
  );

  test(
    'checks both catalogs concurrently and classifies the verified SONE co-productions',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'avaca-sone-category-',
      );
      final db = AppDatabase.forTesting(
        baseDir: directory.path,
        databaseFactory: databaseFactoryFfi,
      );
      addTearDown(() async {
        await db.close();
        await directory.delete(recursive: true);
      });
      await db.init();
      await db.addActress(name: '出演者1');
      final actressId =
          (await (await db.database).query('actresses')).single['id'] as int;
      const counts = {'SONE-561': 9, 'SONE-563': 10, 'SONE-565': 16};
      const taggedCode = 'TAG-010';
      final primary = _CategoryEvidenceSource(
        id: ScrapeSourceId.javbus,
        works: [
          for (final code in [taggedCode, ...counts.keys])
            ScrapeWorkSummary(
              source: ScrapeSourceId.javbus,
              code: code,
              title: '作品',
              detailUri: Uri.https('www.javbus.com', '/$code'),
            ),
        ],
        detailsByCode: {
          for (final code in counts.keys)
            code: ScrapeWorkDetails(
              source: ScrapeSourceId.javbus,
              code: code,
              title: '作品',
            ),
          taggedCode: const ScrapeWorkDetails(
            source: ScrapeSourceId.javbus,
            code: taggedCode,
            title: '作品',
            genres: ['共演'],
          ),
        },
      );
      final transport = _SoneDetailTransport(counts);
      final avBase = AvBaseScrapeSource(AvBaseClient(transport: transport));
      final avWiki = AvWikiScrapeSource(AvWikiClient(transport: transport));
      final service = WorksScrapeService(
        db: db,
        sources: {primary.id: primary, avBase.id: avBase, avWiki.id: avWiki},
        categoryEvidenceSources: [avBase.id, avWiki.id],
        workImageDownloader: _FakeWorkImageDownloader(),
        javBusDetailDelay: Duration.zero,
        imageDirectory: directory.path,
      );
      final ready = _SavedWorkObserver(taggedCode);
      final scrape = service.scrape(
        actressId: actressId,
        actressName: '出演者1',
        observer: ready,
        options: const WorkScrapeOptions(
          syncDetails: false,
          selectedCategories: [ScrapeWorkCategory.multi],
        ),
      );

      try {
        await transport.evidenceWaiting.future.timeout(
          const Duration(seconds: 5),
        );
        await ready.saved.future.timeout(const Duration(seconds: 5));
        final works = await db.getWorksForActress(actressId);
        expect(works.any((work) => work['code'] == 'SONE-561'), isFalse);
      } finally {
        transport.releaseEvidence.complete();
      }
      final result = await scrape;

      expect(result.saved, 4);
      expect(result.review, 0);
      expect(result.failed, 0);
      expect(transport.requests, hasLength(8));
      expect(transport.requests.map((uri) => uri.host).toSet(), {
        'www.avbase.net',
        'av-wiki.net',
      });
      expect(transport.requests.every((uri) => !uri.hasQuery), isTrue);
    },
  );

  test(
    'retries a 1.7.6 image checkpoint without reclassifying its work',
    () async {
      final dir = await Directory.systemTemp.createTemp('avaca-cover-retry-');
      final db = AppDatabase.forTesting(
        baseDir: dir.path,
        databaseFactory: databaseFactoryFfi,
      );
      addTearDown(() async {
        await db.close();
        await dir.delete(recursive: true);
      });
      await db.init();
      await db.addActress(name: '出演者');
      final actressId =
          (await (await db.database).query('actresses')).single['id'] as int;
      final card = File('${dir.path}/existing-card.jpg');
      await card.writeAsBytes([4, 5, 6]);
      final workId = await db.upsertActressWork(
        actressId: actressId,
        work: Work(
          code: 'SS-112',
          title: '收藏用標題',
          studio: 'Fine Pictures',
          cardImagePath: card.path,
        ),
      );
      final source = _CategoryEvidenceSource(
        id: ScrapeSourceId.avbase,
        detailsByCode: {
          'SS-112': ScrapeWorkDetails(
            source: ScrapeSourceId.avbase,
            code: 'SS-112',
            title: '來源標題',
            studio: 'Fine Pictures',
            genres: const ['イメージビデオ'],
            originalImageEvidenceUris: [
              Uri.https(
                'pics.dmm.co.jp',
                '/digital/video/h_1231ss00112/h_1231ss00112pl.jpg',
              ),
            ],
          ),
        },
      );
      final images = _FakeWorkImageDownloader();
      final coordinator = ScrapeJobCoordinator(
        db: db,
        sessionFactory: _RecheckSessionFactory(db, source, images: images),
      );
      addTearDown(coordinator.dispose);
      final repo = coordinator.repository;
      final job = await repo.create(
        actressId: actressId,
        actressName: '出演者',
        optionsSnapshot: '{}',
        sourceSettingsSnapshot: '{}',
        rulesVersionSnapshot: 'builtin',
        rulesSnapshot: '{}',
      );
      await repo.updateJob(
        job.id,
        state: ScrapeJobState.partial,
        phase: ScrapeJobPhase.completed,
        savedCount: 1,
        reviewCount: 1,
        processedCount: 1,
        imageFailureCount: 1,
      );
      await repo.upsertItem(
        ScrapeJobItem(
          id: null,
          jobId: job.id,
          canonicalCode: 'SS-112',
          state: ScrapeJobItemState.review,
          lastError: 'category_unresolved · 圖片下載失敗（card、detail）',
          createdAt: DateTime.now().toUtc(),
          updatedAt: DateTime.now().toUtc(),
        ),
      );
      await coordinator.retryFailed(job.id);
      ScrapeJob? finished;
      for (var attempt = 0; attempt < 100; attempt++) {
        finished = await repo.get(job.id);
        if (finished?.isActive == false) break;
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
      expect(finished?.state, ScrapeJobState.succeeded);
      expect(finished?.imageFailureCount, 0);
      expect(finished?.reviewCount, 1);
      expect(source.searchRequests, 0);
      expect(images.variants, [WorkImageVariant.detail]);
      final checkpoint = (await repo.listItems(job.id)).single;
      expect(checkpoint.state, ScrapeJobItemState.review);
      expect(checkpoint.lastError, 'category_unresolved');
      final row = (await db.getWorkById(workId))!;
      expect(row['title'], '收藏用標題');
      expect(row['card_image_path'], card.path);
      expect(await card.readAsBytes(), [4, 5, 6]);
      expect(await File(row['detail_image_path'] as String).exists(), isTrue);
    },
  );

  test(
    'recheck only updates review items and preserves the existing collection',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'avaca-category-recheck-',
      );
      final db = AppDatabase.forTesting(
        baseDir: directory.path,
        databaseFactory: databaseFactoryFfi,
      );
      addTearDown(() async {
        await db.close();
        await directory.delete(recursive: true);
      });
      await db.init();
      await db.addActress(name: '出演者');
      final actressId =
          (await (await db.database).query('actresses')).single['id'] as int;
      final workId = await db.upsertActressWork(
        actressId: actressId,
        work: const Work(code: 'CHECK-002', title: '收藏用標題'),
      );
      final evidence = _CategoryEvidenceSource(
        id: ScrapeSourceId.avbase,
        detailsByCode: {
          'CHECK-001': const ScrapeWorkDetails(
            source: ScrapeSourceId.avbase,
            code: 'CHECK-001',
            title: '作品',
            genres: ['単体作品', '3P・4P'],
          ),
          'CHECK-002': const ScrapeWorkDetails(
            source: ScrapeSourceId.avbase,
            code: 'CHECK-002',
            title: '作品',
            genres: ['共演', '総集編'],
          ),
        },
      );
      final coordinator = ScrapeJobCoordinator(
        db: db,
        sessionFactory: _RecheckSessionFactory(db, evidence),
      );
      addTearDown(coordinator.dispose);
      final repo = coordinator.repository;
      final job = await repo.create(
        actressId: actressId,
        actressName: '出演者',
        optionsSnapshot: const WorkScrapeOptions(
          selectedCategories: [ScrapeWorkCategory.single],
        ).encode(),
        sourceSettingsSnapshot: '{}',
        rulesVersionSnapshot: 'builtin',
        rulesSnapshot: '{}',
      );
      await repo.updateJob(
        job.id,
        state: ScrapeJobState.succeeded,
        phase: ScrapeJobPhase.completed,
        savedCount: 3,
        reviewCount: 2,
        processedCount: 3,
      );
      final now = DateTime.now().toUtc();
      for (final code in ['CHECK-001', 'CHECK-002', 'CHECK-003']) {
        await repo.upsertItem(
          ScrapeJobItem(
            id: null,
            jobId: job.id,
            canonicalCode: code,
            createdAt: now,
            updatedAt: now,
            state: code == 'CHECK-003'
                ? ScrapeJobItemState.succeeded
                : ScrapeJobItemState.review,
          ),
        );
      }
      await coordinator.recheckReview(job.id);
      await coordinator.recheckReview(job.id);

      expect(evidence.searchRequests, 0);
      expect(evidence.detailRequests, ['CHECK-001', 'CHECK-002']);
      expect((await repo.get(job.id))?.reviewCount, 0);
      expect((await repo.get(job.id))?.savedCount, 2);
      expect((await repo.get(job.id))?.excludedCount, 1);
      final items = await repo.listItems(job.id);
      expect(items.map((item) => item.state), [
        ScrapeJobItemState.succeeded,
        ScrapeJobItemState.excluded,
        ScrapeJobItemState.succeeded,
      ]);
      expect(items[1].lastError, 'category_retrospective_not_selected');
      expect((await db.getWorkById(workId))?['title'], '收藏用標題');
    },
  );

  test(
    'checks other sources before keeping a work with a selected category',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'avaca_category_evidence_lookup_test_',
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
      await database.addActress(name: '分類補查');
      final actressId =
          (await (await database.database).query('actresses')).single['id']
              as int;

      final primary = _CategoryEvidenceSource(
        id: ScrapeSourceId.avwiki,
        works: [
          for (final code in ['AUTO-001', 'AUTO-002', 'AUTO-003'])
            ScrapeWorkSummary(
              source: ScrapeSourceId.avwiki,
              code: code,
              title: '分類補查作品',
              detailUri: Uri.https('av-wiki.net', '/${code.toLowerCase()}/'),
            ),
        ],
        detailsByCode: const {
          'AUTO-001': ScrapeWorkDetails(
            source: ScrapeSourceId.avwiki,
            code: 'AUTO-001',
            title: '分類補查作品',
          ),
          'AUTO-002': ScrapeWorkDetails(
            source: ScrapeSourceId.avwiki,
            code: 'AUTO-002',
            title: '分類補查作品',
            genres: ['單體'],
          ),
          'AUTO-003': ScrapeWorkDetails(
            source: ScrapeSourceId.avwiki,
            code: 'AUTO-003',
            title: '分類補查作品',
            genres: ['VR'],
          ),
        },
      );
      final evidence = _CategoryEvidenceSource(
        id: ScrapeSourceId.avbase,
        detailsByCode: {
          'AUTO-001': const ScrapeWorkDetails(
            source: ScrapeSourceId.avbase,
            code: 'AUTO-001',
            title: '分類補查作品',
            genres: ['單體'],
          ),
          'AUTO-002': const ScrapeWorkDetails(
            source: ScrapeSourceId.avbase,
            code: 'AUTO-002',
            title: '分類補查作品',
            genres: ['VR'],
          ),
        },
      );
      final progress = <WorksScrapeProgress>[];
      final service = WorksScrapeService(
        db: database,
        sources: {
          ScrapeSourceId.avwiki: primary,
          ScrapeSourceId.avbase: evidence,
        },
        categoryEvidenceSources: const [ScrapeSourceId.avbase],
        workImageDownloader: _FakeWorkImageDownloader(),
        imageDirectory: directory.path,
      );

      final result = await service.scrape(
        actressId: actressId,
        actressName: '分類補查',
        options: const WorkScrapeOptions(
          syncDetails: false,
          selectedCategories: [ScrapeWorkCategory.single],
        ),
        sourceSettings: const ScrapeSourceSettings(
          actressDetailsSource: ScrapeSourceId.avwiki,
          worksSources: [ScrapeSourceId.avwiki],
        ),
        onProgress: progress.add,
      );

      expect(result.saved, 1);
      expect(result.excluded, 2);
      expect(result.review, 0);
      expect(result.failed, 0);
      expect(result.partialSuccess, isFalse);
      expect(
        primary.detailRequests,
        unorderedEquals(['AUTO-001', 'AUTO-002', 'AUTO-003']),
      );
      expect(
        evidence.detailRequests,
        unorderedEquals(['AUTO-001', 'AUTO-002']),
      );
      expect(
        (await database.getWorksForActress(actressId)).single['code'],
        'AUTO-001',
      );
      expect(evidence.searchRequests, 0);
      expect(
        progress.any(
          (item) =>
              item.supplementalEvidenceCompleted == 2 &&
              item.supplementalEvidenceTotal == 2,
        ),
        isTrue,
      );
    },
  );

  test(
    'skips JavBus verification during optional category evidence lookup',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'avaca_category_evidence_verification_test_',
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
      await database.addActress(name: '分類驗證');
      final actressId =
          (await (await database.database).query('actresses')).single['id']
              as int;

      final primary = _CategoryEvidenceSource(
        id: ScrapeSourceId.avwiki,
        works: [
          ScrapeWorkSummary(
            source: ScrapeSourceId.avwiki,
            code: 'VERIFY-001',
            title: '等待人工驗證',
            detailUri: Uri.parse('https://av-wiki.net/verify-001/'),
          ),
        ],
        detailsByCode: {
          'VERIFY-001': const ScrapeWorkDetails(
            source: ScrapeSourceId.avwiki,
            code: 'VERIFY-001',
            title: '等待人工驗證',
          ),
        },
      );
      final javbus = _CategoryEvidenceSource(
        id: ScrapeSourceId.javbus,
        lookupError: JavBusVerificationRequiredException(
          Uri.parse('https://www.javbus.com/verify-001'),
        ),
      );
      final service = WorksScrapeService(
        db: database,
        sources: {
          ScrapeSourceId.avwiki: primary,
          ScrapeSourceId.javbus: javbus,
        },
        categoryEvidenceSources: const [ScrapeSourceId.javbus],
        workImageDownloader: _FakeWorkImageDownloader(),
        imageDirectory: directory.path,
      );

      final result = await service.scrape(
        actressId: actressId,
        actressName: '分類驗證',
        options: const WorkScrapeOptions(
          syncDetails: false,
          selectedCategories: [ScrapeWorkCategory.single],
        ),
        sourceSettings: const ScrapeSourceSettings(
          actressDetailsSource: ScrapeSourceId.avwiki,
          worksSources: [ScrapeSourceId.avwiki],
        ),
      );

      expect(result.saved, 1);
      expect(result.review, 1);
      expect(result.failed, 0);
      expect(result.partialSuccess, isFalse);
    },
  );

  test(
    'keeps a configured AV-Wiki source failure partial after classifying 403',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'avaca_avwiki_blocked_source_test_',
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
      await database.addActress(name: '來源被擋');
      final actressId =
          (await (await database.database).query('actresses')).single['id']
              as int;

      final primary = _CategoryEvidenceSource(
        id: ScrapeSourceId.javbus,
        works: [
          ScrapeWorkSummary(
            source: ScrapeSourceId.javbus,
            code: 'BLOCKED-001',
            title: '仍可取得的作品',
            detailUri: Uri.parse('https://www.javbus.com/blocked-001'),
          ),
        ],
        detailsByCode: {
          'BLOCKED-001': const ScrapeWorkDetails(
            source: ScrapeSourceId.javbus,
            code: 'BLOCKED-001',
            title: '仍可取得的作品',
          ),
        },
      );
      final blocked = _CategoryEvidenceSource(
        id: ScrapeSourceId.avwiki,
        searchError: AvWikiRequestException(
          Uri.parse('https://av-wiki.net/av-actress/來源被擋/'),
          403,
          kind: AvWikiFailureKind.blocked,
        ),
      );
      final service = WorksScrapeService(
        db: database,
        sources: {
          ScrapeSourceId.javbus: primary,
          ScrapeSourceId.avwiki: blocked,
        },
        workImageDownloader: _FakeWorkImageDownloader(),
        imageDirectory: directory.path,
      );

      final result = await service.scrape(
        actressId: actressId,
        actressName: '來源被擋',
        options: const WorkScrapeOptions(syncDetails: true),
        sourceSettings: const ScrapeSourceSettings(
          actressDetailsSource: ScrapeSourceId.avwiki,
          worksSources: [ScrapeSourceId.javbus],
        ),
      );

      expect(result.saved, 1);
      expect(result.partialSuccess, isTrue);
      expect(
        result.sourceResults[ScrapeSourceId.avwiki]?.state,
        ScrapeSourceRunState.blocked,
      );
    },
  );
}

final class _CategoryEvidenceSource
    implements ScrapeSource, ScrapeSourceWorkCodeLookup {
  _CategoryEvidenceSource({
    required this.id,
    this.works = const [],
    this.detailsByCode = const {},
    this.lookupError,
    this.searchError,
  });

  @override
  final ScrapeSourceId id;
  final List<ScrapeWorkSummary> works;
  final Map<String, ScrapeWorkDetails> detailsByCode;
  final Object? lookupError;
  final Object? searchError;
  final detailRequests = <String>[];
  var searchRequests = 0;

  @override
  Future<List<ScrapeActressSearchResult>> searchActresses(String name) async {
    final error = searchError;
    if (error != null) throw error;
    searchRequests++;
    return [
      ScrapeActressSearchResult(
        source: id,
        name: name,
        uri: Uri.parse('https://example.test/actress/$name'),
      ),
    ];
  }

  @override
  Future<ScrapeActressPage> fetchActressPage(
    ScrapeActressSearchResult actress,
  ) async {
    return ScrapeActressPage(
      source: id,
      details: const ScrapedActressDetails(name: '測試女優'),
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
    return firstPage.works;
  }

  @override
  Future<ScrapeWorkDetails> fetchWorkDetails(ScrapeWorkSummary work) async {
    final code = work.code ?? '';
    detailRequests.add(code);
    final details = detailsByCode[code];
    if (details == null) throw StateError('Missing details for $code.');
    return details;
  }

  @override
  Future<ScrapeWorkDetails?> fetchWorkDetailsByCode(
    String canonicalCode,
  ) async {
    detailRequests.add(canonicalCode);
    final error = lookupError;
    if (error != null) throw error;
    return detailsByCode[canonicalCode];
  }

  @override
  bool acceptsImageUri(Uri uri) => false;

  @override
  void close() {}
}

// The two recorded page shapes use anonymized names and only the metadata the
// classifier consumes. Both requests must start before either page is released.
final class _SoneDetailTransport implements AvBaseTransport, AvWikiTransport {
  _SoneDetailTransport(this.counts);

  final Map<String, int> counts;
  final requests = <Uri>[];
  final _bothSitesStarted = Completer<void>();
  final evidenceWaiting = Completer<void>();
  final releaseEvidence = Completer<void>();

  @override
  Future<String> get(Uri uri) async {
    requests.add(uri);
    final code = uri.pathSegments
        .where((segment) => segment.isNotEmpty)
        .last
        .toUpperCase();
    if (code == 'TAG-010') {
      return uri.host == 'www.avbase.net'
          ? '<link rel="canonical" href="$uri"><h1>作品</h1>'
          : '<main><article><h1>作品</h1><dl class="dltable">'
                '<dt>メーカー品番</dt><dd>TAG-010</dd></dl></article></main>';
    }
    if (!_bothSitesStarted.isCompleted &&
        requests
                .where(
                  (request) => request.path.toUpperCase().contains('SONE-'),
                )
                .map((request) => request.host)
                .toSet()
                .length ==
            2) {
      _bothSitesStarted.complete();
    }
    await _bothSitesStarted.future.timeout(const Duration(seconds: 2));
    if (code == 'SONE-561' && uri.host == 'www.avbase.net') {
      evidenceWaiting.complete();
      await releaseEvidence.future;
    }
    final count = counts[code]!;
    const fields =
        '<dt>メーカー</dt><dd>エスワン ナンバーワンスタイル</dd>'
        '<dt>シリーズ</dt><dd>エスワン20周年記念豪華タッグ作品</dd>';
    if (uri.host == 'www.avbase.net') {
      return '<link rel="canonical" href="$uri"><h1>作品</h1><dl>$fields</dl>'
          '<section><h2>出演者</h2>'
          '${List.generate(count, (index) => '<a href="/talents/$index">出演者${index + 1}</a>').join()}'
          '</section><section><h2>収録作品</h2></section>';
    }
    return '<main><article><h1>作品</h1><dl class="dltable">$fields'
        '<dt>メーカー品番</dt><dd>$code</dd><dt>AV女優名</dt><dd>'
        '${List.generate(count, (index) => '<a href="/talent/$index">出演者${index == count - 1 ? 99 : index + 1}</a>').join()}'
        '</dd></dl></article></main>';
  }
}

final class _SavedWorkObserver extends ScrapeRunObserver {
  _SavedWorkObserver(this.code);
  final String code;
  final saved = Completer<void>();

  @override
  void onWorkOutcome({
    required String code,
    required ScrapeSourceId source,
    required ScrapeWorkOutcomeState outcome,
    Object? error,
    String? reason,
    Iterable<String> imageFailureVariants = const [],
    Map<String, Object?> metadata = const {},
  }) {
    if (code == this.code && outcome == ScrapeWorkOutcomeState.saved) {
      saved.complete();
    }
  }
}

final class _RecheckSessionFactory extends WorksScrapeSessionFactory {
  _RecheckSessionFactory(AppDatabase db, this.source, {this.images})
    : super(db: db);
  final WorkImageDownloader? images;

  final ScrapeSource source;

  @override
  Future<WorksScrapeSession> create(
    ScrapeJob job, {
    JavBusVerificationHandler? verificationHandler,
    bool Function()? isCancelled,
  }) async {
    return WorksScrapeSession(
      service: WorksScrapeService(
        db: db,
        sources: {source.id: source},
        categoryEvidenceSources: [source.id],
        workImageDownloader: images,
        javBusDetailDelay: Duration.zero,
      ),
      javBusTransport: null,
    );
  }
}

final class _FakeWorkImageDownloader extends WorkImageDownloader {
  _FakeWorkImageDownloader() : super(transport: _NoBinaryTransport());
  final variants = <WorkImageVariant>[];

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
    variants.add(variant);
    final file = File(targetPath);
    await file.parent.create(recursive: true);
    await file.writeAsBytes([1, 2, 3]);
    return DownloadedWorkImage(
      bytes: Uint8List.fromList([1, 2, 3]),
      sourceUri: Uri.parse('https://example.test/$code.jpg'),
    );
  }
}

final class _NoBinaryTransport implements BinaryTransport {
  @override
  Future<BinaryResponse> get(Uri uri) =>
      throw StateError('Unexpected binary request: $uri');
}
