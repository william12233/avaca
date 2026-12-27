import 'dart:convert';
import 'dart:math';

import 'package:sqflite/sqflite.dart';

import '../core/database.dart';
import '../models/new_work_tracking.dart';
import '../models/scrape_exclusion_policy.dart';
import '../models/scrape_source_settings.dart';
import '../models/scrape_work_category.dart';
import '../models/work_scrape_options.dart';
import 'scrape/scrape_category_classifier.dart';
import 'scrape/work_identity.dart';

/// Identity of the category/policy settings an exclusion decision was
/// made under. Changing selected categories, exact rules, derived-work
/// exclusion, work/evidence sources, or the classifier/policy version
/// changes the key, so previously excluded works are re-evaluated.
String trackingSeenSettingsKey({
  required WorkScrapeOptions options,
  required Iterable<ScrapeSourceId> worksSources,
  required Iterable<ScrapeSourceId> evidenceSources,
}) {
  final categories = options.selectedCategories.storageValues.toList()..sort();
  final works = worksSources.map((s) => s.storageValue).toList()..sort();
  final evidence = evidenceSources.map((s) => s.storageValue).toList()..sort();
  return jsonEncode({
    'categories': categories,
    'autoExcludeDerivedWorks': options.autoExcludeDerivedWorks,
    'exactAllows': options.exactAllows.map((r) => r.toJson()).toList(),
    'exactDenies': options.exactDenies.map((r) => r.toJson()).toList(),
    'worksSources': works,
    'evidenceSources': evidence,
    'classifier': ScrapeCategoryClassifier.version,
    'policy': ScrapePolicySnapshot.currentPolicyVersion,
    'policyClassifier': ScrapePolicySnapshot.currentClassifierVersion,
  });
}

/// Persistence for manual new-work tracking: the latest batch, its
/// per-actress items, the new-work inbox, and dismissed-work ignores.
class NewWorkTrackingRepository {
  NewWorkTrackingRepository({required this.db});

  final AppDatabase db;

  Future<TrackingBatch?> latestBatch() async {
    final database = await db.database;
    final rows = await database.query(
      'tracking_batches',
      orderBy: 'created_at DESC, id DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _batchWithItems(database, rows.first);
  }

  Future<TrackingBatch> createBatch(
    List<({int actressId, String actressName})> actresses, {
    int excludedCount = 0,
  }) async {
    final database = await db.database;
    final now = DateTime.now().toUtc();
    final batch = TrackingBatch(
      id: _newBatchId(),
      state: TrackingBatchState.running,
      totalCount: actresses.length,
      excludedCount: excludedCount,
      foundCount: 0,
      createdAt: now,
      updatedAt: now,
      startedAt: now,
    );
    await database.transaction((transaction) async {
      // Only the latest batch is kept; inbox rows keep their batch id as a
      // plain label and are unaffected.
      await transaction.delete('tracking_batches');
      await transaction.insert('tracking_batches', _batchRow(batch));
      for (final actress in actresses) {
        await transaction.insert('tracking_batch_items', {
          'batch_id': batch.id,
          'actress_id': actress.actressId,
          'actress_name_snapshot': actress.actressName,
          'state': TrackingItemState.pending.storageValue,
          'found_count': 0,
          'baseline_codes': '[]',
          'updated_at': now.toIso8601String(),
        });
      }
    });
    return (await latestBatch())!;
  }

  Future<void> updateBatch(TrackingBatch batch) async {
    final database = await db.database;
    await database.update(
      'tracking_batches',
      _batchRow(batch.copyWith(updatedAt: DateTime.now().toUtc()))
        ..remove('id')
        ..remove('created_at'),
      where: 'id = ?',
      whereArgs: [batch.id],
    );
  }

  Future<void> updateItem(TrackingBatchItem item) async {
    final database = await db.database;
    await database.update(
      'tracking_batch_items',
      {
        'actress_name_snapshot': item.actressName,
        'state': item.state.storageValue,
        'reason': item.reason?.storageValue,
        'reason_detail': item.reasonDetail,
        'found_count': item.foundCount,
        'job_id': item.jobId,
        'duration_ms': item.durationMs,
        'discovered_count': item.discoveredCount,
        'processed_count': item.processedCount,
        'excluded_work_count': item.excludedWorkCount,
        'baseline_codes': jsonEncode(item.baselineCodes),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      where: 'batch_id = ? AND actress_id = ?',
      whereArgs: [item.batchId, item.actressId],
    );
  }

  /// Atomically adds to the batch found count. Concurrent workers must
  /// not read-modify-write the whole batch row or increments are lost.
  Future<void> addFoundCount(String batchId, int delta) async {
    if (delta == 0) return;
    final database = await db.database;
    await database.rawUpdate(
      'UPDATE tracking_batches SET found_count = found_count + ?, '
      'updated_at = ? WHERE id = ?',
      [delta, DateTime.now().toUtc().toIso8601String(), batchId],
    );
  }

  /// A batch left `running` by an app exit becomes resumable `paused`;
  /// actresses who were mid-check return to pending so resume re-checks
  /// them (their saved works are diffed into the inbox by the caller).
  /// Returns the interrupted items before resetting them.
  Future<List<TrackingBatchItem>> recoverInterruptedBatch() async {
    final batch = await latestBatch();
    if (batch == null || batch.state != TrackingBatchState.running) {
      return const [];
    }
    final interrupted = batch.runningItems;
    for (final item in interrupted) {
      await updateItem(
        item.copyWith(
          state: TrackingItemState.pending,
          clearJob: true,
          baselineCodes: const [],
        ),
      );
    }
    await updateBatch(batch.copyWith(state: TrackingBatchState.paused));
    return interrupted;
  }

  /// Records a decisive exclusion so repeat tracking checks treat the
  /// work as known under the same settings key. Called for manual
  /// scrapes too: a full manual scrape seeds the next check.
  Future<void> recordSeenExcluded({
    required int actressId,
    required String code,
    required String settingsKey,
  }) async {
    final database = await db.database;
    await database.insert('tracking_seen_works', {
      'actress_id': actressId,
      'code': code,
      'outcome': 'excluded',
      'settings_key': settingsKey,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Uppercase canonical code keys already known for the actress: works
  /// linked to her, works she dismissed, and works decisively excluded
  /// under the same category/policy settings. The tracking catalog scan
  /// stops paging after a page made only of these, and the pipeline
  /// never re-fetches them. Without the excluded set, every catalog page
  /// containing an excluded work looks "unknown", so the scan pages the
  /// whole catalog and re-fetches detail + category evidence for every
  /// excluded candidate on every check.
  Future<Set<String>> knownCodeKeys(
    int actressId, {
    WorkScrapeOptions? options,
    Iterable<ScrapeSourceId> worksSources = const [],
    Iterable<ScrapeSourceId> evidenceSources = const [],
  }) async {
    final database = await db.database;
    final linked = await database.rawQuery(
      '''
      SELECT w.code AS code FROM actress_works aw
      JOIN works w ON w.id = aw.work_id
      WHERE aw.actress_id = ?
      ''',
      [actressId],
    );
    final ignored = await database.query(
      'new_work_ignores',
      columns: const ['code'],
      where: 'actress_id = ?',
      whereArgs: [actressId],
    );
    final known = <String>{
      for (final row in [...linked, ...ignored])
        if (row['code']?.toString().trim() case final String code
            when code.isNotEmpty)
          _codeKey(code),
    };
    if (options == null) return known;
    final settingsKey = trackingSeenSettingsKey(
      options: options,
      worksSources: worksSources,
      evidenceSources: evidenceSources,
    );
    final seen = await database.query(
      'tracking_seen_works',
      columns: const ['code'],
      where: 'actress_id = ? AND outcome = ? AND settings_key = ?',
      whereArgs: [actressId, 'excluded', settingsKey],
    );
    for (final row in seen) {
      final code = row['code']?.toString().trim() ?? '';
      if (code.isNotEmpty) known.add(_codeKey(code));
    }
    // Seed from past scrape jobs (including manual full scrapes from
    // before the seen table existed): an item a previous job excluded
    // under the same selected categories, with at least the current
    // work sources, is decisive under these settings too. Changing the
    // category selection re-evaluates everything.
    final pastExcluded = await database.rawQuery(
      '''
      SELECT i.canonical_code AS code, j.options_snapshot AS options,
             j.source_settings_snapshot AS sources
      FROM scrape_job_items i
      JOIN scrape_jobs j ON j.id = i.job_id
      WHERE j.actress_id = ? AND i.state = 'excluded'
      ''',
      [actressId],
    );
    final selected = options.selectedCategories.toSet();
    final currentWorks = worksSources.toSet();
    for (final row in pastExcluded) {
      final code = row['code']?.toString().trim() ?? '';
      if (code.isEmpty || known.contains(_codeKey(code))) continue;
      final pastOptions = WorkScrapeOptions.decode(row['options']?.toString());
      if (pastOptions.selectedCategories.toSet().length != selected.length ||
          !pastOptions.selectedCategories.toSet().containsAll(selected)) {
        continue;
      }
      final pastWorks = ScrapeSourceSettings.decode(
        row['sources']?.toString(),
      ).worksSources.toSet();
      if (!pastWorks.containsAll(currentWorks)) continue;
      known.add(_codeKey(code));
    }
    return known;
  }

  /// Codes currently linked to the actress, as stored.
  Future<List<String>> linkedCodes(int actressId) async {
    final database = await db.database;
    final rows = await database.rawQuery(
      '''
      SELECT w.code AS code FROM actress_works aw
      JOIN works w ON w.id = aw.work_id
      WHERE aw.actress_id = ?
      ORDER BY w.code COLLATE NOCASE ASC
      ''',
      [actressId],
    );
    return [
      for (final row in rows)
        if (row['code']?.toString().trim() case final String code
            when code.isNotEmpty)
          code,
    ];
  }

  /// Diffs the actress's currently linked works against [baselineCodes]
  /// (captured before her check) and adds every newly linked work to the
  /// inbox, except dismissed ones. A work that already existed through
  /// another actress still counts: the link to this actress is new.
  /// Returns how many inbox rows were added.
  Future<int> collectNewWorks({
    required int actressId,
    required List<String> baselineCodes,
    required String batchId,
  }) async {
    final database = await db.database;
    final baseline = baselineCodes.map(_codeKey).toSet();
    final now = DateTime.now().toUtc().toIso8601String();
    return database.transaction((transaction) async {
      final rows = await transaction.rawQuery(
        '''
        SELECT w.id AS work_id, w.code AS code
        FROM actress_works aw
        JOIN works w ON w.id = aw.work_id
        WHERE aw.actress_id = ?
        ''',
        [actressId],
      );
      var added = 0;
      for (final row in rows) {
        final code = row['code']?.toString().trim() ?? '';
        if (code.isEmpty || baseline.contains(_codeKey(code))) continue;
        final ignored = await transaction.query(
          'new_work_ignores',
          columns: const ['code'],
          where: 'actress_id = ? AND code = ? COLLATE NOCASE',
          whereArgs: [actressId, code],
          limit: 1,
        );
        if (ignored.isNotEmpty) continue;
        final id = await transaction.insert('new_work_inbox', {
          'actress_id': actressId,
          'work_id': row['work_id'],
          'code': code,
          'batch_id': batchId,
          'discovered_at': now,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
        if (id > 0) added++;
      }
      return added;
    });
  }

  Future<List<NewWorkInboxEntry>> listInbox() async {
    final database = await db.database;
    final rows = await database.rawQuery('''
      SELECT i.id, i.actress_id, a.name AS actress_name, i.work_id,
             i.code, w.title, w.release_date, w.card_image_path,
             w.detail_image_path, i.discovered_at, i.seen_at
      FROM new_work_inbox i
      JOIN actresses a ON a.id = i.actress_id
      JOIN works w ON w.id = i.work_id
      ORDER BY i.discovered_at DESC, i.id DESC
      ''');
    return [
      for (final row in rows)
        NewWorkInboxEntry(
          id: (row['id'] as num).toInt(),
          actressId: (row['actress_id'] as num).toInt(),
          actressName: row['actress_name']?.toString() ?? '',
          workId: (row['work_id'] as num).toInt(),
          code: row['code']?.toString() ?? '',
          title: row['title']?.toString() ?? '',
          releaseDate: row['release_date']?.toString(),
          cardImagePath: row['card_image_path']?.toString(),
          detailImagePath: row['detail_image_path']?.toString(),
          discoveredAt:
              DateTime.tryParse(row['discovered_at']?.toString() ?? '') ??
              DateTime.fromMillisecondsSinceEpoch(0),
          seenAt: DateTime.tryParse(row['seen_at']?.toString() ?? ''),
        ),
    ];
  }

  Future<int> unseenCount() async {
    final database = await db.database;
    final rows = await database.rawQuery(
      'SELECT COUNT(*) AS total FROM new_work_inbox WHERE seen_at IS NULL',
    );
    return (rows.first['total'] as num?)?.toInt() ?? 0;
  }

  Future<void> markSeen(int inboxId) async {
    final database = await db.database;
    await database.update(
      'new_work_inbox',
      {'seen_at': DateTime.now().toUtc().toIso8601String()},
      where: 'id = ? AND seen_at IS NULL',
      whereArgs: [inboxId],
    );
  }

  Future<void> markAllSeen() async {
    final database = await db.database;
    await database.update('new_work_inbox', {
      'seen_at': DateTime.now().toUtc().toIso8601String(),
    }, where: 'seen_at IS NULL');
  }

  /// Removes the inbox row and remembers (actress, code) forever, so the
  /// work never reappears in later checks, even if it is deleted and
  /// rediscovered.
  Future<void> dismiss(NewWorkInboxEntry entry) async {
    final database = await db.database;
    await database.transaction((transaction) async {
      await transaction.insert('new_work_ignores', {
        'actress_id': entry.actressId,
        'code': entry.code,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
      await transaction.delete(
        'new_work_inbox',
        where: 'id = ?',
        whereArgs: [entry.id],
      );
    });
  }

  Future<void> clearSeen() async {
    final database = await db.database;
    await database.delete('new_work_inbox', where: 'seen_at IS NOT NULL');
  }

  Future<TrackingBatch> _batchWithItems(
    Database database,
    Map<String, Object?> row,
  ) async {
    final id = row['id']?.toString() ?? '';
    final itemRows = await database.query(
      'tracking_batch_items',
      where: 'batch_id = ?',
      whereArgs: [id],
      orderBy: 'actress_name_snapshot COLLATE NOCASE ASC, actress_id ASC',
    );
    return TrackingBatch(
      id: id,
      state: TrackingBatchState.parse(row['state']),
      totalCount: (row['total_count'] as num?)?.toInt() ?? 0,
      excludedCount: (row['excluded_count'] as num?)?.toInt() ?? 0,
      foundCount: (row['found_count'] as num?)?.toInt() ?? 0,
      createdAt: _date(row['created_at']) ?? DateTime.now().toUtc(),
      updatedAt: _date(row['updated_at']) ?? DateTime.now().toUtc(),
      startedAt: _date(row['started_at']),
      finishedAt: _date(row['finished_at']),
      lastError: row['last_error']?.toString(),
      items: [
        for (final item in itemRows)
          TrackingBatchItem(
            batchId: id,
            actressId: (item['actress_id'] as num).toInt(),
            actressName: item['actress_name_snapshot']?.toString() ?? '',
            state: TrackingItemState.parse(item['state']),
            reason: TrackingSkipReason.parse(item['reason']),
            reasonDetail: item['reason_detail']?.toString(),
            foundCount: (item['found_count'] as num?)?.toInt() ?? 0,
            jobId: item['job_id']?.toString(),
            durationMs: (item['duration_ms'] as num?)?.toInt(),
            discoveredCount: (item['discovered_count'] as num?)?.toInt(),
            processedCount: (item['processed_count'] as num?)?.toInt(),
            excludedWorkCount: (item['excluded_work_count'] as num?)?.toInt(),
            baselineCodes: _strings(item['baseline_codes']),
            updatedAt: _date(item['updated_at']) ?? DateTime.now().toUtc(),
          ),
      ],
    );
  }

  Map<String, Object?> _batchRow(TrackingBatch batch) => {
    'id': batch.id,
    'state': batch.state.storageValue,
    'scope': 'all',
    'total_count': batch.totalCount,
    'excluded_count': batch.excludedCount,
    'found_count': batch.foundCount,
    'created_at': batch.createdAt.toUtc().toIso8601String(),
    'started_at': batch.startedAt?.toUtc().toIso8601String(),
    'updated_at': batch.updatedAt.toUtc().toIso8601String(),
    'finished_at': batch.finishedAt?.toUtc().toIso8601String(),
    'last_error': batch.lastError,
  };

  static String _codeKey(String code) =>
      (scrapeWorkCanonicalStorageCode(code) ?? code).trim().toUpperCase();

  static DateTime? _date(Object? value) =>
      DateTime.tryParse(value?.toString() ?? '');

  static List<String> _strings(Object? value) {
    try {
      final decoded = jsonDecode(value?.toString() ?? '[]');
      return decoded is List
          ? decoded.whereType<String>().toList(growable: false)
          : const [];
    } on FormatException {
      return const [];
    }
  }

  String _newBatchId() {
    final now = DateTime.now().toUtc().microsecondsSinceEpoch;
    final suffix = Random().nextInt(1 << 20).toRadixString(16).padLeft(5, '0');
    return 'tracking-$now-$suffix';
  }
}
