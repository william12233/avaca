import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:avaca/core/database.dart';
import 'package:avaca/models/scrape_job.dart';
import 'package:avaca/models/work.dart';
import 'package:avaca/services/scrape_job_repository.dart';

void main() {
  sqfliteFfiInit();

  test('operational schema is idempotent and recovers running jobs', () async {
    final directory = await Directory.systemTemp.createTemp('avaca-job-test-');
    final db = AppDatabase.forTesting(
      baseDir: directory.path,
      databaseFactory: databaseFactoryFfi,
    );
    try {
      await db.init();
      await db.addActress(name: 'Test Actress');
      final actressId =
          (await (await db.database).query(
                'actresses',
                columns: const ['id'],
                where: 'name = ?',
                whereArgs: const ['Test Actress'],
              )).single['id']
              as int;
      final repository = ScrapeJobRepository(db: db);
      final job = await repository.create(
        actressId: actressId,
        actressName: 'Test Actress',
        optionsSnapshot: '{}',
        sourceSettingsSnapshot: '{}',
        rulesVersionSnapshot: 'builtin-1',
        rulesSnapshot: '{}',
      );
      final database = await db.database;
      await database.update(
        'scrape_jobs',
        {'state': ScrapeJobState.running.storageValue},
        where: 'id = ?',
        whereArgs: [job.id],
      );

      await db.close();
      final reopenedDb = AppDatabase.forTesting(
        baseDir: directory.path,
        databaseFactory: databaseFactoryFfi,
      );
      try {
        await reopenedDb.init();
        final reopenedRepository = ScrapeJobRepository(db: reopenedDb);
        await reopenedRepository.recoverInterruptedJobs();

        expect(
          (await reopenedRepository.get(job.id))?.state,
          ScrapeJobState.queued,
        );
      } finally {
        await reopenedDb.close();
      }
    } finally {
      await db.close();
      if (await directory.exists()) await directory.delete(recursive: true);
    }
  });

  test('work provenance is returned with work details', () async {
    final directory = await Directory.systemTemp.createTemp(
      'avaca-provenance-test-',
    );
    final db = AppDatabase.forTesting(
      baseDir: directory.path,
      databaseFactory: databaseFactoryFfi,
    );
    try {
      await db.init();
      await db.addActress(name: 'Test Actress');
      final actressId =
          (await (await db.database).query(
                'actresses',
                columns: const ['id'],
                where: 'name = ?',
                whereArgs: const ['Test Actress'],
              )).single['id']
              as int;
      final workId = await db.upsertActressWork(
        actressId: actressId,
        work: const Work(code: 'ABC-1', title: 'A title'),
        provenance: const [
          WorkFieldProvenance(workId: 0, field: 'title', source: 'javbus'),
        ],
      );

      final work = await db.getWorkById(workId);
      expect(work?['field_provenance'], isNotEmpty);
    } finally {
      await db.close();
      if (await directory.exists()) await directory.delete(recursive: true);
    }
  });

  test('deletes terminal jobs as an all-or-nothing batch', () async {
    final directory = await Directory.systemTemp.createTemp(
      'avaca-job-delete-test-',
    );
    final db = AppDatabase.forTesting(
      baseDir: directory.path,
      databaseFactory: databaseFactoryFfi,
    );
    try {
      await db.init();
      await db.addActress(name: 'Terminal Actress');
      await db.addActress(name: 'Active Actress');
      final actressRows = await (await db.database).query(
        'actresses',
        columns: const ['id', 'name'],
      );
      final terminalActressId =
          actressRows.singleWhere(
                (row) => row['name'] == 'Terminal Actress',
              )['id']
              as int;
      final activeActressId =
          actressRows.singleWhere(
                (row) => row['name'] == 'Active Actress',
              )['id']
              as int;
      final repository = ScrapeJobRepository(db: db);
      final terminalJob = await repository.create(
        actressId: terminalActressId,
        actressName: 'Terminal Actress',
        optionsSnapshot: '{}',
        sourceSettingsSnapshot: '{}',
        rulesVersionSnapshot: 'builtin-1',
        rulesSnapshot: '{}',
      );
      await repository.updateJob(
        terminalJob.id,
        state: ScrapeJobState.succeeded,
        phase: ScrapeJobPhase.completed,
        finishedAt: DateTime.now().toUtc(),
      );
      final activeJob = await repository.create(
        actressId: activeActressId,
        actressName: 'Active Actress',
        optionsSnapshot: '{}',
        sourceSettingsSnapshot: '{}',
        rulesVersionSnapshot: 'builtin-1',
        rulesSnapshot: '{}',
      );

      await expectLater(
        repository.deleteTerminalJobs([terminalJob.id, activeJob.id]),
        throwsStateError,
      );
      expect(await repository.get(terminalJob.id), isNotNull);
      expect(await repository.get(activeJob.id), isNotNull);

      await repository.deleteTerminalJobs([terminalJob.id]);
      expect(await repository.get(terminalJob.id), isNull);
      expect(await repository.listEvents(terminalJob.id), isEmpty);
      expect(await repository.get(activeJob.id), isNotNull);
    } finally {
      await db.close();
      if (await directory.exists()) await directory.delete(recursive: true);
    }
  });

  test(
    'deletes checkpoint items, adjusts counters, keeps collected works',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'avaca-job-item-delete-test-',
      );
      final db = AppDatabase.forTesting(
        baseDir: directory.path,
        databaseFactory: databaseFactoryFfi,
      );
      try {
        await db.init();
        await db.addActress(name: 'Item Actress');
        final actressId =
            (await (await db.database).query(
                  'actresses',
                  columns: const ['id'],
                  where: 'name = ?',
                  whereArgs: const ['Item Actress'],
                )).single['id']
                as int;
        await db.upsertActressWork(
          actressId: actressId,
          work: const Work(code: 'KEEP-1', title: 'Kept'),
        );
        await db.upsertActressWork(
          actressId: actressId,
          work: const Work(code: 'REVIEW-1', title: 'Review'),
        );
        final repository = ScrapeJobRepository(db: db);
        final job = await repository.create(
          actressId: actressId,
          actressName: 'Item Actress',
          optionsSnapshot: '{}',
          sourceSettingsSnapshot: '{}',
          rulesVersionSnapshot: 'builtin-1',
          rulesSnapshot: '{}',
          retryTargetCodes: const ['REVIEW-1', 'EXCL-1'],
        );
        final now = DateTime.now().toUtc();
        ScrapeJobItem item(String code, ScrapeJobItemState state) =>
            ScrapeJobItem(
              id: null,
              jobId: job.id,
              canonicalCode: code,
              state: state,
              stage: ScrapeJobPhase.completed,
              createdAt: now,
              updatedAt: now,
            );
        final keepId = await repository.upsertItem(
          item('KEEP-1', ScrapeJobItemState.succeeded),
        );
        final reviewId = await repository.upsertItem(
          item('REVIEW-1', ScrapeJobItemState.review),
        );
        final excludedId = await repository.upsertItem(
          item('EXCL-1', ScrapeJobItemState.excluded),
        );
        await repository.appendEvent(
          job.id,
          severity: ScrapeJobEventSeverity.info,
          stage: ScrapeJobPhase.completed,
          message: 'review event',
          itemId: reviewId,
          canonicalCode: 'REVIEW-1',
        );
        await repository.updateJob(
          job.id,
          state: ScrapeJobState.succeeded,
          phase: ScrapeJobPhase.completed,
          discoveredCount: 3,
          detailCompletedCount: 3,
          detailTotalCount: 3,
          processedCount: 3,
          savedCount: 2,
          reviewCount: 1,
          excludedCount: 1,
          finishedAt: now,
        );

        final deleted = await repository.deleteItems(job.id, [
          reviewId!,
          excludedId!,
        ]);
        expect(deleted, 2);

        final remaining = await repository.listItems(job.id);
        expect(remaining.map((e) => e.canonicalCode), ['KEEP-1']);
        expect(remaining.single.id, keepId);
        final updated = await repository.get(job.id);
        expect(updated?.discoveredCount, 1);
        expect(updated?.processedCount, 1);
        expect(updated?.savedCount, 1);
        expect(updated?.reviewCount, 0);
        expect(updated?.excludedCount, 0);
        expect(updated?.detailCompletedCount, 1);
        expect(updated?.detailTotalCount, 1);
        expect(updated?.retryTargetCodes, isEmpty);
        // Collected works and actress survive item deletion.
        expect(await db.getCollectedWork('REVIEW-1'), isNotNull);
        expect(await db.getCollectedWork('KEEP-1'), isNotNull);
        // Event history remains, unlinked from the deleted item.
        final events = await repository.listEvents(job.id);
        final reviewEvent = events.singleWhere(
          (e) => e.canonicalCode == 'REVIEW-1',
        );
        expect(reviewEvent.itemId, isNull);

        // Running job rejects; paused job allows.
        await repository.updateJob(job.id, state: ScrapeJobState.running);
        await expectLater(
          repository.deleteItems(job.id, [keepId!]),
          throwsStateError,
        );
        expect(await repository.listItems(job.id), hasLength(1));
        await repository.updateJob(job.id, state: ScrapeJobState.paused);
        expect(await repository.deleteItems(job.id, [keepId]), 1);
        expect(await repository.listItems(job.id), isEmpty);
        expect((await repository.get(job.id))?.discoveredCount, 0);
      } finally {
        await db.close();
        if (await directory.exists()) await directory.delete(recursive: true);
      }
    },
  );

  test(
    'retainReviewItems moves review to keep with recheck semantics',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'avaca-job-retain-test-',
      );
      final db = AppDatabase.forTesting(
        baseDir: directory.path,
        databaseFactory: databaseFactoryFfi,
      );
      try {
        await db.init();
        await db.addActress(name: 'Retain Actress');
        final actressId =
            (await (await db.database).query(
                  'actresses',
                  columns: const ['id'],
                  where: 'name = ?',
                  whereArgs: const ['Retain Actress'],
                )).single['id']
                as int;
        await db.upsertActressWork(
          actressId: actressId,
          work: const Work(code: 'REVIEW-1', title: 'Review'),
        );
        final repository = ScrapeJobRepository(db: db);
        final job = await repository.create(
          actressId: actressId,
          actressName: 'Retain Actress',
          optionsSnapshot: '{}',
          sourceSettingsSnapshot: '{}',
          rulesVersionSnapshot: 'builtin-1',
          rulesSnapshot: '{}',
        );
        final now = DateTime.now().toUtc();
        ScrapeJobItem item(String code, ScrapeJobItemState state) =>
            ScrapeJobItem(
              id: null,
              jobId: job.id,
              canonicalCode: code,
              state: state,
              stage: ScrapeJobPhase.completed,
              lastError: state == ScrapeJobItemState.review
                  ? 'category_unresolved'
                  : null,
              createdAt: now,
              updatedAt: now,
            );
        final reviewId = await repository.upsertItem(
          item('REVIEW-1', ScrapeJobItemState.review),
        );
        final excludedId = await repository.upsertItem(
          item('EXCL-1', ScrapeJobItemState.excluded),
        );
        await repository.updateJob(
          job.id,
          state: ScrapeJobState.succeeded,
          phase: ScrapeJobPhase.completed,
          discoveredCount: 2,
          processedCount: 2,
          savedCount: 1,
          reviewCount: 1,
          excludedCount: 1,
          finishedAt: now,
        );

        // Mixed selection: only the review item moves.
        expect(
          await repository.retainReviewItems(job.id, [reviewId!, excludedId!]),
          1,
        );
        final items = await repository.listItems(job.id);
        final retained = items.singleWhere(
          (e) => e.canonicalCode == 'REVIEW-1',
        );
        expect(retained.state, ScrapeJobItemState.succeeded);
        expect(retained.lastError, isNull);
        expect(
          items.singleWhere((e) => e.canonicalCode == 'EXCL-1').state,
          ScrapeJobItemState.excluded,
        );
        final updated = await repository.get(job.id);
        expect(updated?.reviewCount, 0);
        // savedCount already included the review work; unchanged.
        expect(updated?.savedCount, 1);
        expect(await db.getCollectedWork('REVIEW-1'), isNotNull);
        final events = await repository.listEvents(job.id);
        expect(events.any((e) => e.message == 'category_manual_keep'), isTrue);
        // Idempotent: retaining again moves nothing.
        expect(await repository.retainReviewItems(job.id, [reviewId]), 0);

        // Running job rejects.
        await repository.updateJob(job.id, state: ScrapeJobState.running);
        await expectLater(
          repository.retainReviewItems(job.id, [excludedId]),
          throwsStateError,
        );
      } finally {
        await db.close();
        if (await directory.exists()) await directory.delete(recursive: true);
      }
    },
  );

  test(
    'concurrent enqueue is idempotent and FIFO selects the oldest',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'avaca-job-fifo-test-',
      );
      final db = AppDatabase.forTesting(
        baseDir: directory.path,
        databaseFactory: databaseFactoryFfi,
      );
      try {
        await db.init();
        await db.addActress(name: 'First Actress');
        await db.addActress(name: 'Second Actress');
        final rows = await (await db.database).query(
          'actresses',
          columns: const ['id', 'name'],
        );
        final firstId =
            rows.singleWhere((row) => row['name'] == 'First Actress')['id']
                as int;
        final secondId =
            rows.singleWhere((row) => row['name'] == 'Second Actress')['id']
                as int;
        final repository = ScrapeJobRepository(db: db);
        final concurrent = await Future.wait([
          repository.create(
            actressId: firstId,
            actressName: 'First Actress',
            optionsSnapshot: '{}',
            sourceSettingsSnapshot: '{}',
            rulesVersionSnapshot: 'builtin-1',
            rulesSnapshot: '{}',
          ),
          repository.create(
            actressId: firstId,
            actressName: 'First Actress',
            optionsSnapshot: '{}',
            sourceSettingsSnapshot: '{}',
            rulesVersionSnapshot: 'builtin-1',
            rulesSnapshot: '{}',
          ),
        ]);
        expect(concurrent[0].id, concurrent[1].id);
        expect(
          (await repository.list(
            actressId: firstId,
          )).where((job) => job.isActive),
          hasLength(1),
        );
        expect(await repository.listEvents(concurrent[0].id), hasLength(1));

        await Future<void>.delayed(const Duration(milliseconds: 2));
        final second = await repository.create(
          actressId: secondId,
          actressName: 'Second Actress',
          optionsSnapshot: '{}',
          sourceSettingsSnapshot: '{}',
          rulesVersionSnapshot: 'builtin-1',
          rulesSnapshot: '{}',
        );
        expect((await repository.nextQueued())?.id, concurrent[0].id);
        await repository.updateJob(
          concurrent[0].id,
          state: ScrapeJobState.succeeded,
        );
        expect((await repository.nextQueued())?.id, second.id);
      } finally {
        await db.close();
        if (await directory.exists()) await directory.delete(recursive: true);
      }
    },
  );

  test(
    'targeted fill job queues separately from an active catalog job',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'avaca-job-test-',
      );
      final db = AppDatabase.forTesting(
        baseDir: directory.path,
        databaseFactory: databaseFactoryFfi,
      );
      try {
        await db.init();
        await db.addActress(name: 'Target Actress');
        final actressId =
            (await (await db.database).query(
                  'actresses',
                  columns: const ['id'],
                  where: 'name = ?',
                  whereArgs: const ['Target Actress'],
                )).single['id']
                as int;
        final repository = ScrapeJobRepository(db: db);
        Future<ScrapeJob> create({
          List<String> retryTargetCodes = const [],
          String catalogScopeSuffix = '',
        }) => repository.create(
          actressId: actressId,
          actressName: 'Target Actress',
          optionsSnapshot: '{}',
          sourceSettingsSnapshot: '{}',
          rulesVersionSnapshot: 'builtin-1',
          rulesSnapshot: '{}',
          retryTargetCodes: retryTargetCodes,
          catalogScopeSuffix: catalogScopeSuffix,
        );

        final catalog = await create();
        final fill = await create(
          retryTargetCodes: const ['ABF-367', 'SONE-833'],
          catalogScopeSuffix: 'fill:ABF-367,SONE-833',
        );
        // Not folded into the active catalog job; targets survive.
        expect(fill.id, isNot(catalog.id));
        expect(fill.retryTargetCodes, ['ABF-367', 'SONE-833']);

        // Re-queueing the identical selection dedups to the same job.
        final again = await create(
          retryTargetCodes: const ['ABF-367', 'SONE-833'],
          catalogScopeSuffix: 'fill:ABF-367,SONE-833',
        );
        expect(again.id, fill.id);
      } finally {
        await db.close();
        if (await directory.exists()) await directory.delete(recursive: true);
      }
    },
  );
}
