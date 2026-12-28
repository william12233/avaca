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
part 'database/actress_queries.dart';
part 'database/deletion_queries.dart';
part 'database/models.dart';
part 'database/work_queries.dart';
part 'database/collection_queries.dart';
part 'database/managed_images.dart';
part 'database/migrations.dart';
part 'database/schema.dart';

part 'database/transfers.dart';

typedef ManagedFileDelete = Future<void> Function(File file);
typedef DeleteTransactionCommittedCallback = Future<void> Function();
typedef ManagedImageCanonicalPathResolver = String Function(String path);

const int _sqliteBindBatchSize = 500;

const _workColumns = <String>[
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

class AppDatabase
    with
        _ActressQueries,
        _CollectionQueries,
        _DeletionQueries,
        _ManagedImages,
        _WorkQueries {
  AppDatabase()
    : _baseDirOverride = null,
      _databaseFactoryOverride = null,
      _deleteFileOverride = null,
      _afterDeleteTransactionCommitted = null,
      _managedImageCanonicalPathResolver = null,
      _migrationHookForTesting = null;

  AppDatabase.forTesting({
    required String baseDir,
    required DatabaseFactory databaseFactory,
    ManagedFileDelete? deleteFile,
    DeleteTransactionCommittedCallback? afterDeleteTransactionCommitted,
    ManagedImageCanonicalPathResolver? managedImageCanonicalPathResolver,
    Future<void> Function(int from, int to)? migrationHookForTesting,
  }) : _baseDirOverride = baseDir,
       _databaseFactoryOverride = databaseFactory,
       _deleteFileOverride = deleteFile,
       _afterDeleteTransactionCommitted = afterDeleteTransactionCommitted,
       _managedImageCanonicalPathResolver = managedImageCanonicalPathResolver,
       _migrationHookForTesting = migrationHookForTesting;

  static const String appName = 'AVACA';
  static const String databaseFileName = 'avaca.db';

  /// Current schema version, stored in SQLite's `user_version`.
  static const int schemaVersion = 2;

  /// Pre-migration snapshots kept beside the database.
  static const int snapshotKeepCount = 3;
  static const String snapshotDirName = 'db_snapshots';

  @override
  late final String baseDir;
  @override
  late final String imgDir;
  late final String dbPath;

  final String? _baseDirOverride;
  final DatabaseFactory? _databaseFactoryOverride;
  @override
  final ManagedFileDelete? _deleteFileOverride;
  @override
  final DeleteTransactionCommittedCallback? _afterDeleteTransactionCommitted;
  @override
  final ManagedImageCanonicalPathResolver? _managedImageCanonicalPathResolver;
  Database? _database;
  final Future<void> Function(int from, int to)? _migrationHookForTesting;
  int? _openedSchemaVersion;
  DateTime? _lastSnapshotAt;
  String? _migrationError;
  bool _initialized = false;
  bool _pathsInitialized = false;
  Future<void>? _initializing;
  Future<void> _managedImageLifecycleTail = Future.value();
  static final Object _managedImageLifecycleZoneKey = Object();

  /// Schema version of the currently open database, if opened.
  int? get openedSchemaVersion => _openedSchemaVersion;

  /// Plain description of the last failed migration that was rolled
  /// back to its snapshot, if any this session.
  String? get migrationError => _migrationError;

  /// When the newest pre-migration snapshot was taken, if any exists.
  Future<DateTime?> latestSnapshotAt() async {
    if (_lastSnapshotAt != null) return _lastSnapshotAt;
    if (!_pathsInitialized) return null;
    final files = await _snapshotFiles();
    if (files.isEmpty) return null;
    return (await files.first.stat()).modified;
  }

  // 讓圖片檔寫入與資料庫參照成為一個不可交錯的生命週期。
  @override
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

    // Peek at the existing file before opening it for real: an open
    // may apply schema ensures, so a pending migration must snapshot
    // first. Fresh installs and up-to-date databases never snapshot.
    var existingVersion = 0;
    var hasTables = false;
    final dbFile = File(dbPath);
    if (await dbFile.exists() && await dbFile.length() > 0) {
      final peek = await _peekDatabaseFile();
      existingVersion = peek.version;
      hasTables = peek.hasTables;
    }
    final freshInstall = !hasTables;
    final migrationPending = !freshInstall && existingVersion < schemaVersion;
    File? snapshot;
    if (migrationPending) {
      snapshot = await _createSnapshot(existingVersion, schemaVersion);
    }

    Future<Database> openWith({required bool suppressEnsures}) {
      final options = OpenDatabaseOptions(
        // Open at the file's own version (fresh installs start at the
        // target); migration steps run explicitly below so a failure
        // can restore the snapshot instead of leaving a half-upgraded
        // database. A newer-than-target database (app downgrade) is
        // opened as-is; the schema only grows additively.
        version: freshInstall
            ? schemaVersion
            : existingVersion < 1
            ? 1
            : existingVersion,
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
          if (suppressEnsures) return;
          await _migrateActressesTable(db);
          await _createSettingsTable(db);
          await _retireStashDbSettings(db);
          await _createWorksTables(db);
          await _createOperationalTables(db);
        },
      );
      final factory = _databaseFactoryOverride;
      return factory == null
          ? openDatabase(
              dbPath,
              version: options.version,
              onConfigure: options.onConfigure,
              onCreate: options.onCreate,
              onOpen: options.onOpen,
            )
          : factory.openDatabase(dbPath, options: options);
    }

    try {
      _database = await openWith(suppressEnsures: false);
      if (migrationPending) {
        await _runMigrationSteps(_database!, existingVersion, schemaVersion);
        await _pruneSnapshots();
        try {
          await _database!.delete(
            'settings',
            where: 'key = ?',
            whereArgs: ['db_migration_last_error'],
          );
        } catch (_) {
          // Clearing the old failure note is best-effort.
        }
      }
    } catch (error) {
      if (snapshot == null) rethrow;
      // Migration failed: restore the verified snapshot and reopen at
      // the old version with ensures suppressed, so the app keeps
      // running on the old schema. The next launch snapshots and
      // retries the migration.
      try {
        await _database?.close();
      } catch (_) {}
      _database = null;
      await _restoreSnapshot(snapshot);
      _migrationError = error.toString();
      _database = await openWith(suppressEnsures: true);
      try {
        await _database!.insert('settings', {
          'key': 'db_migration_last_error',
          'value': '${DateTime.now().toUtc().toIso8601String()} $error',
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      } catch (_) {
        // The settings table may not exist on a very old schema; the
        // in-memory error and the snapshot still record the failure.
      }
    }

    final versionRows = await _database!.rawQuery('PRAGMA user_version');
    _openedSchemaVersion =
        (versionRows.first.values.first as num?)?.toInt() ?? 0;
    _initialized = true;
    final startupCleanup = await _flushPendingFileDeletions(_database!);
    _writeStructuredResult(
      'pending_file_deletions_startup_retry',
      () => {'file_cleanup': startupCleanup.toJson()},
    );
  }

  // 取得目前可用的資料庫連線，尚未初始化時會先完成初始化。
  @override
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
