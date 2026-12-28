import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../models/actress_merge.dart';
import '../models/catalog_identity.dart';
import '../models/global_search.dart';
import '../models/scrape_source_settings.dart';
import '../models/scraped_actress_details.dart';
import '../models/scrape_job.dart';
import '../models/work.dart';
import '../models/work_storage.dart';
import 'platform_adapter.dart';
import 'work_code.dart';

part 'database/actress_merge.dart';
part 'database/collection_queries.dart';
part 'database/managed_images.dart';
part 'database/schema.dart';

part 'database/transfers.dart';

typedef ManagedFileDelete = Future<void> Function(File file);
typedef DeleteTransactionCommittedCallback = Future<void> Function();
typedef ManagedImageCanonicalPathResolver = String Function(String path);

class ManagedImageStats {
  const ManagedImageStats({required this.fileCount, required this.totalBytes});

  final int fileCount;
  final int totalBytes;

  Map<String, int> toJson() => {
    'file_count': fileCount,
    'total_bytes': totalBytes,
  };
}

class ManagedFileCleanupReport {
  const ManagedFileCleanupReport({
    this.deleted = const [],
    this.missing = const [],
    this.deferred = const [],
    this.rejected = const [],
    this.emptyDirectoriesRemoved = const [],
    this.records = const [],
    this.deletedCount = 0,
    this.deletedBytes = 0,
    this.missingCount = 0,
    this.deferredCount = 0,
    this.rejectedCount = 0,
  });

  final List<String> deleted;
  final List<String> missing;
  final List<String> deferred;
  final List<String> rejected;
  final List<String> emptyDirectoriesRemoved;
  final List<ManagedFileCleanupRecord> records;
  final int deletedCount;
  final int deletedBytes;
  final int missingCount;
  final int deferredCount;
  final int rejectedCount;

  Map<String, Object?> toJson() => {
    'deleted': deleted,
    'missing': missing,
    'deferred': deferred,
    'rejected': rejected,
    'empty_directories_removed': emptyDirectoriesRemoved,
    'deleted_count': deletedCount,
    'deleted_bytes': deletedBytes,
    'missing_count': missingCount,
    'deferred_count': deferredCount,
    'rejected_count': rejectedCount,
    'records': records.map((record) => record.toJson()).toList(),
  };
}

class ManagedFileCleanupRecord {
  const ManagedFileCleanupRecord({
    required this.kind,
    required this.databaseStoredPath,
    required this.normalizedPath,
    required this.resolvedAbsolutePath,
    required this.managedRoot,
    required this.existsBefore,
    required this.databaseReferenceCount,
    required this.classifyResult,
    required this.deleteResult,
    required this.rejectionReason,
    required this.existsAfter,
    required this.bytesBefore,
  });

  final String kind;
  final String databaseStoredPath;
  final String? normalizedPath;
  final String? resolvedAbsolutePath;
  final String managedRoot;
  final bool existsBefore;
  final int databaseReferenceCount;
  final String classifyResult;
  final String deleteResult;
  final String? rejectionReason;
  final bool existsAfter;
  final int bytesBefore;

  Map<String, Object?> toJson() => {
    'kind': kind,
    'database_stored_path': databaseStoredPath,
    'normalized_path': normalizedPath,
    'resolved_absolute_path': resolvedAbsolutePath,
    'managed_root': managedRoot,
    'exists_before': existsBefore,
    'database_reference_count': databaseReferenceCount,
    'classify_result': classifyResult,
    'delete_result': deleteResult,
    'rejection_reason': rejectionReason,
    'exists_after': existsAfter,
    'bytes_before': bytesBefore,
  };
}

class DuplicateActressNameException implements Exception {
  const DuplicateActressNameException();
}

class ActressDeletionSnapshotWork {
  const ActressDeletionSnapshotWork({
    required this.workId,
    required this.cardImagePath,
    required this.detailImagePath,
    required this.actressReferenceCount,
  });

  final int workId;
  final String? cardImagePath;
  final String? detailImagePath;
  final int actressReferenceCount;

  Map<String, Object?> toJson() => {
    'work_id': workId,
    'card_image_path': cardImagePath,
    'detail_image_path': detailImagePath,
    'actress_reference_count': actressReferenceCount,
  };
}

class DatabaseMaintenanceReport {
  const DatabaseMaintenanceReport({
    required this.walCheckpointAttempted,
    required this.vacuumAttempted,
    required this.vacuumCompleted,
  });

  final bool walCheckpointAttempted;
  final bool vacuumAttempted;
  final bool vacuumCompleted;

  Map<String, bool> toJson() => {
    'wal_checkpoint_attempted': walCheckpointAttempted,
    'vacuum_attempted': vacuumAttempted,
    'vacuum_completed': vacuumCompleted,
  };
}

class ActressDeletionReport {
  const ActressDeletionReport({
    required this.databaseCommitted,
    required this.beforeTableCounts,
    required this.afterTableCounts,
    required this.beforeManagedImageStats,
    required this.afterManagedImageStats,
    required this.fileCleanup,
    required this.maintenance,
    required this.cacheEvictionPaths,
    this.actressId,
    this.actressImagePath,
    this.managedRoot = '',
    this.targetActressWorkCount = 0,
    this.snapshotWorks = const [],
    this.uiWorkIds = const [],
    this.deletedActressRows = 0,
    this.deletedActressWorkRows = 0,
    this.orphanWorkIds = const [],
    this.deletedWorkRows = 0,
    this.remainingActressCount = 0,
    this.remainingWorkCount = 0,
    this.remainingActressWorkCount = 0,
    this.pendingFileDeletionsBefore = const [],
    this.pendingFileDeletionsAfter = const [],
  });

  final bool databaseCommitted;
  final Map<String, int> beforeTableCounts;
  final Map<String, int> afterTableCounts;
  final ManagedImageStats beforeManagedImageStats;
  final ManagedImageStats afterManagedImageStats;
  final ManagedFileCleanupReport fileCleanup;
  final DatabaseMaintenanceReport maintenance;
  final List<String> cacheEvictionPaths;
  final int? actressId;
  final String? actressImagePath;
  final String managedRoot;
  final int targetActressWorkCount;
  final List<ActressDeletionSnapshotWork> snapshotWorks;
  final List<int> uiWorkIds;
  final int deletedActressRows;
  final int deletedActressWorkRows;
  final List<int> orphanWorkIds;
  final int deletedWorkRows;
  final int remainingActressCount;
  final int remainingWorkCount;
  final int remainingActressWorkCount;
  final List<String> pendingFileDeletionsBefore;
  final List<String> pendingFileDeletionsAfter;

  int get snapshotWorkCount => snapshotWorks.length;
  List<ManagedFileCleanupRecord> get fileRecords => fileCleanup.records;

  int get deletedBytes => fileCleanup.deletedBytes;

  Map<String, Object?> toJson() => {
    'database_committed': databaseCommitted,
    'actress_id': actressId,
    'actress_img_path': actressImagePath,
    'tables': {'before': beforeTableCounts, 'after': afterTableCounts},
    'database_before': {
      'actress_count': beforeTableCounts['actresses'] ?? 0,
      'work_count': beforeTableCounts['works'] ?? 0,
      'actress_work_count': beforeTableCounts['actress_works'] ?? 0,
      'target_actress_work_count': targetActressWorkCount,
    },
    'snapshot_work_count': snapshotWorkCount,
    'snapshot_works': snapshotWorks.map((work) => work.toJson()).toList(),
    'ui_work_ids': uiWorkIds,
    'transaction': {
      'deleted_actress_rows': deletedActressRows,
      'deleted_actress_work_rows': deletedActressWorkRows,
      'orphan_work_ids': orphanWorkIds,
      'deleted_work_rows': deletedWorkRows,
      'remaining_actress_count': remainingActressCount,
      'remaining_work_count': remainingWorkCount,
      'remaining_actress_work_count': remainingActressWorkCount,
      'database_committed': databaseCommitted,
    },
    'managed_images': {
      'managed_root': managedRoot,
      'before': beforeManagedImageStats.toJson(),
      'after': afterManagedImageStats.toJson(),
      'files_before': beforeManagedImageStats.fileCount,
      'bytes_before': beforeManagedImageStats.totalBytes,
      'deleted_count': fileCleanup.deletedCount,
      'deleted_bytes': deletedBytes,
      'missing_count': fileCleanup.missingCount,
      'deferred_count': fileCleanup.deferredCount,
      'rejected_count': fileCleanup.rejectedCount,
      'files_after': afterManagedImageStats.fileCount,
      'bytes_after': afterManagedImageStats.totalBytes,
    },
    'files': fileRecords.map((record) => record.toJson()).toList(),
    'pending_file_deletions': {
      'before': pendingFileDeletionsBefore,
      'after': pendingFileDeletionsAfter,
    },
    'file_cleanup': fileCleanup.toJson(),
    'maintenance': maintenance.toJson(),
  };
}

/// Auditable result of deleting works globally from the local database.
///
/// A work is shared by zero or more actresses through [actress_works].  The
/// deletion operation removes the selected work rows and every relation in a
/// single transaction, then performs managed-image cleanup after commit.
class WorkDeletionReport {
  const WorkDeletionReport({
    required this.databaseCommitted,
    required this.requestedWorkIds,
    required this.deletedWorkIds,
    required this.deletedWorkRows,
    required this.deletedActressWorkRows,
    required this.fileCleanup,
    required this.cacheEvictionPaths,
    required this.pendingFileDeletionsBefore,
    required this.pendingFileDeletionsAfter,
  });

  final bool databaseCommitted;
  final List<int> requestedWorkIds;
  final List<int> deletedWorkIds;
  final int deletedWorkRows;
  final int deletedActressWorkRows;
  final ManagedFileCleanupReport fileCleanup;
  final List<String> cacheEvictionPaths;
  final List<String> pendingFileDeletionsBefore;
  final List<String> pendingFileDeletionsAfter;

  Map<String, Object?> toJson() => {
    'database_committed': databaseCommitted,
    'requested_work_ids': requestedWorkIds,
    'deleted_work_ids': deletedWorkIds,
    'deleted_work_rows': deletedWorkRows,
    'deleted_actress_work_rows': deletedActressWorkRows,
    'cache_eviction_paths': cacheEvictionPaths,
    'pending_file_deletions': {
      'before': pendingFileDeletionsBefore,
      'after': pendingFileDeletionsAfter,
    },
    'file_cleanup': fileCleanup.toJson(),
  };
}

class AppDatabase {
  static const int _sqliteBindBatchSize = 500;

  AppDatabase()
    : _baseDirOverride = null,
      _databaseFactoryOverride = null,
      _deleteFileOverride = null,
      _afterDeleteTransactionCommitted = null,
      _managedImageCanonicalPathResolver = null;

  AppDatabase.forTesting({
    required String baseDir,
    required DatabaseFactory databaseFactory,
    ManagedFileDelete? deleteFile,
    DeleteTransactionCommittedCallback? afterDeleteTransactionCommitted,
    ManagedImageCanonicalPathResolver? managedImageCanonicalPathResolver,
  }) : _baseDirOverride = baseDir,
       _databaseFactoryOverride = databaseFactory,
       _deleteFileOverride = deleteFile,
       _afterDeleteTransactionCommitted = afterDeleteTransactionCommitted,
       _managedImageCanonicalPathResolver = managedImageCanonicalPathResolver;

  static const String appName = 'AVACA';
  static const String databaseFileName = 'avaca.db';

  late final String baseDir;
  late final String imgDir;
  late final String dbPath;

  final String? _baseDirOverride;
  final DatabaseFactory? _databaseFactoryOverride;
  final ManagedFileDelete? _deleteFileOverride;
  final DeleteTransactionCommittedCallback? _afterDeleteTransactionCommitted;
  final ManagedImageCanonicalPathResolver? _managedImageCanonicalPathResolver;
  Database? _database;
  bool _initialized = false;
  bool _pathsInitialized = false;
  Future<void>? _initializing;
  Future<void> _managedImageLifecycleTail = Future.value();
  static final Object _managedImageLifecycleZoneKey = Object();

  // 讓圖片檔寫入與資料庫參照成為一個不可交錯的生命週期。
  Future<T> runManagedImageLifecycle<T>(Future<T> Function() operation) async {
    final owner = Zone.current[_managedImageLifecycleZoneKey];
    if (owner is _ManagedImageLifecycleOwner &&
        identical(owner.database, this) &&
        owner.acceptingNestedOperations) {
      return owner.runNested(operation);
    }
    final previous = _managedImageLifecycleTail;
    final completed = Completer<void>();
    _managedImageLifecycleTail = completed.future;
    await previous;
    final lifecycleOwner = _ManagedImageLifecycleOwner(this);
    try {
      return await runZoned(
        operation,
        zoneValues: {_managedImageLifecycleZoneKey: lifecycleOwner},
      );
    } finally {
      await lifecycleOwner.close();
      completed.complete();
    }
  }

  // 初始化資料庫路徑、圖片資料夾與 SQLite 連線。
  Future<void> init() {
    if (_initialized) {
      return Future<void>.value();
    }
    return _initializing ??= _open().whenComplete(() {
      _initializing = null;
    });
  }

  Future<void> _open() async {
    if (_databaseFactoryOverride == null) {
      PlatformAdapter.configureSqliteFactory();
    }

    if (!_pathsInitialized) {
      baseDir =
          _baseDirOverride ??
          await PlatformAdapter.resolveAppBaseDir(appName: appName);
      imgDir = path.join(baseDir, 'images');
      dbPath = path.join(baseDir, databaseFileName);
      _pathsInitialized = true;
    }

    await Directory(imgDir).create(recursive: true);

    final options = OpenDatabaseOptions(
      version: 1,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await _createBaseTable(db);
        await _createSettingsTable(db);
        await _createWorksTables(db);
        await _createOperationalTables(db);
      },
      onOpen: (db) async {
        await _migrateActressesTable(db);
        await _createSettingsTable(db);
        await _retireStashDbSettings(db);
        await _createWorksTables(db);
        await _createOperationalTables(db);
      },
    );
    final factory = _databaseFactoryOverride;
    _database = factory == null
        ? await openDatabase(
            dbPath,
            version: options.version,
            onConfigure: options.onConfigure,
            onCreate: options.onCreate,
            onOpen: options.onOpen,
          )
        : await factory.openDatabase(dbPath, options: options);

    _initialized = true;
    final startupCleanup = await _flushPendingFileDeletions(_database!);
    _writeStructuredResult(
      'pending_file_deletions_startup_retry',
      () => {'file_cleanup': startupCleanup.toJson()},
    );
  }

  // 取得目前可用的資料庫連線，尚未初始化時會先完成初始化。
  Future<Database> get database async {
    if (!_initialized || _database == null) {
      await init();
    }

    return _database!;
  }

  Future<T> runDataTransferTransaction<T>(
    Future<T> Function(DatabaseExecutor transaction) operation,
  ) => _runTransfer(operation);

  Future<File?> resolveManagedImageForTransfer(String? imagePath) =>
      _resolveTransferImage(imagePath);

  Future<ManagedFileCleanupReport> flushDataTransferFileDeletions() =>
      _flushTransferFiles();

  // 關閉資料庫連線並重置初始化狀態。
  Future<void> close() async {
    await _initializing;
    final db = _database;

    if (db != null) {
      await db.close();
    }

    _database = null;
    _initialized = false;
  }

  // 依搜尋、分類與排序條件取得收藏列表。
  Future<List<Map<String, Object?>>> getAllActresses({
    String searchKeyword = '',
    String filterType = '全部',
    String sortBy = '新增時間 (新到舊)',
  }) => _queryActresses(
    searchKeyword: searchKeyword,
    filterType: filterType,
    sortBy: sortBy,
  );

  Future<Map<String, Object?>?> getActressById(int actressId) async {
    final db = await database;

    final rows = await db.rawQuery(
      '''
      SELECT id, name, img_path, main_type, memo, height, weight, bwh, cup,
             birth_date, rating_face, rating_chest, rating_body, rating_charm,
             tracking_enabled
      FROM actresses
      WHERE id = ?
      ''',
      [actressId],
    );

    if (rows.isEmpty) {
      return null;
    }

    final row = rows.first;
    final aliases = await getActressAliases(actressId);

    return {
      'id': row['id'],
      'name': row['name'],
      'img_path': row['img_path'],
      'main_type': row['main_type'],
      'memo': row['memo'],
      'height': row['height'],
      'weight': row['weight'],
      'bwh': row['bwh'],
      'cup': row['cup'],
      'birth_date': row['birth_date'],
      'rating_face': row['rating_face'],
      'rating_chest': row['rating_chest'],
      'rating_body': row['rating_body'],
      'rating_charm': row['rating_charm'],
      'tracking_enabled': row['tracking_enabled'],
      'aliases': aliases,
    };
  }

  /// Returns the stored aliases for an actress in deterministic NOCASE order.
  Future<List<String>> getActressAliases(int actressId) async {
    final db = await database;
    final rows = await db.query(
      'actress_aliases',
      columns: ['alias'],
      where: 'actress_id = ?',
      whereArgs: [actressId],
      orderBy: 'alias COLLATE NOCASE ASC',
    );
    return rows
        .map((row) => row['alias']?.toString())
        .whereType<String>()
        .toList(growable: false);
  }

  /// Replaces an actress's aliases after trimming, deduplicating (NOCASE), and
  /// excluding the canonical actress name.
  Future<void> replaceActressAliases({
    required int actressId,
    required Iterable<String> aliases,
  }) async {
    final db = await database;
    await db.transaction((transaction) async {
      final actressRows = await transaction.query(
        'actresses',
        columns: ['name'],
        where: 'id = ?',
        whereArgs: [actressId],
        limit: 1,
      );
      if (actressRows.isEmpty) {
        throw StateError('Actress $actressId does not exist.');
      }
      final canonical = actressRows.single['name']?.toString().trim() ?? '';
      final canonicalKey = canonical.toLowerCase();
      final normalized = <String>[];
      final seen = <String>{};
      for (final source in aliases) {
        final value = source.trim();
        if (value.isEmpty) {
          continue;
        }
        final key = value.toLowerCase();
        if (key == canonicalKey || !seen.add(key)) {
          continue;
        }
        normalized.add(value);
      }

      await transaction.delete(
        'actress_aliases',
        where: 'actress_id = ?',
        whereArgs: [actressId],
      );
      for (final alias in normalized) {
        await transaction.insert('actress_aliases', {
          'actress_id': actressId,
          'alias': alias,
        });
      }
    });
  }

  Future<bool> updateActressRatings({
    required int actressId,
    required int? face,
    required int? chest,
    required int? body,
    required int? charm,
  }) async {
    final ratings = [face, chest, body, charm];
    if (ratings.any(
      (rating) => rating != null && (rating < 1 || rating > 10),
    )) {
      return false;
    }

    try {
      final db = await database;
      final changed = await db.rawUpdate(
        '''
        UPDATE actresses
        SET rating_face = ?,
            rating_chest = ?,
            rating_body = ?,
            rating_charm = ?,
            modified_at = CURRENT_TIMESTAMP
        WHERE id = ?
        ''',
        [face, chest, body, charm, actressId],
      );
      return changed > 0;
    } on DatabaseException {
      return false;
    }
  }

  /// Sets whether the batch new-work check includes this actress.
  /// Manual single-actress scraping is unaffected.
  Future<bool> updateActressTrackingEnabled({
    required int actressId,
    required bool enabled,
  }) async {
    try {
      final db = await database;
      final changed = await db.update(
        'actresses',
        {
          'tracking_enabled': enabled ? 1 : 0,
          'modified_at': DateTime.now().toUtc().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [actressId],
      );
      return changed > 0;
    } on DatabaseException {
      return false;
    }
  }

  static const _workColumns = <String>[
    'id',
    'code',
    'title',
    'release_date',
    'duration_minutes',
    'studio',
    'publisher',
    'series',
    'card_image_path',
    'detail_image_path',
    'is_stored',
    'storage_cracked',
    'storage_original',
    'storage_subtitles',
    'storage_quality',
    'storage_frame_rate',
  ];

  Future<Map<String, Object?>?> getRandomWork({bool storedOnly = false}) =>
      _queryRandomWork(storedOnly: storedOnly);

  /// Global search across actresses (name, alias, tags) and works (code,
  /// title, series, studio, publisher, performer name).
  ///
  /// Work-code matching uses [canonicalizeWorkCode], so `abc123`,
  /// `ABC 123`, and `ABC-123` all match the same work. Results are
  /// relevance-ordered and capped at [limitPerSection] per section, while
  /// the returned counts report every match.
  Future<GlobalSearchResults> searchCollection(
    String query, {
    int limitPerSection = 50,
  }) => _searchCollection(query, limitPerSection: limitPerSection);

  Future<List<Map<String, Object?>>> getWorksForActress(int actressId) =>
      _queryWorksForActress(actressId);

  Future<List<Map<String, Object?>>> getUnidentifiedWorks() async {
    final db = await database;
    return db.rawQuery('''
      SELECT ${_workColumns.map((column) => 'w.$column').join(', ')}
      FROM works w JOIN unidentified_works u ON u.work_id = w.id
      ORDER BY w.release_date IS NULL, w.release_date DESC, w.id DESC
      ''');
  }

  Future<void> assignUnidentifiedWork(int workId, int actressId) async {
    final db = await database;
    await db.transaction((transaction) async {
      final removed = await transaction.delete(
        'unidentified_works',
        where: 'work_id = ?',
        whereArgs: [workId],
      );
      if (removed == 0) return;
      await transaction.insert('actress_works', {
        'actress_id': actressId,
        'work_id': workId,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    });
  }

  Future<List<CatalogPerformer>> getCatalogPerformers(int actressId) async {
    final db = await database;
    final rows = await db.query(
      'actress_catalog_profiles',
      where: 'actress_id = ?',
      whereArgs: [actressId],
    );
    return [
      for (final row in rows)
        if (ScrapeSourceId.fromStorage(row['source'] as String)
            case final ScrapeSourceId source)
          CatalogPerformer(
            source: source,
            id: row['external_id'] as String,
            name: row['name'] as String,
          ),
    ];
  }

  Future<List<String>> recentCatalogPerformerIds(
    ScrapeSourceId source, {
    required int limit,
  }) async {
    final db = await database;
    final rows = await db.query(
      'actress_catalog_profiles',
      columns: ['external_id'],
      where: 'source = ?',
      whereArgs: [source.storageValue],
      orderBy: 'rowid DESC',
      limit: limit,
    );
    return [for (final row in rows) row['external_id'] as String];
  }

  Future<int?> getCatalogPerformerOwner(CatalogPerformer person) async {
    final db = await database;
    final rows = await db.query(
      'actress_catalog_profiles',
      columns: ['actress_id'],
      where: 'source = ? AND external_id = ?',
      whereArgs: [person.source.storageValue, person.id],
      limit: 1,
    );
    return rows.firstOrNull?['actress_id'] as int?;
  }

  Future<Set<int>> findCatalogCardCandidates(Iterable<String> names) async {
    final keys = names
        .map((name) => name.trim().toLowerCase())
        .where((name) => name.isNotEmpty)
        .toSet();
    if (keys.isEmpty) return {};
    final db = await database;
    final result = <int>{};
    final distinct = keys.toList(growable: false);
    const batchSize = _sqliteBindBatchSize ~/ 2;
    for (var start = 0; start < distinct.length; start += batchSize) {
      final batch = distinct.sublist(
        start,
        min(start + batchSize, distinct.length),
      );
      final placeholders = List.filled(batch.length, '?').join(', ');
      final rows = await db.rawQuery(
        '''
        SELECT id FROM actresses WHERE LOWER(TRIM(name)) IN ($placeholders)
        UNION
        SELECT actress_id AS id FROM actress_aliases
        WHERE LOWER(TRIM(alias)) IN ($placeholders)
        ''',
        [...batch, ...batch],
      );
      result.addAll(rows.map((row) => row['id'] as int));
    }
    return result;
  }

  Future<int> confirmCatalogPerformers({
    int? actressId,
    required String actressName,
    required List<CatalogPerformer> performers,
  }) async {
    final name = actressName.trim();
    if (name.isEmpty ||
        performers.isEmpty ||
        performers.map((person) => person.source).toSet().length !=
            performers.length ||
        performers.any(
          (person) =>
              !CatalogPerformer.validId(person.source, person.id) ||
              person.name.trim().isEmpty,
        )) {
      throw ArgumentError('Invalid catalog performer selection.');
    }
    final db = await database;
    return db.transaction((transaction) async {
      final id =
          actressId ?? await transaction.insert('actresses', {'name': name});
      final existing = await transaction.query(
        'actresses',
        columns: ['name', 'main_type'],
        where: 'id = ?',
        whereArgs: [id],
      );
      final canonicalName = existing.single['name'] as String;
      final types = (existing.single['main_type']?.toString() ?? '')
          .split(',')
          .map((type) => type.trim())
          .where((type) => type.isNotEmpty)
          .toSet();
      for (final person in performers) {
        final source = person.source.storageValue;
        final conflicts = await transaction.query(
          'actress_catalog_profiles',
          columns: ['external_id', 'actress_id'],
          where: 'source = ? AND (external_id = ? OR actress_id = ?)',
          whereArgs: [source, person.id, id],
        );
        if (conflicts.any(
          (row) => row['actress_id'] != id || row['external_id'] != person.id,
        )) {
          throw StateError(
            'This source profile already has a different card or profile.',
          );
        }
        await transaction.insert('actress_catalog_profiles', {
          'source': source,
          'external_id': person.id,
          'actress_id': id,
          'name': person.name.trim(),
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
        if (person.name.trim().toLowerCase() !=
            canonicalName.trim().toLowerCase()) {
          await transaction.insert('actress_aliases', {
            'actress_id': id,
            'alias': person.name.trim(),
          }, conflictAlgorithm: ConflictAlgorithm.ignore);
        }
        final group = person.source.isFc2
            ? ScrapeWorksGroup.fc2
            : ScrapeWorksGroup.western;
        if (!ScrapeWorksGroup.forLabels(types.join(',')).contains(group)) {
          types.add(person.source.isFc2 ? 'FC2' : '歐美');
        }
      }
      await transaction.update(
        'actresses',
        {
          'main_type': types.join(','),
          'modified_at': DateTime.now().toUtc().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      return id;
    });
  }

  // 依作品 id 取得詳細資料。
  Future<Map<String, Object?>?> getWorkById(
    int workId, {
    int? currentActressId,
  }) async {
    final db = await database;
    final rows = await db.query(
      'works',
      columns: _workColumns,
      where: 'id = ?',
      whereArgs: [workId],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    final work = Map<String, Object?>.from(rows.first);
    final (performers, related) = await _getWorkPerformers(
      db,
      workId,
      currentActressId: currentActressId,
    );
    work['performers'] = performers;
    work['related_performers'] = related;
    final provenanceRows = await db.query(
      'work_field_provenance',
      columns: const [
        'field',
        'source',
        'source_uri',
        'observed_at',
        'updated_at',
      ],
      where: 'work_id = ?',
      whereArgs: [workId],
      orderBy: 'field ASC',
    );
    work['field_provenance'] = provenanceRows
        .map((row) {
          final item = WorkFieldProvenance.fromRow(row);
          return <String, Object?>{
            'field': item.field,
            'source': item.source,
            'source_uri': item.sourceUri?.toString(),
            'observed_at': item.observedAt?.toIso8601String(),
          };
        })
        .toList(growable: false);
    return work;
  }

  Future<void> updateWorkStorage({
    required int workId,
    required WorkStorageRecord record,
  }) async {
    if ((record.quality != null &&
            !WorkStorageRecord.qualities.contains(record.quality)) ||
        (record.frameRate != null &&
            !WorkStorageRecord.frameRates.contains(record.frameRate))) {
      throw ArgumentError('Unsupported work storage settings.');
    }
    final db = await database;
    final updated = await db.update(
      'works',
      {
        ...record.toDatabaseMap(),
        'modified_at': DateTime.now().toUtc().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [workId],
    );
    if (updated == 0) {
      throw StateError('Work $workId was not found.');
    }
  }

  Future<(List<Map<String, Object?>>, List<Map<String, Object?>>)>
  _getWorkPerformers(
    DatabaseExecutor executor,
    int workId, {
    int? currentActressId,
  }) async {
    final rows = await executor.query(
      'work_performers',
      columns: ['name', 'source', 'source_uri'],
      where: 'work_id = ?',
      whereArgs: [workId],
      orderBy: 'name COLLATE NOCASE ASC',
    );
    final currentActressNames = <String>{};
    if (currentActressId != null) {
      final currentRows = await executor.query(
        'actresses',
        columns: ['name'],
        where: 'id = ?',
        whereArgs: [currentActressId],
        limit: 1,
      );
      final currentName = currentRows.firstOrNull?['name']?.toString().trim();
      if (currentName != null && currentName.isNotEmpty) {
        currentActressNames.add(currentName.toLowerCase());
      }
      final aliasRows = await executor.query(
        'actress_aliases',
        columns: ['alias'],
        where: 'actress_id = ?',
        whereArgs: [currentActressId],
      );
      for (final aliasRow in aliasRows) {
        final alias = aliasRow['alias']?.toString().trim();
        if (alias != null && alias.isNotEmpty) {
          currentActressNames.add(alias.toLowerCase());
        }
      }
    }
    final performerNames = rows
        .map((row) => row['name']?.toString().trim() ?? '')
        .where((name) => name.isNotEmpty)
        .map((name) => name.toLowerCase())
        .toSet();
    final canonicalIds = <String, Set<int>>{};
    final aliasIds = <String, Set<int>>{};
    if (performerNames.isNotEmpty) {
      final placeholders = List.filled(performerNames.length, '?').join(', ');
      final arguments = performerNames.toList(growable: false);
      final canonicalRows = await executor.rawQuery(
        'SELECT id, name FROM actresses '
        'WHERE lower(name) IN ($placeholders)',
        arguments,
      );
      for (final row in canonicalRows) {
        final key = row['name']!.toString().trim().toLowerCase();
        canonicalIds.putIfAbsent(key, () => <int>{}).add(row['id'] as int);
      }
      final aliasRows = await executor.rawQuery(
        'SELECT DISTINCT aa.alias, a.id FROM actress_aliases aa '
        'INNER JOIN actresses a ON a.id = aa.actress_id '
        'WHERE lower(aa.alias) IN ($placeholders)',
        arguments,
      );
      for (final row in aliasRows) {
        final key = row['alias']!.toString().trim().toLowerCase();
        aliasIds.putIfAbsent(key, () => <int>{}).add(row['id'] as int);
      }
    }

    final creditsByName = <String, List<Map<String, Object?>>>{};
    for (final row in rows) {
      final name = row['name']?.toString().trim() ?? '';
      if (name.isEmpty) continue;
      creditsByName.putIfAbsent(name.toLowerCase(), () => []).add(row);
    }

    final result = <Map<String, Object?>>[];
    for (final entry in creditsByName.entries) {
      final key = entry.key;
      var credit = entry.value.first;
      final confirmedIds = <int>{};
      for (final row in entry.value) {
        final profile = readFc2PerformerProfileUrl(
          row['source_uri']?.toString() ?? '',
        );
        if (profile == null) continue;
        // Older merged FC2 credits may carry the other site's source label.
        final (source, id) = profile;
        final owners = await executor.query(
          'actress_catalog_profiles',
          columns: ['actress_id'],
          where: 'source = ? AND external_id = ?',
          whereArgs: [source.storageValue, id],
        );
        if (owners.firstOrNull?['actress_id'] case final int owner) {
          confirmedIds.add(owner);
          credit = row;
        }
      }
      final canonical = canonicalIds[key] ?? const <int>{};
      final aliases = aliasIds[key] ?? const <int>{};
      final matches = confirmedIds.isNotEmpty
          ? confirmedIds
          : canonical.isNotEmpty
          ? canonical
          : aliases;
      final actressId = matches.length == 1 ? matches.single : null;
      result.add({
        'name': credit['name']?.toString().trim(),
        'source': credit['source'],
        'source_uri': credit['source_uri'],
        'actress_id': actressId,
      });
    }
    final performers = List<Map<String, Object?>>.unmodifiable(result);
    final related = currentActressId == null
        ? performers
        : List<Map<String, Object?>>.unmodifiable(
            performers.where(
              (item) =>
                  item['actress_id'] != currentActressId &&
                  !currentActressNames.contains(
                    item['name']?.toString().toLowerCase(),
                  ),
            ),
          );
    return (performers, related);
  }

  // 計算指定女優目前在本機建立關聯的作品數。
  Future<int> getWorkCountForActress(int actressId) async {
    final db = await database;
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS count FROM actress_works WHERE actress_id = ?',
      [actressId],
    );
    return (rows.single['count'] as num?)?.toInt() ?? 0;
  }

  // 新增或更新作品；missingOnly 模式僅補齊尚未儲存的欄位。
  Future<int> upsertWork(Work work, {bool missingOnly = false}) async {
    return runManagedImageLifecycle(() async {
      final db = await database;
      return db.transaction(
        (transaction) =>
            _upsertWork(transaction, work, missingOnly: missingOnly),
      );
    });
  }

  // 寫入作品並以不可重複的關聯連結至女優。
  Future<int> upsertActressWork({
    required int actressId,
    required Work work,
    bool missingOnly = false,
    String? performerSource,
    Iterable<WorkPerformer>? performers,
    Iterable<WorkFieldProvenance>? provenance,
  }) async => (await _upsertCollectedWork(
    actressId: actressId,
    work: work,
    missingOnly: missingOnly,
    performerSource: performerSource,
    performers: performers,
    provenance: provenance,
  )).workId;

  Future<int> upsertUnidentifiedFc2Work({
    required Work work,
    String? performerSource,
    Iterable<WorkPerformer>? performers,
    Iterable<WorkFieldProvenance>? provenance,
  }) async {
    if (fc2ProductId(work.code) == null) {
      throw ArgumentError('An FC2 product number is required.');
    }
    return (await _upsertCollectedWork(
      work: work,
      missingOnly: true,
      performerSource: performerSource,
      performers: performers,
      provenance: provenance,
    )).workId;
  }

  Future<({int actressId, int workId})> createFc2CardWithWork({
    required String name,
    required Work work,
    String? alias,
    String? performerSource,
    Iterable<WorkPerformer>? performers,
    Iterable<WorkFieldProvenance>? provenance,
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty || fc2ProductId(work.code) == null) {
      throw ArgumentError(
        'A card name and an FC2 product number are required.',
      );
    }
    final result = await _upsertCollectedWork(
      newFc2Card: (name: cleanName, alias: alias?.trim()),
      work: work,
      missingOnly: true,
      performerSource: performerSource,
      performers: performers,
      provenance: provenance,
    );
    return (actressId: result.actressId!, workId: result.workId);
  }

  Future<Map<String, Object?>?> getCollectedWork(String code) async =>
      _findCollectedWork(await database, code);

  Future<Set<String>> fillMissingWorkImages({
    required int actressId,
    required int workId,
    String? cardImagePath,
    String? detailImagePath,
  }) => runManagedImageLifecycle(() async {
    final db = await database;
    return db.transaction((txn) async {
      final link = await txn.query(
        'actress_works',
        columns: ['work_id'],
        where: 'actress_id = ? AND work_id = ?',
        whereArgs: [actressId, workId],
      );
      if (link.isEmpty) return <String>{};
      final work = (await txn.query(
        'works',
        columns: ['card_image_path', 'detail_image_path'],
        where: 'id = ?',
        whereArgs: [workId],
      )).firstOrNull;
      if (work == null) return <String>{};
      final changes = <String, String>{};
      for (final entry in {
        'card_image_path': cardImagePath,
        'detail_image_path': detailImagePath,
      }.entries) {
        final incoming = entry.value;
        if (incoming == null || !await File(incoming).exists()) continue;
        final current = work[entry.key]?.toString() ?? '';
        if (current.isEmpty || !await File(current).exists()) {
          changes[entry.key] = incoming;
        }
      }
      if (changes.isNotEmpty) {
        await txn.update(
          'works',
          changes,
          where: 'id = ?',
          whereArgs: [workId],
        );
      }
      return changes.values.toSet();
    });
  });

  Future<({Set<String> savedImages, Set<String> retiredImages})>
  upsertScrapedActressWork({
    required int actressId,
    required Work work,
    required bool missingOnly,
    required Iterable<WorkFieldProvenance> provenance,
    required List<WorkPerformer>? performers,
    required String? performerSource,
  }) async {
    final result = await _upsertCollectedWork(
      actressId: actressId,
      work: work,
      missingOnly: missingOnly,
      provenance: provenance,
      performers: performers,
      performerSource: performerSource,
      reconcileImages: true,
    );
    return (
      savedImages: result.savedImages,
      retiredImages: result.retiredImages,
    );
  }

  Future<
    ({
      int? actressId,
      int workId,
      Set<String> savedImages,
      Set<String> retiredImages,
    })
  >
  _upsertCollectedWork({
    ({String name, String? alias})? newFc2Card,
    int? actressId,
    required Work work,
    required bool missingOnly,
    bool reconcileImages = false,
    String? performerSource,
    Iterable<WorkPerformer>? performers,
    Iterable<WorkFieldProvenance>? provenance,
  }) async {
    return runManagedImageLifecycle(() async {
      final db = await database;
      return db.transaction((transaction) async {
        var targetActressId = actressId;
        if (newFc2Card != null) {
          final duplicate = await transaction.query(
            'actresses',
            columns: ['id'],
            where: 'name = ? COLLATE NOCASE',
            whereArgs: [newFc2Card.name],
            limit: 1,
          );
          if (duplicate.isNotEmpty) throw const DuplicateActressNameException();
          targetActressId = await transaction.insert('actresses', {
            'name': newFc2Card.name,
            'main_type': 'FC2',
            'modified_at': DateTime.now().toUtc().toIso8601String(),
          });
          final alias = newFc2Card.alias;
          if (alias != null &&
              alias.isNotEmpty &&
              alias.toLowerCase() != newFc2Card.name.toLowerCase()) {
            await transaction.insert('actress_aliases', {
              'actress_id': targetActressId,
              'alias': alias,
            });
          }
        }
        final existing = await _findCollectedWork(transaction, work.code);
        final repairColumns = <String>{};
        final savedImages = <String>{};
        final retiredImages = <String>{};
        if (reconcileImages) {
          final incoming = work.toDatabaseMap();
          for (final column in ['card_image_path', 'detail_image_path']) {
            final oldPath = existing?[column]?.toString() ?? '';
            final newPath = incoming[column]?.toString() ?? '';
            if (newPath.isEmpty || newPath == oldPath) continue;
            if (missingOnly &&
                oldPath.isNotEmpty &&
                await File(oldPath).exists()) {
              continue;
            }
            repairColumns.add(column);
            savedImages.add(newPath);
            if (oldPath.isNotEmpty) retiredImages.add(oldPath);
          }
        }
        final workId = await _upsertWork(
          transaction,
          work,
          missingOnly: missingOnly,
          existingId: existing?['id'] as int?,
          repairColumns: repairColumns,
        );
        if (provenance != null) {
          await _upsertWorkProvenance(
            transaction,
            workId: workId,
            work: work,
            missingOnly: missingOnly,
            provenance: provenance,
            existing: existing,
          );
        }
        if (targetActressId == null) {
          await transaction.rawInsert(
            '''
            INSERT OR IGNORE INTO unidentified_works (work_id)
            SELECT ? WHERE NOT EXISTS (
              SELECT 1 FROM actress_works WHERE work_id = ?
            )
            ''',
            [workId, workId],
          );
        } else {
          await transaction.insert('actress_works', {
            'actress_id': targetActressId,
            'work_id': workId,
          }, conflictAlgorithm: ConflictAlgorithm.ignore);
          await transaction.delete(
            'unidentified_works',
            where: 'work_id = ?',
            whereArgs: [workId],
          );
        }
        if (performerSource != null && performers != null) {
          final bySource = <String, List<WorkPerformer>>{};
          for (final performer in performers) {
            final source = performer.source?.storageValue ?? performerSource;
            bySource.putIfAbsent(source, () => []).add(performer);
          }
          if (bySource.isEmpty) bySource[performerSource] = [];
          for (final entry in bySource.entries) {
            await _replaceWorkPerformers(
              transaction,
              workId: workId,
              source: entry.key,
              performers: entry.value,
            );
          }
        }
        for (final retiredPath in retiredImages) {
          await transaction.insert('pending_file_deletions', {
            'path': retiredPath,
          }, conflictAlgorithm: ConflictAlgorithm.ignore);
        }
        return (
          actressId: targetActressId,
          workId: workId,
          savedImages: savedImages,
          retiredImages: retiredImages,
        );
      });
    });
  }

  Future<Map<String, Object?>?> _findCollectedWork(
    DatabaseExecutor executor,
    String code,
  ) async {
    final requestedCode = code.trim().toUpperCase();
    final existingRows = await executor.query(
      'works',
      columns: _workColumns,
      where: 'code = ? COLLATE NOCASE',
      whereArgs: [requestedCode],
      limit: 1,
    );
    var existing = existingRows.firstOrNull;
    final productId = fc2ProductId(requestedCode);
    if (existing == null && productId != null) {
      final candidates = await executor.rawQuery(
        '''
        WITH fc2 AS (
          SELECT ${_workColumns.join(', ')},
            REPLACE(REPLACE(REPLACE(UPPER(code), '-', ''), '_', ''), ' ', '')
            AS compact_code
          FROM works WHERE code LIKE 'FC2%'
        )
        SELECT ${_workColumns.join(', ')} FROM fc2
        WHERE LTRIM(SUBSTR(compact_code, 4), '0') = ?
          OR (compact_code LIKE 'FC2PPV%' AND LTRIM(SUBSTR(compact_code, 7), '0') = ?)
        ORDER BY id
        ''',
        [productId, productId],
      );
      existing = candidates
          .where((row) => fc2ProductId(row['code'] as String) == productId)
          .firstOrNull;
    }
    return existing;
  }

  Future<void> _upsertWorkProvenance(
    DatabaseExecutor executor, {
    required int workId,
    required Work work,
    required bool missingOnly,
    required Iterable<WorkFieldProvenance> provenance,
    required Map<String, Object?>? existing,
  }) async {
    final values = work.toDatabaseMap();
    const fields = <String>{
      'title',
      'release_date',
      'duration_minutes',
      'studio',
      'publisher',
      'series',
    };
    for (final entry in provenance) {
      if (!fields.contains(entry.field)) continue;
      final incoming = values[entry.field];
      if (incoming == null || incoming.toString().trim().isEmpty) continue;
      final previous = existing?[entry.field];
      final previousIsPresent =
          previous != null && previous.toString().trim().isNotEmpty;
      if (missingOnly && previousIsPresent) continue;
      await executor.insert(
        'work_field_provenance',
        entry.copyWith(workId: workId).toRow(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }

  Future<void> _replaceWorkPerformers(
    DatabaseExecutor executor, {
    required int workId,
    required String source,
    required Iterable<WorkPerformer> performers,
  }) async {
    await executor.delete(
      'work_performers',
      where: 'work_id = ? AND source = ?',
      whereArgs: [workId, source],
    );
    final seen = <String>{};
    for (final performer in performers) {
      final name = performer.name.trim();
      if (name.isEmpty || !seen.add(name.toLowerCase())) {
        continue;
      }
      await executor.insert('work_performers', {
        'work_id': workId,
        'source': source,
        'name': name,
        'source_uri': performer.sourceUri?.toString(),
      });
    }
  }

  /// Merge legacy work rows that are known aliases of [canonicalCode].
  ///
  /// The canonical row is retained (or the first alias is renamed when it is
  /// the only available row).  All actress relations are moved to that row;
  /// legacy image paths are queued for managed cleanup instead of being
  /// copied into the canonical work.
  Future<int> mergeWorkCodeAliases({
    required String canonicalCode,
    required Iterable<String> aliasCodes,
  }) async {
    final canonical = canonicalCode.trim().toUpperCase();
    if (canonical.isEmpty) {
      throw ArgumentError('Canonical work code must not be empty.');
    }
    final aliases = <String>{};
    for (final alias in aliasCodes) {
      final value = alias.trim();
      if (value.isEmpty || value.toUpperCase() == canonical) {
        continue;
      }
      aliases.add(value.toUpperCase());
    }
    if (aliases.isEmpty) {
      return 0;
    }

    return runManagedImageLifecycle(() async {
      final db = await database;
      final merged = await db.transaction<int>((transaction) async {
        final canonicalRows = await transaction.query(
          'works',
          columns: ['id'],
          where: 'code = ? COLLATE NOCASE',
          whereArgs: [canonical],
          limit: 1,
        );
        var canonicalId = canonicalRows.isEmpty
            ? null
            : canonicalRows.single['id'] as int;
        var count = 0;

        for (final alias in aliases) {
          final aliasRows = await transaction.query(
            'works',
            columns: ['id', 'card_image_path', 'detail_image_path'],
            where: 'code = ? COLLATE NOCASE',
            whereArgs: [alias],
            limit: 1,
          );
          if (aliasRows.isEmpty) {
            continue;
          }
          final aliasRow = aliasRows.single;
          final aliasId = aliasRow['id'] as int;
          if (canonicalId == aliasId) {
            continue;
          }

          final oldImagePaths = [
            aliasRow['card_image_path']?.toString(),
            aliasRow['detail_image_path']?.toString(),
          ].where((value) => value != null && value.trim().isNotEmpty);
          for (final oldImagePath in oldImagePaths) {
            await transaction.insert(
              'pending_file_deletions',
              {'path': oldImagePath},
              conflictAlgorithm: ConflictAlgorithm.ignore,
            );
          }

          if (canonicalId == null) {
            await transaction.rawUpdate(
              '''
              UPDATE works
              SET code = ?, card_image_path = NULL, detail_image_path = NULL,
                  modified_at = CURRENT_TIMESTAMP
              WHERE id = ?
              ''',
              [canonical, aliasId],
            );
            canonicalId = aliasId;
            count++;
            continue;
          }

          await transaction.rawInsert(
            '''
            INSERT OR IGNORE INTO actress_works (actress_id, work_id)
            SELECT actress_id, ? FROM actress_works WHERE work_id = ?
            ''',
            [canonicalId, aliasId],
          );
          await transaction.rawInsert(
            '''
            INSERT OR IGNORE INTO work_performers
              (work_id, source, name, source_uri)
            SELECT ?, source, name, source_uri
            FROM work_performers
            WHERE work_id = ?
            ''',
            [canonicalId, aliasId],
          );
          await transaction.delete(
            'actress_works',
            where: 'work_id = ?',
            whereArgs: [aliasId],
          );
          await transaction.delete(
            'works',
            where: 'id = ?',
            whereArgs: [aliasId],
          );
          count++;
        }
        return count;
      });
      if (merged > 0) {
        await _flushPendingFileDeletions(db);
      }
      return merged;
    });
  }

  Future<int> _upsertWork(
    DatabaseExecutor executor,
    Work work, {
    required bool missingOnly,
    int? existingId,
    Set<String> repairColumns = const {},
  }) async {
    final values = work.toDatabaseMap();
    final code = values['code'] as String;
    final title = values['title'] as String;
    if (code.isEmpty || title.isEmpty) {
      throw ArgumentError('Work code and title must not be empty.');
    }

    final workId =
        existingId ??
        (await executor.query(
              'works',
              columns: ['id'],
              where: 'code = ? COLLATE NOCASE',
              whereArgs: [code],
              limit: 1,
            )).firstOrNull?['id']
            as int?;
    if (workId == null) {
      return executor.insert('works', values);
    }
    const updatable = <String>[
      'title',
      'release_date',
      'duration_minutes',
      'studio',
      'publisher',
      'series',
      'card_image_path',
      'detail_image_path',
    ];
    final assignments = updatable
        .map((column) {
          if (missingOnly && !repairColumns.contains(column)) {
            return '$column = CASE '
                "WHEN $column IS NULL OR TRIM(CAST($column AS TEXT)) = '' "
                'THEN COALESCE(?, $column) ELSE $column END';
          }
          return '$column = COALESCE(?, $column)';
        })
        .join(', ');
    await executor.rawUpdate(
      '''
      UPDATE works
      SET $assignments, modified_at = CURRENT_TIMESTAMP
      WHERE id = ?
      ''',
      [...updatable.map((column) => values[column]), workId],
    );
    return workId;
  }

  // 合併刮削到的女優詳細資料，體重永遠不由刮削流程修改。
  Future<bool> syncActressDetails({
    required int actressId,
    required ScrapedActressDetails details,
    bool missingOnly = false,
    bool replaceImage = false,
  }) {
    return runManagedImageLifecycle(
      () => _syncActressDetails(
        actressId: actressId,
        details: details,
        missingOnly: missingOnly,
        replaceImage: replaceImage,
      ),
    );
  }

  Future<bool> _syncActressDetails({
    required int actressId,
    required ScrapedActressDetails details,
    required bool missingOnly,
    required bool replaceImage,
  }) async {
    final normalizedBirthDate = _normalizeBirthDate(details.birthDate);
    final db = await database;
    final rows = await db.query(
      'actresses',
      columns: ['name', 'img_path', 'height', 'bwh', 'cup', 'birth_date'],
      where: 'id = ?',
      whereArgs: [actressId],
      limit: 1,
    );
    if (rows.isEmpty) {
      return false;
    }
    final current = rows.single;

    Object? merged(String column, String? incoming) {
      final value = incoming?.trim();
      if (value == null || value.isEmpty) {
        return current[column];
      }
      if (!missingOnly) {
        return value;
      }
      final existing = current[column]?.toString().trim() ?? '';
      return existing.isEmpty ? value : current[column];
    }

    final imageValue = details.imagePath?.trim();
    final mergedName = merged('name', details.name);
    try {
      await db.transaction((transaction) async {
        await transaction.update(
          'actresses',
          {
            'name': mergedName,
            'img_path':
                replaceImage && imageValue != null && imageValue.isNotEmpty
                ? imageValue
                : current['img_path'],
            'height': merged('height', details.height),
            'bwh': merged('bwh', details.bwh),
            'cup': merged('cup', details.cup),
            'birth_date': merged(
              'birth_date',
              normalizedBirthDate.valid ? normalizedBirthDate.value : null,
            ),
            'modified_at': DateTime.now().toIso8601String(),
          },
          where: 'id = ?',
          whereArgs: [actressId],
        );
        final canonical = mergedName?.toString().trim() ?? '';
        if (canonical.isNotEmpty) {
          await transaction.delete(
            'actress_aliases',
            where: 'actress_id = ? AND alias = ? COLLATE NOCASE',
            whereArgs: [actressId, canonical],
          );
        }
      });
      return true;
    } on DatabaseException {
      return false;
    }
  }

  // 新增一筆收藏資料，若資料庫拒絕寫入則回傳失敗。
  Future<bool> addActress({
    required String name,
    String? imgPath,
    String mainType = '',
    String tags = '',
    String memo = '',
    String? birthDate,
  }) async {
    final normalizedBirthDate = _normalizeBirthDate(birthDate);
    if (!normalizedBirthDate.valid) {
      return false;
    }

    return runManagedImageLifecycle(
      () => _addActress(
        name: name,
        imgPath: imgPath,
        mainType: mainType,
        tags: tags,
        memo: memo,
        birthDate: normalizedBirthDate.value,
      ),
    );
  }

  Future<bool> _addActress({
    required String name,
    required String? imgPath,
    required String mainType,
    required String tags,
    required String memo,
    required String? birthDate,
  }) async {
    try {
      final db = await database;

      await db.rawInsert(
        '''
        INSERT INTO actresses (
          name, img_path, main_type, tags, memo, birth_date, modified_at
        )
        VALUES (?, ?, ?, ?, ?, ?, CURRENT_TIMESTAMP)
        ''',
        [name, imgPath, mainType, tags, memo, birthDate],
      );

      return true;
    } on DatabaseException {
      return false;
    }
  }

  // 更新指定收藏資料，並同步刷新修改時間。
  Future<bool> updateActress({
    required int actressId,
    required String name,
    String imgPath = '',
    String mainType = '',
    String memo = '',
    String height = '',
    String weight = '',
    String bwh = '',
    String cup = '',
    String? birthDate,
  }) {
    return runManagedImageLifecycle(
      () => _updateActress(
        actressId: actressId,
        name: name,
        imgPath: imgPath,
        mainType: mainType,
        memo: memo,
        height: height,
        weight: weight,
        bwh: bwh,
        cup: cup,
        birthDate: birthDate,
      ),
    );
  }

  Future<bool> _updateActress({
    required int actressId,
    required String name,
    required String imgPath,
    required String mainType,
    required String memo,
    required String height,
    required String weight,
    required String bwh,
    required String cup,
    required String? birthDate,
  }) async {
    final normalizedBirthDate = _normalizeBirthDate(birthDate);
    if (!normalizedBirthDate.valid) {
      return false;
    }

    try {
      final db = await database;

      await db.transaction((transaction) async {
        await transaction.rawUpdate(
          '''
          UPDATE actresses
          SET name = ?,
              img_path = ?,
              main_type = ?,
              memo = ?,
              height = ?,
              weight = ?,
              bwh = ?,
              cup = ?,
              birth_date = ?,
              modified_at = CURRENT_TIMESTAMP
          WHERE id = ?
          ''',
          [
            name,
            imgPath,
            mainType,
            memo,
            height,
            weight,
            bwh,
            cup,
            normalizedBirthDate.value,
            actressId,
          ],
        );
        await transaction.delete(
          'actress_aliases',
          where: 'actress_id = ? AND alias = ? COLLATE NOCASE',
          whereArgs: [actressId, name.trim()],
        );
      });

      return true;
    } on DatabaseException {
      return false;
    }
  }

  ({bool valid, String? value}) _normalizeBirthDate(String? birthDate) {
    final value = birthDate?.trim();
    if (value == null || value.isEmpty) {
      return (valid: true, value: null);
    }

    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
      return (valid: false, value: null);
    }

    final parsed = DateTime.tryParse(value);
    if (parsed == null ||
        parsed.year < 1900 ||
        _formatIsoDate(parsed) != value) {
      return (valid: false, value: null);
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final date = DateTime(parsed.year, parsed.month, parsed.day);
    if (date.isAfter(today)) {
      return (valid: false, value: null);
    }

    return (valid: true, value: value);
  }

  String _formatIsoDate(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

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

  // 僅清理由應用程式圖片目錄管理、且已不再被資料庫引用的檔案。
  Future<void> setSetting(String key, String value) async {
    final db = await database;

    await db.insert('settings', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // 讀取指定設定值，不存在時回傳 null。
  Future<String?> getSetting(String key) async {
    final db = await database;

    final result = await db.query(
      'settings',
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );

    if (result.isEmpty) {
      return null;
    }

    return result.first['value'] as String?;
  }

  // 移除指定設定值。
  Future<void> removeSetting(String key) async {
    final db = await database;

    await db.delete('settings', where: 'key = ?', whereArgs: [key]);
  }
}
