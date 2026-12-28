part of '../database.dart';

/// Actress/work deletion with reports for [AppDatabase], split out
/// of database.dart by responsibility. Behavior is unchanged; the
/// abstract members below are provided by [AppDatabase] itself or
/// by the sibling mixins it is composed with.
mixin _DeletionQueries {
  Future<Database> get database;
  String get imgDir;
  Future<T> runManagedImageLifecycle<T>(Future<T> Function() operation);
  DeleteTransactionCommittedCallback? get _afterDeleteTransactionCommitted;
  Future<List<String>> _pendingFileDeletionPaths(Database db);
  Future<_ValidatedManagedImage> _validateManagedImage(String imagePath);
  Future<ManagedFileCleanupReport> _flushPendingFileDeletions(
    Database db, {
    List<_FileDeletionCandidate> validatedCandidates = const [],
  });
  void _writeStructuredResult(
    String event,
    Map<String, Object?> Function() buildResult,
  );
  Future<Map<String, int>> _tableCounts(Database db);
  Future<ManagedImageStats> _managedImageStats();
  Future<DatabaseMaintenanceReport> _compactDatabaseIfNeeded(Database db);
  Future<String> _canonicalManagedImageRoot();
  Future<List<Map<String, Object?>>> getWorksForActress(int actressId);

  // 刪除指定收藏資料。保留布林入口供既有呼叫端使用。
  Future<bool> deleteActress(int actressId) async {
    return (await deleteActressWithReport(actressId)).databaseCommitted;
  }

  /// Deletes selected work rows globally, including every actress relation.
  ///
  /// Database rows and pending managed-file paths are committed atomically;
  /// physical files are validated and removed only after the transaction.
  Future<WorkDeletionReport> deleteWorksWithReport(
    Iterable<int> workIds,
  ) async {
    final requested = <int>[];
    final seen = <int>{};
    for (final id in workIds) {
      if (id > 0 && seen.add(id)) {
        requested.add(id);
      }
    }
    return runManagedImageLifecycle(() => _deleteWorksWithReport(requested));
  }

  Future<WorkDeletionReport> _deleteWorksWithReport(
    List<int> requestedWorkIds,
  ) async {
    final db = await database;
    final pendingBefore = await _pendingFileDeletionPaths(db);
    const noCleanup = ManagedFileCleanupReport();

    final candidates = <_FileDeletionCandidate>[];
    try {
      final rowsById = <int, Map<String, Object?>>{};
      for (
        var start = 0;
        start < requestedWorkIds.length;
        start += _sqliteBindBatchSize
      ) {
        final end = min(start + _sqliteBindBatchSize, requestedWorkIds.length);
        final batch = requestedWorkIds.sublist(start, end);
        final placeholders = List.filled(batch.length, '?').join(', ');
        final rows = await db.rawQuery('''
          SELECT id, card_image_path, detail_image_path
          FROM works
          WHERE id IN ($placeholders)
          ''', batch);
        for (final row in rows) {
          rowsById[row['id'] as int] = row;
        }
      }
      final validatedByStoredPath = <String, _ValidatedManagedImage>{};
      Future<_ValidatedManagedImage> validate(String storedPath) async {
        return validatedByStoredPath[storedPath] ??=
            await _validateManagedImage(storedPath);
      }

      for (final id in requestedWorkIds) {
        final row = rowsById[id];
        if (row == null) {
          continue;
        }
        final cardImagePath = row['card_image_path']?.toString();
        final detailImagePath = row['detail_image_path']?.toString();
        for (final image in [
          (kind: 'card', storedPath: cardImagePath),
          (kind: 'detail', storedPath: detailImagePath),
        ]) {
          final storedPath = image.storedPath;
          if (storedPath == null || storedPath.trim().isEmpty) {
            continue;
          }
          candidates.add(
            _FileDeletionCandidate(
              kind: image.kind,
              databaseStoredPath: storedPath,
              validated: await validate(storedPath),
              workId: id,
            ),
          );
        }
      }

      final outcome = await db.transaction<_WorkDeleteTransactionOutcome>((
        transaction,
      ) async {
        if (requestedWorkIds.isEmpty) {
          return const _WorkDeleteTransactionOutcome(
            deletedWorkIds: [],
            deletedActressWorkRows: 0,
            deletedWorkRows: 0,
          );
        }
        final existingIds = <int>[];
        for (
          var start = 0;
          start < requestedWorkIds.length;
          start += _sqliteBindBatchSize
        ) {
          final end = min(
            start + _sqliteBindBatchSize,
            requestedWorkIds.length,
          );
          final batch = requestedWorkIds.sublist(start, end);
          final placeholders = List.filled(batch.length, '?').join(', ');
          final existingRows = await transaction.rawQuery(
            'SELECT id FROM works WHERE id IN ($placeholders)',
            batch,
          );
          existingIds.addAll(existingRows.map((row) => row['id'] as int));
        }
        if (existingIds.isEmpty) {
          return const _WorkDeleteTransactionOutcome(
            deletedWorkIds: [],
            deletedActressWorkRows: 0,
            deletedWorkRows: 0,
          );
        }
        final existingIdSet = existingIds.toSet();
        var actressWorkRowsDeleted = 0;
        for (
          var start = 0;
          start < existingIds.length;
          start += _sqliteBindBatchSize
        ) {
          final end = min(start + _sqliteBindBatchSize, existingIds.length);
          final batch = existingIds.sublist(start, end);
          final placeholders = List.filled(batch.length, '?').join(', ');
          actressWorkRowsDeleted += await transaction.rawDelete(
            'DELETE FROM actress_works WHERE work_id IN ($placeholders)',
            batch,
          );
        }
        for (final candidate in candidates.where(
          (candidate) => existingIdSet.contains(candidate.workId),
        )) {
          await transaction.insert('pending_file_deletions', {
            'path': candidate.pendingPath,
          }, conflictAlgorithm: ConflictAlgorithm.ignore);
        }
        var workRowsDeleted = 0;
        for (
          var start = 0;
          start < existingIds.length;
          start += _sqliteBindBatchSize
        ) {
          final end = min(start + _sqliteBindBatchSize, existingIds.length);
          final batch = existingIds.sublist(start, end);
          final placeholders = List.filled(batch.length, '?').join(', ');
          workRowsDeleted += await transaction.rawDelete(
            'DELETE FROM works WHERE id IN ($placeholders)',
            batch,
          );
        }
        return _WorkDeleteTransactionOutcome(
          deletedWorkIds: requestedWorkIds
              .where(existingIdSet.contains)
              .toList(growable: false),
          deletedActressWorkRows: actressWorkRowsDeleted,
          deletedWorkRows: workRowsDeleted,
        );
      });

      if (outcome.deletedWorkRows == 0) {
        return WorkDeletionReport(
          databaseCommitted: false,
          requestedWorkIds: List.unmodifiable(requestedWorkIds),
          deletedWorkIds: const [],
          deletedWorkRows: 0,
          deletedActressWorkRows: 0,
          fileCleanup: noCleanup,
          cacheEvictionPaths: const [],
          pendingFileDeletionsBefore: pendingBefore,
          pendingFileDeletionsAfter: await _pendingFileDeletionPaths(db),
        );
      }

      await _afterDeleteTransactionCommitted?.call();
      final fileCleanup = await _flushPendingFileDeletions(
        db,
        validatedCandidates: candidates
            .where(
              (candidate) => outcome.deletedWorkIds.contains(candidate.workId),
            )
            .toList(growable: false),
      );
      final cachePaths = candidates
          .where(
            (candidate) => outcome.deletedWorkIds.contains(candidate.workId),
          )
          .map((candidate) => candidate.databaseStoredPath)
          .toSet()
          .toList(growable: false);
      final report = WorkDeletionReport(
        databaseCommitted: true,
        requestedWorkIds: List.unmodifiable(requestedWorkIds),
        deletedWorkIds: outcome.deletedWorkIds,
        deletedWorkRows: outcome.deletedWorkRows,
        deletedActressWorkRows: outcome.deletedActressWorkRows,
        fileCleanup: fileCleanup,
        cacheEvictionPaths: cachePaths,
        pendingFileDeletionsBefore: pendingBefore,
        pendingFileDeletionsAfter: await _pendingFileDeletionPaths(db),
      );
      _writeStructuredResult('works_delete', report.toJson);
      return report;
    } on DatabaseException catch (error) {
      stderr.writeln('作品刪除失敗: $error');
      return WorkDeletionReport(
        databaseCommitted: false,
        requestedWorkIds: List.unmodifiable(requestedWorkIds),
        deletedWorkIds: const [],
        deletedWorkRows: 0,
        deletedActressWorkRows: 0,
        fileCleanup: noCleanup,
        cacheEvictionPaths: const [],
        pendingFileDeletionsBefore: pendingBefore,
        pendingFileDeletionsAfter: await _pendingFileDeletionPaths(db),
      );
    }
  }

  // 回傳資料庫與實體圖片清理的可稽核結果，供 UI 清快取與驗收使用。
  Future<ActressDeletionReport> deleteActressWithReport(int actressId) {
    return runManagedImageLifecycle(() => _deleteActressWithReport(actressId));
  }

  Future<ActressDeletionReport> _deleteActressWithReport(int actressId) async {
    final db = await database;
    final beforeTableCounts = await _tableCounts(db);
    final beforeManagedImageStats = await _managedImageStats();
    final managedRoot = await _canonicalManagedImageRoot();
    final pendingFileDeletionsBefore = await _pendingFileDeletionPaths(db);
    const noMaintenance = DatabaseMaintenanceReport(
      walCheckpointAttempted: false,
      vacuumAttempted: false,
      vacuumCompleted: false,
    );
    _ActressDeletionSnapshot? snapshot;

    try {
      snapshot = await _loadActressDeletionSnapshot(db, actressId);
      final deletionSnapshot = snapshot;
      if (deletionSnapshot == null) {
        return ActressDeletionReport(
          databaseCommitted: false,
          beforeTableCounts: beforeTableCounts,
          afterTableCounts: beforeTableCounts,
          beforeManagedImageStats: beforeManagedImageStats,
          afterManagedImageStats: beforeManagedImageStats,
          fileCleanup: const ManagedFileCleanupReport(),
          maintenance: noMaintenance,
          cacheEvictionPaths: const [],
          actressId: actressId,
          managedRoot: managedRoot,
          remainingActressCount: beforeTableCounts['actresses'] ?? 0,
          remainingWorkCount: beforeTableCounts['works'] ?? 0,
          remainingActressWorkCount: beforeTableCounts['actress_works'] ?? 0,
          pendingFileDeletionsBefore: pendingFileDeletionsBefore,
          pendingFileDeletionsAfter: pendingFileDeletionsBefore,
        );
      }
      final outcome = await db.transaction<_DeleteTransactionOutcome?>((
        transaction,
      ) async {
        final current = await transaction.query(
          'actresses',
          columns: ['id'],
          where: 'id = ?',
          whereArgs: [actressId],
          limit: 1,
        );
        if (current.isEmpty) {
          return null;
        }

        final actressWorkRowsDeleted = await transaction.delete(
          'actress_works',
          where: 'actress_id = ?',
          whereArgs: [actressId],
        );

        final orphanWorkIds = await _findOrphanWorkIds(
          transaction,
          deletionSnapshot.workIds,
        );
        final selectedCandidates = deletionSnapshot.selectCandidates(
          orphanWorkIds,
        );
        for (final pendingPath
            in selectedCandidates
                .map((candidate) => candidate.pendingPath)
                .toSet()) {
          await transaction.insert('pending_file_deletions', {
            'path': pendingPath,
          }, conflictAlgorithm: ConflictAlgorithm.ignore);
        }

        var deletedWorkRows = 0;
        if (orphanWorkIds.isNotEmpty) {
          final placeholders = List.filled(
            orphanWorkIds.length,
            '?',
          ).join(', ');
          deletedWorkRows = await transaction.rawDelete(
            'DELETE FROM works WHERE id IN ($placeholders)',
            orphanWorkIds,
          );
        }

        final actressRowsDeleted = await transaction.delete(
          'actresses',
          where: 'id = ?',
          whereArgs: [actressId],
        );
        if (actressRowsDeleted != 1) {
          throw StateError('Actress $actressId disappeared during deletion.');
        }

        return _DeleteTransactionOutcome(
          orphanWorkIds: orphanWorkIds,
          actressRowsDeleted: actressRowsDeleted,
          actressWorkRowsDeleted: actressWorkRowsDeleted,
          deletedWorkRows: deletedWorkRows,
          fileCandidates: selectedCandidates,
          cacheEvictionPaths: selectedCandidates
              .map((candidate) => candidate.databaseStoredPath)
              .toSet()
              .toList(growable: false),
        );
      });
      if (outcome == null) {
        final afterTableCounts = await _tableCounts(db);
        return ActressDeletionReport(
          databaseCommitted: false,
          beforeTableCounts: beforeTableCounts,
          afterTableCounts: afterTableCounts,
          beforeManagedImageStats: beforeManagedImageStats,
          afterManagedImageStats: await _managedImageStats(),
          fileCleanup: const ManagedFileCleanupReport(),
          maintenance: noMaintenance,
          cacheEvictionPaths: const [],
          actressId: deletionSnapshot.actressId,
          actressImagePath: deletionSnapshot.actressImagePath,
          managedRoot: managedRoot,
          targetActressWorkCount: deletionSnapshot.targetActressWorkCount,
          snapshotWorks: deletionSnapshot.reportWorks,
          uiWorkIds: deletionSnapshot.uiWorkIds,
          remainingActressCount: afterTableCounts['actresses'] ?? 0,
          remainingWorkCount: afterTableCounts['works'] ?? 0,
          remainingActressWorkCount: afterTableCounts['actress_works'] ?? 0,
          pendingFileDeletionsBefore: pendingFileDeletionsBefore,
          pendingFileDeletionsAfter: await _pendingFileDeletionPaths(db),
        );
      }

      // 此測試鉤子位於 commit 之後、任何實體檔案處理之前，驗證重啟復原。
      await _afterDeleteTransactionCommitted?.call();

      final fileCleanup = await _flushPendingFileDeletions(
        db,
        validatedCandidates: outcome.fileCandidates,
      );
      final maintenance = await _compactDatabaseIfNeeded(db);
      final afterTableCounts = await _tableCounts(db);
      final report = ActressDeletionReport(
        databaseCommitted: true,
        beforeTableCounts: beforeTableCounts,
        afterTableCounts: afterTableCounts,
        beforeManagedImageStats: beforeManagedImageStats,
        afterManagedImageStats: await _managedImageStats(),
        fileCleanup: fileCleanup,
        maintenance: maintenance,
        cacheEvictionPaths: outcome.cacheEvictionPaths,
        actressId: deletionSnapshot.actressId,
        actressImagePath: deletionSnapshot.actressImagePath,
        managedRoot: managedRoot,
        targetActressWorkCount: deletionSnapshot.targetActressWorkCount,
        snapshotWorks: deletionSnapshot.reportWorks,
        uiWorkIds: deletionSnapshot.uiWorkIds,
        deletedActressRows: outcome.actressRowsDeleted,
        deletedActressWorkRows: outcome.actressWorkRowsDeleted,
        orphanWorkIds: outcome.orphanWorkIds,
        deletedWorkRows: outcome.deletedWorkRows,
        remainingActressCount: afterTableCounts['actresses'] ?? 0,
        remainingWorkCount: afterTableCounts['works'] ?? 0,
        remainingActressWorkCount: afterTableCounts['actress_works'] ?? 0,
        pendingFileDeletionsBefore: pendingFileDeletionsBefore,
        pendingFileDeletionsAfter: await _pendingFileDeletionPaths(db),
      );
      _writeStructuredResult('actress_delete', report.toJson);
      return report;
    } on DatabaseException catch (error) {
      stderr.writeln('刪除失敗: $error');
      final report = ActressDeletionReport(
        databaseCommitted: false,
        beforeTableCounts: beforeTableCounts,
        afterTableCounts: beforeTableCounts,
        beforeManagedImageStats: beforeManagedImageStats,
        afterManagedImageStats: beforeManagedImageStats,
        fileCleanup: const ManagedFileCleanupReport(),
        maintenance: noMaintenance,
        cacheEvictionPaths: const [],
        actressId: snapshot?.actressId ?? actressId,
        actressImagePath: snapshot?.actressImagePath,
        managedRoot: managedRoot,
        targetActressWorkCount: snapshot?.targetActressWorkCount ?? 0,
        snapshotWorks: snapshot?.reportWorks ?? const [],
        uiWorkIds: snapshot?.uiWorkIds ?? const [],
        remainingActressCount: beforeTableCounts['actresses'] ?? 0,
        remainingWorkCount: beforeTableCounts['works'] ?? 0,
        remainingActressWorkCount: beforeTableCounts['actress_works'] ?? 0,
        pendingFileDeletionsBefore: pendingFileDeletionsBefore,
        pendingFileDeletionsAfter: await _pendingFileDeletionPaths(db),
      );
      _writeStructuredResult('actress_delete', report.toJson);
      return report;
    }
  }

  Future<_ActressDeletionSnapshot?> _loadActressDeletionSnapshot(
    Database db,
    int actressId,
  ) async {
    final actressRows = await db.query(
      'actresses',
      columns: ['id', 'img_path'],
      where: 'id = ?',
      whereArgs: [actressId],
      limit: 1,
    );
    if (actressRows.isEmpty) {
      return null;
    }

    final targetCountRows = await db.rawQuery(
      'SELECT COUNT(*) AS count FROM actress_works WHERE actress_id = ?',
      [actressId],
    );
    final targetActressWorkCount =
        (targetCountRows.single['count'] as num?)?.toInt() ?? 0;
    final uiWorkIds = (await getWorksForActress(
      actressId,
    )).map((work) => work['id'] as int).toList(growable: false);

    final workRows = await db.rawQuery(
      '''
      SELECT w.id, w.card_image_path, w.detail_image_path,
             COUNT(aw_count.actress_id) AS actress_reference_count
      FROM works w
      INNER JOIN actress_works aw ON aw.work_id = w.id
      LEFT JOIN actress_works aw_count ON aw_count.work_id = w.id
      WHERE aw.actress_id = ?
      GROUP BY w.id, w.card_image_path, w.detail_image_path
      ''',
      [actressId],
    );
    final works = workRows
        .map(
          (row) => _WorkDeletionSnapshot(
            id: row['id'] as int,
            cardImagePath: row['card_image_path']?.toString(),
            detailImagePath: row['detail_image_path']?.toString(),
            actressReferenceCount:
                (row['actress_reference_count'] as num?)?.toInt() ?? 0,
          ),
        )
        .toList(growable: false);
    final validatedByStoredPath = <String, _ValidatedManagedImage>{};
    Future<_ValidatedManagedImage> validateStoredPath(String storedPath) async {
      final existing = validatedByStoredPath[storedPath];
      if (existing != null) {
        return existing;
      }
      final validated = await _validateManagedImage(storedPath);
      validatedByStoredPath[storedPath] = validated;
      return validated;
    }

    final fileCandidates = <_FileDeletionCandidate>[];
    final actressImagePath = actressRows.single['img_path']?.toString();
    if (actressImagePath != null && actressImagePath.trim().isNotEmpty) {
      fileCandidates.add(
        _FileDeletionCandidate(
          kind: 'avatar',
          databaseStoredPath: actressImagePath,
          validated: await validateStoredPath(actressImagePath),
        ),
      );
    }
    for (final work in works) {
      for (final image in [
        (kind: 'card', storedPath: work.cardImagePath),
        (kind: 'detail', storedPath: work.detailImagePath),
      ]) {
        final storedPath = image.storedPath;
        if (storedPath == null || storedPath.trim().isEmpty) {
          continue;
        }
        fileCandidates.add(
          _FileDeletionCandidate(
            kind: image.kind,
            databaseStoredPath: storedPath,
            validated: await validateStoredPath(storedPath),
            workId: work.id,
          ),
        );
      }
    }

    return _ActressDeletionSnapshot(
      actressId: actressRows.single['id'] as int,
      actressImagePath: actressImagePath,
      works: works,
      targetActressWorkCount: targetActressWorkCount,
      uiWorkIds: uiWorkIds,
      fileCandidates: fileCandidates,
    );
  }

  Future<List<int>> _findOrphanWorkIds(
    Transaction transaction,
    List<int> relatedWorkIds,
  ) async {
    if (relatedWorkIds.isEmpty) {
      return const [];
    }
    final placeholders = List.filled(relatedWorkIds.length, '?').join(', ');
    final rows = await transaction.rawQuery('''
      SELECT w.id
      FROM works w
      WHERE w.id IN ($placeholders)
        AND NOT EXISTS (
          SELECT 1 FROM actress_works aw WHERE aw.work_id = w.id
        )
      ''', relatedWorkIds);
    return rows.map((row) => row['id'] as int).toList(growable: false);
  }
}
