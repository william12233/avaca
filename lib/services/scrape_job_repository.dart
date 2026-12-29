import 'dart:convert';
import 'dart:math';

import 'package:sqflite/sqflite.dart';

import '../core/database.dart';
import '../models/scrape_exclusion_policy.dart';
import '../models/scrape_job.dart';
import '../models/scrape_source_settings.dart';
import 'scrape/scrape_category_classifier.dart';
import 'scrape_event_sanitizer.dart';

class ScrapeJobRepository {
  ScrapeJobRepository({required this.db});

  final AppDatabase db;
  static const activeStates = <ScrapeJobState>{
    ScrapeJobState.queued,
    ScrapeJobState.running,
    ScrapeJobState.paused,
    ScrapeJobState.waitingForVerification,
  };
  static const terminalStates = <ScrapeJobState>{
    ScrapeJobState.succeeded,
    ScrapeJobState.partial,
    ScrapeJobState.failed,
    ScrapeJobState.cancelled,
  };

  Future<ScrapeJob?> get(String id) async {
    final database = await db.database;
    final rows = await database.query(
      'scrape_jobs',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : ScrapeJob.fromRow(rows.first);
  }

  Future<List<ScrapeJob>> list({int? actressId, int limit = 100}) async {
    final database = await db.database;
    final rows = await database.query(
      'scrape_jobs',
      where: actressId == null ? null : 'actress_id = ?',
      whereArgs: actressId == null ? null : [actressId],
      orderBy: 'updated_at DESC, created_at DESC',
      limit: limit.clamp(1, 500),
    );
    return rows.map(ScrapeJob.fromRow).toList(growable: false);
  }

  Future<ScrapeJob?> nextQueued() async {
    final jobs = await queuedJobs(limit: 1);
    return jobs.isEmpty ? null : jobs.first;
  }

  /// Queued jobs in FIFO order, skipping [excludeIds] (jobs already
  /// claimed by the coordinator whose rows have not flipped to running
  /// yet).
  Future<List<ScrapeJob>> queuedJobs({
    Set<String> excludeIds = const {},
    int limit = 10,
  }) async {
    final database = await db.database;
    final rows = await database.query(
      'scrape_jobs',
      where: 'state = ?',
      whereArgs: [ScrapeJobState.queued.storageValue],
      orderBy: 'created_at ASC, id ASC',
      limit: limit + excludeIds.length,
    );
    return rows
        .map(ScrapeJob.fromRow)
        .where((job) => !excludeIds.contains(job.id))
        .take(limit)
        .toList(growable: false);
  }

  Future<void> deleteTerminalJobs(Iterable<String> ids) async {
    final jobIds = ids
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList(growable: false);
    if (jobIds.isEmpty) return;

    final database = await db.database;
    await database.transaction((transaction) async {
      final placeholders = List.filled(jobIds.length, '?').join(', ');
      final rows = await transaction.query(
        'scrape_jobs',
        columns: const ['id', 'state'],
        where: 'id IN ($placeholders)',
        whereArgs: jobIds,
      );
      if (rows.length != jobIds.length ||
          rows.any(
            (row) => !terminalStates.contains(
              ScrapeJobStateCodec.parse(row['state']),
            ),
          )) {
        throw StateError('Only terminal scrape jobs can be deleted.');
      }

      await transaction.delete(
        'scrape_jobs',
        where: 'id IN ($placeholders)',
        whereArgs: jobIds,
      );
    });
  }

  /// Deletes checkpoint items from one job (e.g. clearing review-queue
  /// entries from the job detail page). Only the job's item records go;
  /// collected works and actresses are never touched. Job counters are
  /// decremented by the deleted items' outcomes in the same transaction
  /// so the summary never overstates what remains. Jobs that may still
  /// run on their own (queued / running / waiting for verification)
  /// reject deletion; paused and terminal jobs allow it.
  Future<int> deleteItems(String jobId, Iterable<int> itemIds) async {
    final ids = itemIds.toSet().toList(growable: false);
    if (ids.isEmpty) return 0;

    final database = await db.database;
    return database.transaction((transaction) async {
      final jobRows = await transaction.query(
        'scrape_jobs',
        where: 'id = ?',
        whereArgs: [jobId],
        limit: 1,
      );
      if (jobRows.isEmpty) return 0;
      final job = ScrapeJob.fromRow(jobRows.single);
      if (job.state == ScrapeJobState.queued ||
          job.state == ScrapeJobState.running ||
          job.state == ScrapeJobState.waitingForVerification) {
        throw StateError(
          'Checkpoint items cannot be deleted while the job may still run.',
        );
      }

      final placeholders = List.filled(ids.length, '?').join(', ');
      final itemRows = await transaction.query(
        'scrape_job_items',
        where: 'job_id = ? AND id IN ($placeholders)',
        whereArgs: [jobId, ...ids],
      );
      if (itemRows.isEmpty) return 0;
      final items = itemRows.map(ScrapeJobItem.fromRow).toList();
      final deletedIds = items.map((item) => item.id!).toList();
      final deletedPlaceholders = List.filled(
        deletedIds.length,
        '?',
      ).join(', ');

      // Events keep their history; only the item link is dropped
      // (the FK is ON DELETE SET NULL, this just makes it explicit).
      await transaction.update(
        'scrape_job_events',
        {'item_id': null},
        where: 'job_id = ? AND item_id IN ($deletedPlaceholders)',
        whereArgs: [jobId, ...deletedIds],
      );
      await transaction.delete(
        'scrape_job_items',
        where: 'job_id = ? AND id IN ($deletedPlaceholders)',
        whereArgs: [jobId, ...deletedIds],
      );

      int countOf(ScrapeJobItemState state) =>
          items.where((item) => item.state == state).length;
      final succeeded = countOf(ScrapeJobItemState.succeeded);
      final review = countOf(ScrapeJobItemState.review);
      final excluded = countOf(ScrapeJobItemState.excluded);
      final failed = countOf(ScrapeJobItemState.failed);
      final outcomes = succeeded + review + excluded + failed;
      final imageFailures = items
          .where((item) => item.missingImageVariants.isNotEmpty)
          .length;
      int atLeastZero(int value) => max(0, value);
      final detailTotal = atLeastZero(job.detailTotalCount - items.length);
      final detailCompleted = min(
        detailTotal,
        atLeastZero(job.detailCompletedCount - outcomes),
      );
      final deletedCodes = items.map((item) => item.canonicalCode).toSet();
      final retryTargets = job.retryTargetCodes
          .where((code) => !deletedCodes.contains(code))
          .toList(growable: false);

      await transaction.update(
        'scrape_jobs',
        {
          'discovered_count': atLeastZero(job.discoveredCount - items.length),
          'detail_total_count': detailTotal,
          'detail_completed_count': detailCompleted,
          'processed_count': atLeastZero(job.processedCount - outcomes),
          'saved_count': atLeastZero(job.savedCount - succeeded - review),
          'review_count': atLeastZero(job.reviewCount - review),
          'excluded_count': atLeastZero(job.excludedCount - excluded),
          'failed_count': atLeastZero(job.failedCount - failed),
          'image_failure_count': atLeastZero(
            job.imageFailureCount - imageFailures,
          ),
          'retry_target_codes': jsonEncode(retryTargets),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [jobId],
      );
      return items.length;
    });
  }

  /// Manually moves selected review items into Keep, with exactly the
  /// semantics of a category recheck deciding keep: the item state
  /// becomes succeeded, its review reason clears, and review_count
  /// drops (saved_count already included review works, so it does not
  /// change). Non-review items in the selection are untouched. Jobs
  /// that may still run on their own reject the change, same as item
  /// deletion; paused and terminal jobs allow it.
  Future<int> retainReviewItems(String jobId, Iterable<int> itemIds) async {
    final ids = itemIds.toSet().toList(growable: false);
    if (ids.isEmpty) return 0;

    final database = await db.database;
    return database.transaction((transaction) async {
      final jobRows = await transaction.query(
        'scrape_jobs',
        where: 'id = ?',
        whereArgs: [jobId],
        limit: 1,
      );
      if (jobRows.isEmpty) return 0;
      final job = ScrapeJob.fromRow(jobRows.single);
      if (job.state == ScrapeJobState.queued ||
          job.state == ScrapeJobState.running ||
          job.state == ScrapeJobState.waitingForVerification) {
        throw StateError(
          'Review items cannot be retained while the job may still run.',
        );
      }

      final placeholders = List.filled(ids.length, '?').join(', ');
      final itemRows = await transaction.query(
        'scrape_job_items',
        where: 'job_id = ? AND id IN ($placeholders) AND state = ?',
        whereArgs: [jobId, ...ids, ScrapeJobItemState.review.storageValue],
      );
      if (itemRows.isEmpty) return 0;
      final items = itemRows.map(ScrapeJobItem.fromRow).toList();
      final now = DateTime.now().toUtc().toIso8601String();

      var retained = 0;
      for (final item in items) {
        retained += await transaction.update(
          'scrape_job_items',
          {
            'state': ScrapeJobItemState.succeeded.storageValue,
            'last_error': null,
            'updated_at': now,
          },
          where: 'id = ? AND state = ?',
          whereArgs: [item.id, ScrapeJobItemState.review.storageValue],
        );
        await _insertEvent(
          transaction,
          jobId,
          itemId: item.id,
          severity: ScrapeJobEventSeverity.info,
          stage: ScrapeJobPhase.completed,
          canonicalCode: item.canonicalCode,
          message: 'category_manual_keep',
          metadata: {'manualKeep': true},
        );
      }
      if (retained == 0) return 0;

      await transaction.update(
        'scrape_jobs',
        {'review_count': max(0, job.reviewCount - retained), 'updated_at': now},
        where: 'id = ?',
        whereArgs: [jobId],
      );
      return retained;
    });
  }

  Future<ScrapeJob?> findActiveForActress(int actressId) async {
    final database = await db.database;
    final rows = await database.rawQuery(
      '''
      SELECT * FROM scrape_jobs
      WHERE actress_id = ? AND state IN (?, ?, ?, ?)
      ORDER BY updated_at DESC, created_at DESC
      LIMIT 1
      ''',
      [actressId, ...activeStates.map((state) => state.storageValue)],
    );
    return rows.isEmpty ? null : ScrapeJob.fromRow(rows.first);
  }

  Future<ScrapeJob> create({
    required int actressId,
    required String actressName,
    required String optionsSnapshot,
    required String sourceSettingsSnapshot,
    required String rulesVersionSnapshot,
    required String rulesSnapshot,
    List<String> retryTargetCodes = const [],
    String catalogScopeSuffix = '',
  }) async {
    final settings = ScrapeSourceSettings.decode(sourceSettingsSnapshot);
    final confirmed = settings.confirmedPerformers;
    final catalogScope = ([
      for (final entry in confirmed.entries)
        '${entry.key.storageValue}:${entry.value}',
      for (final source in settings.worksSources)
        if (source.isFc2 && !confirmed.containsKey(source))
          '${source.storageValue}:auto',
    ]..sort()).join(',');
    // Targeted jobs (e.g. fill-missing for a hand-picked selection)
    // queue separately from a full catalog scrape of the same actress
    // instead of being folded into it and losing their target codes.
    final scopedCatalogScope = catalogScopeSuffix.isEmpty
        ? catalogScope
        : '$catalogScope|$catalogScopeSuffix';
    final now = DateTime.now().toUtc();
    final job = ScrapeJob(
      id: _newId(actressId),
      actressId: actressId,
      actressNameSnapshot: actressName.trim(),
      state: ScrapeJobState.queued,
      phase: ScrapeJobPhase.queued,
      optionsSnapshot: optionsSnapshot,
      sourceSettingsSnapshot: sourceSettingsSnapshot,
      rulesVersionSnapshot: rulesVersionSnapshot,
      rulesSnapshot: rulesSnapshot,
      retryTargetCodes: List.unmodifiable(retryTargetCodes),
      createdAt: now,
      updatedAt: now,
    );
    final database = await db.database;
    final created = await database.transaction((transaction) async {
      final rows = await transaction.rawQuery(
        '''
        SELECT * FROM scrape_jobs
        WHERE actress_id = ? AND catalog_scope = ? AND state IN (?, ?, ?, ?)
        ORDER BY updated_at DESC, created_at DESC
        LIMIT 1
        ''',
        [
          actressId,
          scopedCatalogScope,
          ...activeStates.map((state) => state.storageValue),
        ],
      );
      if (rows.isNotEmpty) return ScrapeJob.fromRow(rows.first);
      try {
        await transaction.insert('scrape_jobs', {
          ...job.toRow(),
          'catalog_scope': scopedCatalogScope,
        });
      } on DatabaseException catch (error) {
        if (!error.isUniqueConstraintError()) rethrow;
        final concurrent = await transaction.rawQuery(
          '''
          SELECT * FROM scrape_jobs
          WHERE actress_id = ? AND catalog_scope = ? AND state IN (?, ?, ?, ?)
          ORDER BY updated_at DESC, created_at DESC
          LIMIT 1
          ''',
          [
            actressId,
            scopedCatalogScope,
            ...activeStates.map((state) => state.storageValue),
          ],
        );
        if (concurrent.isNotEmpty) return ScrapeJob.fromRow(concurrent.first);
        rethrow;
      }
      await transaction.insert('scrape_job_events', {
        'job_id': job.id,
        'severity': ScrapeJobEventSeverity.info.storageValue,
        'stage': ScrapeJobPhase.queued.storageValue,
        'message': '刮削工作已排入佇列',
        'metadata_json': '{}',
        'created_at': now.toIso8601String(),
      });
      return job;
    });
    await retainRecent();
    return created;
  }

  Future<void> updateJob(
    String id, {
    ScrapeJobState? state,
    ScrapeJobPhase? phase,
    int? discoveredCount,
    int? rawDiscoveredCount,
    int? duplicateCount,
    int? detailCompletedCount,
    int? detailTotalCount,
    int? processedCount,
    int? savedCount,
    int? excludedCount,
    int? failedCount,
    int? reviewCount,
    int? supplementalEvidenceCompletedCount,
    int? supplementalEvidenceTotalCount,
    int? imageFailureCount,
    int? attemptCount,
    List<String>? retryTargetCodes,
    DateTime? startedAt,
    DateTime? finishedAt,
    String? lastError,
    bool clearError = false,
    bool clearFinishedAt = false,
  }) async {
    final database = await db.database;
    final values = <String, Object?>{
      if (state != null) 'state': state.storageValue,
      if (phase != null) 'phase': phase.storageValue,
      'discovered_count': ?discoveredCount,
      'raw_discovered_count': ?rawDiscoveredCount,
      'duplicate_count': ?duplicateCount,
      'detail_completed_count': ?detailCompletedCount,
      'detail_total_count': ?detailTotalCount,
      'processed_count': ?processedCount,
      'saved_count': ?savedCount,
      'excluded_count': ?excludedCount,
      'failed_count': ?failedCount,
      'review_count': ?reviewCount,
      'supplemental_evidence_completed_count':
          ?supplementalEvidenceCompletedCount,
      'supplemental_evidence_total_count': ?supplementalEvidenceTotalCount,
      'image_failure_count': ?imageFailureCount,
      'attempt_count': ?attemptCount,
      if (retryTargetCodes != null)
        'retry_target_codes': jsonEncode(retryTargetCodes),
      if (startedAt != null) 'started_at': startedAt.toUtc().toIso8601String(),
      if (finishedAt != null)
        'finished_at': finishedAt.toUtc().toIso8601String(),
      if (clearFinishedAt) 'finished_at': null,
      if (clearError) 'last_error': null,
      'last_error': ?lastError,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
    if (values.length == 1) return;
    await database.update(
      'scrape_jobs',
      values,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int?> upsertItem(ScrapeJobItem item, {int? existingId}) async {
    final database = await db.database;
    final values = item.toRow();
    if (existingId != null) {
      values.remove('id');
      await database.update(
        'scrape_job_items',
        values,
        where: 'id = ?',
        whereArgs: [existingId],
      );
      return existingId;
    }
    final id = await database.insert(
      'scrape_job_items',
      values,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return id;
  }

  Future<List<ScrapeJobItem>> listItems(String jobId) async {
    final database = await db.database;
    final rows = await database.query(
      'scrape_job_items',
      where: 'job_id = ?',
      whereArgs: [jobId],
      orderBy: 'canonical_code COLLATE NOCASE ASC, id ASC',
    );
    return rows.map(ScrapeJobItem.fromRow).toList(growable: false);
  }

  Future<void> recordCategoryRecheck(
    String jobId,
    Map<String, ScrapeCategoryDecision> decisions,
  ) async {
    final database = await db.database;
    await database.transaction((txn) async {
      final rows = await txn.query(
        'scrape_jobs',
        where: 'id = ?',
        whereArgs: [jobId],
      );
      if (rows.isEmpty) return;
      final job = ScrapeJob.fromRow(rows.single);
      if (job.isActive) return;

      final now = DateTime.now().toUtc().toIso8601String();
      var confirmed = 0;
      var excluded = 0;
      for (final MapEntry(key: code, value: decision) in decisions.entries) {
        final state = switch (decision.finalAction) {
          ScrapeFinalAction.keep => ScrapeJobItemState.succeeded,
          ScrapeFinalAction.exclude => ScrapeJobItemState.excluded,
          ScrapeFinalAction.keepReview => ScrapeJobItemState.review,
        };
        final updated = await txn.rawUpdate(
          '''
          UPDATE scrape_job_items
          SET state = ?, last_error = ?, updated_at = ?, attempt_count = attempt_count + 1
          WHERE job_id = ? AND canonical_code = ? AND state = ?
          ''',
          [
            state.storageValue,
            state == ScrapeJobItemState.succeeded ? null : decision.reason,
            now,
            jobId,
            code,
            ScrapeJobItemState.review.storageValue,
          ],
        );
        if (updated == 0) continue;
        if (state == ScrapeJobItemState.succeeded) confirmed += updated;
        if (state == ScrapeJobItemState.excluded) excluded += updated;
        await _insertEvent(
          txn,
          jobId,
          severity: ScrapeJobEventSeverity.info,
          stage: ScrapeJobPhase.completed,
          canonicalCode: code,
          message: decision.reason,
          metadata: {'categoryRecheck': true, ...decision.toMetadata()},
        );
      }
      await txn.update(
        'scrape_jobs',
        {
          'review_count': max(0, job.reviewCount - confirmed - excluded),
          'saved_count': max(0, job.savedCount - excluded),
          'excluded_count': job.excludedCount + excluded,
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [jobId],
      );
    });
  }

  Future<void> upsertSourceProgress(ScrapeJobSourceProgress progress) async {
    final database = await db.database;
    final row = progress.toRow();
    // Progress updates must not erase the terminal source state recorded by
    // updateSourceResultState, which can land before the final progress
    // notification.
    await database.rawInsert(
      '''
      INSERT INTO scrape_job_source_progress (
        job_id, source, phase, current_value, total_value, total_known,
        work_code, discovered_count, state, last_error, updated_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(job_id, source) DO UPDATE SET
        phase = excluded.phase,
        current_value = excluded.current_value,
        total_value = excluded.total_value,
        total_known = excluded.total_known,
        work_code = excluded.work_code,
        discovered_count = excluded.discovered_count,
        updated_at = excluded.updated_at
      ''',
      [
        row['job_id'],
        row['source'],
        row['phase'],
        row['current_value'],
        row['total_value'],
        row['total_known'],
        row['work_code'],
        row['discovered_count'],
        row['state'],
        row['last_error'],
        row['updated_at'],
      ],
    );
  }

  /// Records a source's terminal run state (success, verificationRequired,
  /// rateLimited, ...) without disturbing its progress counters.
  Future<void> updateSourceResultState(
    String jobId, {
    required ScrapeSourceId source,
    required String state,
    String? error,
  }) async {
    final database = await db.database;
    await database.rawInsert(
      '''
      INSERT INTO scrape_job_source_progress (
        job_id, source, phase, current_value, total_value, total_known,
        discovered_count, state, last_error, updated_at
      ) VALUES (?, ?, ?, 0, 0, 0, 0, ?, ?, ?)
      ON CONFLICT(job_id, source) DO UPDATE SET
        state = excluded.state,
        last_error = excluded.last_error,
        updated_at = excluded.updated_at
      ''',
      [
        jobId,
        source.storageValue,
        ScrapeJobPhase.completed.storageValue,
        state,
        error,
        DateTime.now().toUtc().toIso8601String(),
      ],
    );
  }

  Future<List<ScrapeJobSourceProgress>> listSourceProgress(String jobId) async {
    final database = await db.database;
    final rows = await database.query(
      'scrape_job_source_progress',
      where: 'job_id = ?',
      whereArgs: [jobId],
      orderBy: 'source ASC',
    );
    return rows.map(ScrapeJobSourceProgress.fromRow).toList(growable: false);
  }

  Future<int> appendEvent(
    String jobId, {
    required ScrapeJobEventSeverity severity,
    required ScrapeJobPhase stage,
    required String message,
    int? itemId,
    String? canonicalCode,
    String? source,
    Map<String, Object?> metadata = const {},
  }) async {
    final database = await db.database;
    return _insertEvent(
      database,
      jobId,
      severity: severity,
      stage: stage,
      message: message,
      itemId: itemId,
      canonicalCode: canonicalCode,
      source: source,
      metadata: metadata,
    );
  }

  Future<int> _insertEvent(
    DatabaseExecutor database,
    String jobId, {
    required ScrapeJobEventSeverity severity,
    required ScrapeJobPhase stage,
    required String message,
    int? itemId,
    String? canonicalCode,
    String? source,
    required Map<String, Object?> metadata,
  }) => database.insert('scrape_job_events', {
    'job_id': jobId,
    'item_id': itemId,
    'canonical_code': canonicalCode,
    'source': source,
    'severity': severity.storageValue,
    'stage': stage.storageValue,
    'message': ScrapeEventSanitizer.message(message),
    'metadata_json': jsonEncode(ScrapeEventSanitizer.metadata(metadata)),
    'created_at': DateTime.now().toUtc().toIso8601String(),
  });

  Future<List<ScrapeJobEvent>> listEvents(
    String jobId, {
    int limit = 200,
  }) async {
    final database = await db.database;
    final rows = await database.query(
      'scrape_job_events',
      where: 'job_id = ?',
      whereArgs: [jobId],
      orderBy: 'created_at DESC, id DESC',
      limit: limit.clamp(1, 1000),
    );
    return rows.map(ScrapeJobEvent.fromRow).toList(growable: false);
  }

  Future<List<WorkFieldProvenance>> listWorkProvenance(int workId) async {
    final database = await db.database;
    final rows = await database.query(
      'work_field_provenance',
      where: 'work_id = ?',
      whereArgs: [workId],
      orderBy: 'field ASC',
    );
    return rows.map(WorkFieldProvenance.fromRow).toList(growable: false);
  }

  Future<int> recoverInterruptedJobs() async {
    final database = await db.database;
    final rows = await database.query(
      'scrape_jobs',
      columns: const ['id'],
      where: 'state = ?',
      whereArgs: [ScrapeJobState.running.storageValue],
    );
    for (final row in rows) {
      final id = row['id']?.toString();
      if (id == null || id.isEmpty) continue;
      await updateJob(
        id,
        state: ScrapeJobState.queued,
        phase: ScrapeJobPhase.queued,
      );
      await appendEvent(
        id,
        severity: ScrapeJobEventSeverity.warning,
        stage: ScrapeJobPhase.queued,
        message: '上次程序結束時工作未完成，已安全重新排隊',
      );
    }
    return rows.length;
  }

  Future<void> retainRecent({int limit = 100}) async {
    final database = await db.database;
    final rows = await database.rawQuery(
      '''
      SELECT id FROM scrape_jobs
      WHERE state IN (?, ?, ?, ?)
      ORDER BY finished_at DESC, updated_at DESC, created_at DESC
      LIMIT -1 OFFSET ?
      ''',
      [
        ...terminalStates.map((state) => state.storageValue),
        limit.clamp(1, 500),
      ],
    );
    for (final row in rows) {
      final id = row['id']?.toString();
      if (id != null) {
        await database.delete('scrape_jobs', where: 'id = ?', whereArgs: [id]);
      }
    }
  }

  String _newId(int actressId) {
    final now = DateTime.now().toUtc().microsecondsSinceEpoch;
    final suffix = Random().nextInt(1 << 20).toRadixString(16).padLeft(5, '0');
    return 'scrape-$actressId-$now-$suffix';
  }
}
