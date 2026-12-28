part of '../database.dart';

/// Managed image file lifecycle for [AppDatabase].
mixin _ManagedImages {
  Future<Database> get database;
  String get imgDir;
  String get baseDir;
  ManagedFileDelete? get _deleteFileOverride;
  ManagedImageCanonicalPathResolver? get _managedImageCanonicalPathResolver;

  // ignore: unused_element -- called via sibling mixin abstract declaration
  Future<ManagedFileCleanupReport> _flushPendingFileDeletions(
    Database db, {
    List<_FileDeletionCandidate> validatedCandidates = const [],
  }) async {
    final deleted = <String>[];
    final missing = <String>[];
    final deferred = <String>[];
    final rejected = <String>[];
    final emptyDirectoriesRemoved = <String>[];
    final records = <ManagedFileCleanupRecord>[];
    final captureDiagnostics = _shouldCaptureDeletionDiagnostics;
    var deletedCount = 0;
    var deletedBytes = 0;
    var missingCount = 0;
    var deferredCount = 0;
    var rejectedCount = 0;
    final deletedFileKeys = <String>{};
    void recordDeleted(String pendingPath, _ValidatedManagedImage validated) {
      deletedCount++;
      if (captureDiagnostics) {
        deleted.add(pendingPath);
      }
      final canonicalFilePath = validated.canonicalFilePath;
      if (canonicalFilePath != null && deletedFileKeys.add(canonicalFilePath)) {
        deletedBytes += validated.bytes;
      }
    }

    void recordMissing(String pendingPath) {
      missingCount++;
      if (captureDiagnostics) {
        missing.add(pendingPath);
      }
    }

    void recordDeferred(String pendingPath) {
      deferredCount++;
      if (captureDiagnostics) {
        deferred.add(pendingPath);
      }
    }

    void recordRejected(String pendingPath) {
      rejectedCount++;
      if (captureDiagnostics) {
        rejected.add(pendingPath);
      }
    }

    final candidatesByPendingPath = <String, List<_FileDeletionCandidate>>{};
    for (final candidate in validatedCandidates) {
      candidatesByPendingPath
          .putIfAbsent(candidate.pendingPath, () => [])
          .add(candidate);
    }

    Future<void> appendRecords({
      required String pendingPath,
      required List<_FileDeletionCandidate> candidates,
      required String deleteResult,
      required int databaseReferenceCount,
      String? rejectionReason,
      required bool existsAfter,
    }) async {
      if (!captureDiagnostics) {
        return;
      }
      for (final candidate in candidates) {
        final before = candidate.validated;
        final existsBefore =
            before.exists || await _diagnosticPathExists(before);
        final bytesBefore = before.bytes == 0
            ? await _diagnosticPathBytes(before)
            : before.bytes;
        records.add(
          ManagedFileCleanupRecord(
            kind: candidate.kind,
            databaseStoredPath: candidate.databaseStoredPath,
            normalizedPath: before.normalizedPath,
            resolvedAbsolutePath: before.canonicalFilePath,
            managedRoot: before.canonicalRootPath,
            existsBefore: existsBefore,
            databaseReferenceCount: databaseReferenceCount,
            classifyResult: before.status.name,
            deleteResult: deleteResult,
            rejectionReason: rejectionReason ?? before.reason,
            existsAfter: existsAfter,
            bytesBefore: bytesBefore,
          ),
        );
      }
    }

    try {
      final pending = await db.query('pending_file_deletions');
      final referencedCounts = await _referencedManagedImageCounts(db);
      final processedKeys = <String>{};

      for (final row in pending) {
        final pendingPath = row['path']?.toString();
        if (pendingPath == null) {
          await _removePendingFileDeletion(db, null);
          recordRejected('<null>');
          _writeSecurityWarning('<null>', 'pending path is null');
          continue;
        }

        final candidates =
            candidatesByPendingPath[pendingPath] ??
            [
              _FileDeletionCandidate(
                kind: 'pending',
                databaseStoredPath: pendingPath,
                validated: await _validateManagedImage(pendingPath),
              ),
            ];
        final validated = candidates.first.validated;
        switch (validated.status) {
          case _ManagedImageStatus.missing:
            await _removePendingFileDeletion(db, pendingPath);
            recordMissing(pendingPath);
            await appendRecords(
              pendingPath: pendingPath,
              candidates: candidates,
              deleteResult: 'missing',
              databaseReferenceCount: 0,
              existsAfter: false,
            );
            continue;
          case _ManagedImageStatus.rejected:
            await _removePendingFileDeletion(db, pendingPath);
            recordRejected(pendingPath);
            _writeSecurityWarning(pendingPath, validated.reason);
            await appendRecords(
              pendingPath: pendingPath,
              candidates: candidates,
              deleteResult: 'rejected',
              databaseReferenceCount: 0,
              rejectionReason: validated.reason,
              existsAfter: await _diagnosticPathExists(validated),
            );
            continue;
          case _ManagedImageStatus.valid:
            final imageFile = validated.resolvedFile!;
            final fileKey = _fileKey(imageFile.path);
            final databaseReferenceCount = referencedCounts[fileKey] ?? 0;
            if (!processedKeys.add(fileKey)) {
              await _removePendingFileDeletion(db, pendingPath);
              recordRejected(pendingPath);
              await appendRecords(
                pendingPath: pendingPath,
                candidates: candidates,
                deleteResult: 'rejected',
                databaseReferenceCount: databaseReferenceCount,
                rejectionReason: 'duplicate canonical pending path',
                existsAfter: await imageFile.exists(),
              );
              continue;
            }
            if (databaseReferenceCount > 0) {
              await _removePendingFileDeletion(db, pendingPath);
              recordRejected(pendingPath);
              _writeSecurityWarning(
                pendingPath,
                'path remains referenced by another database row',
              );
              await appendRecords(
                pendingPath: pendingPath,
                candidates: candidates,
                deleteResult: 'rejected',
                databaseReferenceCount: databaseReferenceCount,
                rejectionReason:
                    'path remains referenced by another database row',
                existsAfter: await imageFile.exists(),
              );
              continue;
            }

            try {
              await _deleteManagedFile(validated);
              if (await imageFile.exists()) {
                recordDeferred(pendingPath);
                await appendRecords(
                  pendingPath: pendingPath,
                  candidates: candidates,
                  deleteResult: 'deferred',
                  databaseReferenceCount: databaseReferenceCount,
                  rejectionReason: 'delete completed without removing file',
                  existsAfter: true,
                );
                continue;
              }
              await _removePendingFileDeletion(db, pendingPath);
              recordDeleted(pendingPath, validated);
              await appendRecords(
                pendingPath: pendingPath,
                candidates: candidates,
                deleteResult: 'deleted',
                databaseReferenceCount: databaseReferenceCount,
                existsAfter: false,
              );
            } on FileSystemException catch (error) {
              if (!await imageFile.exists()) {
                await _removePendingFileDeletion(db, pendingPath);
                recordMissing(pendingPath);
                await appendRecords(
                  pendingPath: pendingPath,
                  candidates: candidates,
                  deleteResult: 'missing',
                  databaseReferenceCount: databaseReferenceCount,
                  existsAfter: false,
                );
              } else {
                recordDeferred(pendingPath);
                stderr.writeln('圖片刪除失敗，將於下次啟動重試: $error');
                await appendRecords(
                  pendingPath: pendingPath,
                  candidates: candidates,
                  deleteResult: 'deferred',
                  databaseReferenceCount: databaseReferenceCount,
                  rejectionReason: error.message,
                  existsAfter: true,
                );
              }
            }
        }
      }
      emptyDirectoriesRemoved.addAll(
        await _pruneEmptyManagedImageDirectories(),
      );
    } on DatabaseException catch (error) {
      stderr.writeln('待刪圖片清理資料庫操作失敗: $error');
    } on FileSystemException catch (error) {
      stderr.writeln('待刪圖片暫時無法驗證，將於下次啟動重試: $error');
    }

    return ManagedFileCleanupReport(
      deleted: deleted,
      missing: missing,
      deferred: deferred,
      rejected: rejected,
      emptyDirectoriesRemoved: emptyDirectoriesRemoved,
      records: records,
      deletedCount: deletedCount,
      deletedBytes: deletedBytes,
      missingCount: missingCount,
      deferredCount: deferredCount,
      rejectedCount: rejectedCount,
    );
  }

  Future<Map<String, int>> _referencedManagedImageCounts(Database db) async {
    final referencedPaths = <String>{
      ...(await db.query(
        'actresses',
        columns: ['img_path'],
      )).map((row) => row['img_path']?.toString()).whereType<String>(),
      ...(await db.query(
            'works',
            columns: ['card_image_path', 'detail_image_path'],
          ))
          .expand(
            (work) => [
              work['card_image_path']?.toString(),
              work['detail_image_path']?.toString(),
            ],
          )
          .whereType<String>(),
    }..removeWhere((value) => value.trim().isEmpty);
    final counts = <String, int>{};
    for (final referencedPath in referencedPaths) {
      final validated = await _validateManagedImage(referencedPath);
      if (validated.status == _ManagedImageStatus.valid) {
        final key = _fileKey(validated.resolvedFile!.path);
        counts[key] = (counts[key] ?? 0) + 1;
      }
    }
    return counts;
  }

  Future<bool> _diagnosticPathExists(_ValidatedManagedImage validation) async {
    final candidatePath =
        validation.canonicalFilePath ?? validation.normalizedPath;
    return candidatePath != null && await File(candidatePath).exists();
  }

  Future<int> _diagnosticPathBytes(_ValidatedManagedImage validation) async {
    final candidatePath =
        validation.canonicalFilePath ?? validation.normalizedPath;
    if (candidatePath == null) {
      return 0;
    }
    try {
      return await File(candidatePath).length();
    } on FileSystemException {
      return 0;
    }
  }

  Future<void> _removePendingFileDeletion(Database db, String? pendingPath) {
    if (pendingPath == null) {
      return db.delete('pending_file_deletions', where: 'path IS NULL');
    }
    return db.delete(
      'pending_file_deletions',
      where: 'path = ?',
      whereArgs: [pendingPath],
    );
  }

  Future<void> _deleteManagedFile(_ValidatedManagedImage validated) {
    final file = validated.resolvedFile;
    if (file == null) {
      throw StateError('Only a validated managed image may be deleted.');
    }
    return _deleteFileOverride?.call(file) ?? file.delete();
  }

  Future<_ValidatedManagedImage> _validateManagedImage(String imagePath) async {
    final trimmed = imagePath.trim();
    final lexicalRoot = path.normalize(
      path.absolute(_normalizeAndroidPrivateDataAlias(imgDir)),
    );
    final managedRoot = await _canonicalManagedImageRoot();
    if (trimmed.isEmpty) {
      return _ValidatedManagedImage.rejected(
        originalPath: imagePath,
        reason: 'path is empty',
        normalizedPath: null,
        managedRoot: managedRoot,
      );
    }
    final candidates = _managedImagePathCandidates(trimmed);
    String? safeMissingPath;
    String? rejectedPath;
    String? rejectedReason;

    for (final candidate in candidates) {
      final lexicalPath = path.normalize(path.absolute(candidate));
      if (!_isWithinPath(lexicalRoot, lexicalPath)) {
        rejectedPath ??= lexicalPath;
        rejectedReason ??= 'path is outside image root';
        continue;
      }
      safeMissingPath ??= lexicalPath;

      final entityType = await FileSystemEntity.type(
        lexicalPath,
        followLinks: false,
      );
      if (entityType == FileSystemEntityType.notFound) {
        continue;
      }
      if (entityType != FileSystemEntityType.file) {
        rejectedPath = lexicalPath;
        rejectedReason = 'path is not a regular image file';
        continue;
      }
      if (!_isManagedImageFile(lexicalPath)) {
        rejectedPath = lexicalPath;
        rejectedReason = 'path is not a supported image file';
        continue;
      }

      final resolvedPath = path.normalize(
        _normalizeAndroidPrivateDataAlias(
          await File(lexicalPath).resolveSymbolicLinks(),
        ),
      );
      if (!_isWithinPath(managedRoot, resolvedPath)) {
        rejectedPath = lexicalPath;
        rejectedReason = 'canonical path resolves outside image root';
        continue;
      }
      final imageFile = File(resolvedPath);
      return _ValidatedManagedImage.valid(
        originalPath: imagePath,
        resolvedFile: imageFile,
        normalizedPath: lexicalPath,
        canonicalFilePath: resolvedPath,
        canonicalRootPath: managedRoot,
        exists: true,
        bytes: await imageFile.length(),
      );
    }

    if (safeMissingPath != null) {
      return _ValidatedManagedImage.missing(
        originalPath: imagePath,
        normalizedPath: safeMissingPath,
        managedRoot: managedRoot,
      );
    }
    return _ValidatedManagedImage.rejected(
      originalPath: imagePath,
      reason: rejectedReason ?? 'path cannot be resolved under image root',
      normalizedPath: rejectedPath,
      managedRoot: managedRoot,
    );
  }

  List<String> _managedImagePathCandidates(String storedPath) {
    final mappedStoredPath =
        _managedImageCanonicalPathResolver?.call(storedPath) ?? storedPath;
    final fileUri = Uri.tryParse(mappedStoredPath);
    if (fileUri != null && fileUri.scheme.toLowerCase() == 'file') {
      try {
        return [
          path.normalize(
            path.absolute(
              _normalizeAndroidPrivateDataAlias(
                fileUri.toFilePath(windows: Platform.isWindows),
              ),
            ),
          ),
        ];
      } on ArgumentError {
        return const [];
      } on UnsupportedError {
        return const [];
      }
    }

    final resolvedStoredPath = _normalizeAndroidPrivateDataAlias(
      mappedStoredPath,
    );
    final slashPath = resolvedStoredPath.replaceAll('\\', '/');
    if (slashPath == '/works' || slashPath.startsWith('/works/')) {
      final suffix = slashPath == '/works'
          ? ''
          : slashPath.substring('/works/'.length);
      return [path.normalize(path.join(imgDir, 'works', suffix))];
    }
    if (path.isAbsolute(resolvedStoredPath)) {
      return [path.normalize(path.absolute(resolvedStoredPath))];
    }

    final documentsDirectory = path.dirname(baseDir);
    final candidates = <String>[];
    void addCandidate(String candidate) {
      final normalized = path.normalize(path.absolute(candidate));
      if (!candidates.contains(normalized)) {
        candidates.add(normalized);
      }
    }

    if (slashPath == 'works' || slashPath.startsWith('works/')) {
      addCandidate(path.join(imgDir, 'scraped', resolvedStoredPath));
    }
    addCandidate(path.join(imgDir, resolvedStoredPath));
    addCandidate(path.join(baseDir, resolvedStoredPath));
    addCandidate(path.join(documentsDirectory, resolvedStoredPath));
    if (!slashPath.contains('/')) {
      addCandidate(path.join(imgDir, 'scraped', 'works', resolvedStoredPath));
    }
    return candidates;
  }

  String _normalizeAndroidPrivateDataAlias(String candidatePath) {
    const userDataPrefix = '/data/user/0/';
    if (candidatePath.replaceAll('\\', '/').startsWith(userDataPrefix)) {
      return '/data/data/${candidatePath.substring(userDataPrefix.length)}';
    }
    return candidatePath;
  }

  bool _isWithinPath(String root, String candidate) {
    final comparableRoot = Platform.isWindows ? root.toLowerCase() : root;
    final comparableCandidate = Platform.isWindows
        ? candidate.toLowerCase()
        : candidate;
    return path.equals(comparableRoot, comparableCandidate) ||
        path.isWithin(comparableRoot, comparableCandidate);
  }

  bool _isManagedImageFile(String filePath) {
    const supportedExtensions = {'.jpg', '.jpeg', '.png', '.webp', '.gif'};
    return supportedExtensions.contains(path.extension(filePath).toLowerCase());
  }

  Future<String> _canonicalManagedImageRoot() async {
    return path.normalize(
      _normalizeAndroidPrivateDataAlias(
        await Directory(imgDir).resolveSymbolicLinks(),
      ),
    );
  }

  Future<List<String>> _pruneEmptyManagedImageDirectories() async {
    final root = Directory(imgDir);
    if (!await root.exists()) {
      return const [];
    }
    final managedRoot = await _canonicalManagedImageRoot();
    final directories = <Directory>[];
    await for (final entity in root.list(recursive: true, followLinks: false)) {
      if (entity is Directory) {
        directories.add(entity);
      }
    }
    directories.sort((a, b) => b.path.length.compareTo(a.path.length));

    final removed = <String>[];
    for (final directory in directories) {
      final resolvedPath = path.normalize(
        _normalizeAndroidPrivateDataAlias(
          await directory.resolveSymbolicLinks(),
        ),
      );
      if (!_isWithinPath(managedRoot, resolvedPath)) {
        _writeSecurityWarning(
          directory.path,
          'directory resolves outside image root',
        );
        continue;
      }
      try {
        if (await directory.list(followLinks: false).isEmpty) {
          await directory.delete();
          removed.add(directory.path);
        }
      } on FileSystemException catch (error) {
        stderr.writeln('空圖片目錄清理失敗: $error');
      }
    }
    return removed;
  }

  // checkpoint 每次在 transaction 外執行；只有足夠多空頁時才進行 VACUUM。
  // ignore: unused_element -- called via sibling mixin abstract declaration
  Future<DatabaseMaintenanceReport> _compactDatabaseIfNeeded(
    Database db,
  ) async {
    var walCheckpointAttempted = false;
    var vacuumAttempted = false;
    var vacuumCompleted = false;
    try {
      walCheckpointAttempted = true;
      await db.execute('PRAGMA wal_checkpoint(TRUNCATE)');
    } on DatabaseException catch (error) {
      stderr.writeln('SQLite WAL checkpoint 失敗: $error');
    }

    try {
      final rows = await db.rawQuery('PRAGMA freelist_count');
      final freePages = (rows.single.values.single as num?)?.toInt() ?? 0;
      if (freePages >= 32) {
        vacuumAttempted = true;
        await db.execute('VACUUM');
        vacuumCompleted = true;
      }
    } on DatabaseException catch (error) {
      stderr.writeln('SQLite 壓縮失敗: $error');
    }

    return DatabaseMaintenanceReport(
      walCheckpointAttempted: walCheckpointAttempted,
      vacuumAttempted: vacuumAttempted,
      vacuumCompleted: vacuumCompleted,
    );
  }

  // ignore: unused_element -- called via sibling mixin abstract declaration
  Future<Map<String, int>> _tableCounts(Database db) async {
    const tables = [
      'actresses',
      'works',
      'actress_works',
      'pending_file_deletions',
    ];
    final counts = <String, int>{};
    for (final table in tables) {
      final rows = await db.rawQuery('SELECT COUNT(*) AS count FROM $table');
      counts[table] = (rows.single['count'] as num).toInt();
    }
    return counts;
  }

  // ignore: unused_element -- called via sibling mixin abstract declaration
  Future<ManagedImageStats> _managedImageStats() async {
    final root = Directory(imgDir);
    if (!await root.exists()) {
      return const ManagedImageStats(fileCount: 0, totalBytes: 0);
    }
    var fileCount = 0;
    var totalBytes = 0;
    await for (final entity in root.list(recursive: true, followLinks: false)) {
      if (entity is File) {
        fileCount++;
        totalBytes += await entity.length();
      }
    }
    return ManagedImageStats(fileCount: fileCount, totalBytes: totalBytes);
  }

  // ignore: unused_element -- called via sibling mixin abstract declaration
  Future<List<String>> _pendingFileDeletionPaths(Database db) async {
    final rows = await db.query(
      'pending_file_deletions',
      columns: ['path'],
      orderBy: 'path ASC',
    );
    return rows
        .map((row) => row['path']?.toString())
        .whereType<String>()
        .toList(growable: false);
  }

  bool get _shouldCaptureDeletionDiagnostics {
    var isDebugBuild = false;
    assert(() {
      isDebugBuild = true;
      return true;
    }());
    return isDebugBuild;
  }

  void _writeStructuredResult(
    String event,
    Map<String, Object?> Function() buildResult,
  ) {
    assert(() {
      stderr.writeln(jsonEncode({'event': event, ...buildResult()}));
      return true;
    }());
  }

  void _writeSecurityWarning(String path, String? reason) {
    _writeStructuredResult(
      'managed_image_rejected',
      () => {
        'path': path,
        'reason': reason ?? 'managed image validation failed',
      },
    );
  }

  String _fileKey(String filePath) {
    final normalized = path.normalize(path.absolute(filePath));
    return Platform.isWindows ? normalized.toLowerCase() : normalized;
  }

  // 建立設定資料表。
}

class _ManagedImageLifecycleOwner {
  _ManagedImageLifecycleOwner(this.database);

  final AppDatabase database;
  bool acceptingNestedOperations = true;
  var _nestedOperationCount = 0;
  Completer<void>? _nestedOperationsFinished;

  Future<T> runNested<T>(Future<T> Function() operation) async {
    _nestedOperationCount++;
    try {
      return await operation();
    } finally {
      _nestedOperationCount--;
      if (_nestedOperationCount == 0) {
        _nestedOperationsFinished?.complete();
      }
    }
  }

  Future<void> close() async {
    acceptingNestedOperations = false;
    if (_nestedOperationCount > 0) {
      await (_nestedOperationsFinished ??= Completer<void>()).future;
    }
  }
}

class _ActressDeletionSnapshot {
  const _ActressDeletionSnapshot({
    required this.actressId,
    required this.actressImagePath,
    required this.works,
    required this.targetActressWorkCount,
    required this.uiWorkIds,
    required this.fileCandidates,
  });

  final int actressId;
  final String? actressImagePath;
  final List<_WorkDeletionSnapshot> works;
  final int targetActressWorkCount;
  final List<int> uiWorkIds;
  final List<_FileDeletionCandidate> fileCandidates;

  List<int> get workIds => works.map((work) => work.id).toList(growable: false);

  List<ActressDeletionSnapshotWork> get reportWorks => works
      .map(
        (work) => ActressDeletionSnapshotWork(
          workId: work.id,
          cardImagePath: work.cardImagePath,
          detailImagePath: work.detailImagePath,
          actressReferenceCount: work.actressReferenceCount,
        ),
      )
      .toList(growable: false);

  List<_FileDeletionCandidate> selectCandidates(List<int> orphanWorkIds) {
    final orphanIds = orphanWorkIds.toSet();
    return fileCandidates
        .where(
          (candidate) =>
              candidate.workId == null || orphanIds.contains(candidate.workId),
        )
        .toList(growable: false);
  }
}

class _WorkDeletionSnapshot {
  const _WorkDeletionSnapshot({
    required this.id,
    required this.cardImagePath,
    required this.detailImagePath,
    required this.actressReferenceCount,
  });

  final int id;
  final String? cardImagePath;
  final String? detailImagePath;
  final int actressReferenceCount;
}

class _DeleteTransactionOutcome {
  const _DeleteTransactionOutcome({
    required this.orphanWorkIds,
    required this.actressRowsDeleted,
    required this.actressWorkRowsDeleted,
    required this.deletedWorkRows,
    required this.fileCandidates,
    required this.cacheEvictionPaths,
  });

  final List<int> orphanWorkIds;
  final int actressRowsDeleted;
  final int actressWorkRowsDeleted;
  final int deletedWorkRows;
  final List<_FileDeletionCandidate> fileCandidates;
  final List<String> cacheEvictionPaths;
}

class _WorkDeleteTransactionOutcome {
  const _WorkDeleteTransactionOutcome({
    required this.deletedWorkIds,
    required this.deletedActressWorkRows,
    required this.deletedWorkRows,
  });

  final List<int> deletedWorkIds;
  final int deletedActressWorkRows;
  final int deletedWorkRows;
}

class _FileDeletionCandidate {
  const _FileDeletionCandidate({
    required this.kind,
    required this.databaseStoredPath,
    required this.validated,
    this.workId,
  });

  final String kind;
  final String databaseStoredPath;
  final _ValidatedManagedImage validated;
  final int? workId;

  String get pendingPath => validated.pendingPath;
}

enum _ManagedImageStatus { valid, missing, rejected }

class _ValidatedManagedImage {
  const _ValidatedManagedImage._({
    required this.originalPath,
    required this.status,
    required this.resolvedFile,
    required this.reason,
    required this.normalizedPath,
    required this.canonicalFilePath,
    required this.canonicalRootPath,
    required this.exists,
    required this.bytes,
  });

  const _ValidatedManagedImage.valid({
    required String originalPath,
    required File resolvedFile,
    required String normalizedPath,
    required String canonicalFilePath,
    required String canonicalRootPath,
    required bool exists,
    required int bytes,
  }) : this._(
         originalPath: originalPath,
         status: _ManagedImageStatus.valid,
         resolvedFile: resolvedFile,
         reason: null,
         normalizedPath: normalizedPath,
         canonicalFilePath: canonicalFilePath,
         canonicalRootPath: canonicalRootPath,
         exists: exists,
         bytes: bytes,
       );

  const _ValidatedManagedImage.missing({
    required String originalPath,
    required String normalizedPath,
    required String managedRoot,
  }) : this._(
         originalPath: originalPath,
         status: _ManagedImageStatus.missing,
         resolvedFile: null,
         reason: null,
         normalizedPath: normalizedPath,
         canonicalFilePath: normalizedPath,
         canonicalRootPath: managedRoot,
         exists: false,
         bytes: 0,
       );

  const _ValidatedManagedImage.rejected({
    required String originalPath,
    required String reason,
    required String? normalizedPath,
    required String managedRoot,
  }) : this._(
         originalPath: originalPath,
         status: _ManagedImageStatus.rejected,
         resolvedFile: null,
         reason: reason,
         normalizedPath: normalizedPath,
         canonicalFilePath: null,
         canonicalRootPath: managedRoot,
         exists: false,
         bytes: 0,
       );

  final String originalPath;
  final _ManagedImageStatus status;
  final File? resolvedFile;
  final String? reason;
  final String? normalizedPath;
  final String? canonicalFilePath;
  final String canonicalRootPath;
  final bool exists;
  final int bytes;

  String get pendingPath => canonicalFilePath ?? normalizedPath ?? originalPath;
}
