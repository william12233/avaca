import 'dart:convert';
import 'dart:math';

import 'package:sqflite/sqflite.dart';

import '../core/database.dart';
import '../models/new_work_tracking.dart';
import 'scrape/work_identity.dart';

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
    List<({int actressId, String actressName})> actresses,
  ) async {
    final database = await db.database;
    final now = DateTime.now().toUtc();
    final batch = TrackingBatch(
      id: _newBatchId(),
      state: TrackingBatchState.running,
      totalCount: actresses.length,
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
        'baseline_codes': jsonEncode(item.baselineCodes),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      where: 'batch_id = ? AND actress_id = ?',
      whereArgs: [item.batchId, item.actressId],
    );
  }

  /// A batch left `running` by an app exit becomes resumable `paused`; the
  /// actress who was mid-check returns to pending so resume re-checks her
  /// (her saved works are already diffed into the inbox by the caller).
  /// Returns the interrupted item, if any, before resetting it.
  Future<TrackingBatchItem?> recoverInterruptedBatch() async {
    final batch = await latestBatch();
    if (batch == null || batch.state != TrackingBatchState.running) {
      return null;
    }
    final interrupted = batch.currentItem;
    if (interrupted != null) {
      await updateItem(
        interrupted.copyWith(
          state: TrackingItemState.pending,
          clearJob: true,
          baselineCodes: const [],
        ),
      );
    }
    await updateBatch(batch.copyWith(state: TrackingBatchState.paused));
    return interrupted;
  }

  /// Uppercase canonical code keys already known for the actress: works
  /// linked to her plus works she dismissed. The tracking catalog scan
  /// stops paging after a page made only of these, and the pipeline never
  /// re-fetches them.
  Future<Set<String>> knownCodeKeys(int actressId) async {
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
    return {
      for (final row in [...linked, ...ignored])
        if (row['code']?.toString().trim() case final String code
            when code.isNotEmpty)
          _codeKey(code),
    };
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
