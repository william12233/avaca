part of '../database.dart';

/// Versioned schema migrations with a pre-migration snapshot.
///
/// The schema version lives in SQLite's `user_version` pragma. Before
/// opening a database whose version is below [AppDatabase.schemaVersion]
/// (an open may apply the idempotent schema ensures), a consistent
/// snapshot is written with `VACUUM INTO` to `db_snapshots/` beside
/// the database and verified with `integrity_check`. If migration
/// then fails, the snapshot is restored over the database and the app
/// reopens at the old version with schema ensures suppressed, so it
/// keeps running on the old schema instead of crash-looping; the next
/// launch snapshots and retries the migration. The failure is kept in
/// [AppDatabase.migrationError] and persisted in settings when
/// possible. Only the newest [AppDatabase.snapshotKeepCount]
/// snapshots are retained. No snapshot is taken when no migration is
/// pending, so ordinary launches never copy the database.
extension _DatabaseMigrations on AppDatabase {
  Directory get _snapshotDir =>
      Directory(path.join(baseDir, AppDatabase.snapshotDirName));

  /// Ordered migration steps. Each step upgrades exactly one version;
  /// adding a schema change means bumping the target version and
  /// appending a step here.
  List<({int from, int to, Future<void> Function(Database db) apply})>
  get _migrationSteps => [
    (
      from: 1,
      to: 2,
      // Baseline: the additive ensures that used to run unversioned on
      // every open become the explicit v1 -> v2 step. They stay
      // idempotent, so databases that already received them under
      // version 1 pass through unchanged.
      apply: (db) async {
        await _migrateActressesTable(db);
        await _createSettingsTable(db);
        await _retireStashDbSettings(db);
        await _createWorksTables(db);
        await _createOperationalTables(db);
      },
    ),
  ];

  Future<void> _runMigrationSteps(Database db, int from, int to) async {
    var current = from < 1 ? 1 : from;
    while (current < to) {
      final step = _migrationSteps
          .where((step) => step.from == current)
          .firstOrNull;
      if (step == null) {
        throw StateError(
          'No database migration step from version $current to ${current + 1}.',
        );
      }
      await _migrationHookForTesting?.call(step.from, step.to);
      await step.apply(db);
      current = step.to;
    }
    await db.execute('PRAGMA user_version = $to');
  }

  /// Reads `user_version` and whether any table exists, without
  /// modifying the file.
  Future<({int version, bool hasTables})> _peekDatabaseFile() async {
    final db = await _openRaw(readOnly: true);
    try {
      final versionRows = await db.rawQuery('PRAGMA user_version');
      final version = (versionRows.first.values.first as num?)?.toInt() ?? 0;
      final tables = await db.rawQuery(
        "SELECT COUNT(*) AS c FROM sqlite_master WHERE type = 'table'",
      );
      final tableCount = (tables.first['c'] as num?)?.toInt() ?? 0;
      return (version: version, hasTables: tableCount > 0);
    } finally {
      await db.close();
    }
  }

  Future<Database> _openRaw({bool readOnly = false}) {
    final factory = _databaseFactoryOverride;
    if (factory == null) {
      return openDatabase(dbPath, readOnly: readOnly);
    }
    return factory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(readOnly: readOnly),
    );
  }

  /// Writes and verifies a snapshot of the current database file.
  /// Throws before anything is modified if the snapshot cannot be
  /// verified, so a migration never runs unprotected.
  Future<File> _createSnapshot(int from, int to) async {
    await _snapshotDir.create(recursive: true);
    final now = DateTime.now();
    String stamp(DateTime t) =>
        '${t.year.toString().padLeft(4, '0')}'
        '${t.month.toString().padLeft(2, '0')}'
        '${t.day.toString().padLeft(2, '0')}-'
        '${t.hour.toString().padLeft(2, '0')}'
        '${t.minute.toString().padLeft(2, '0')}'
        '${t.second.toString().padLeft(2, '0')}'
        '-${t.millisecond.toString().padLeft(3, '0')}';
    final snapshot = File(
      path.join(_snapshotDir.path, 'avaca-v$from-to-v$to-${stamp(now)}.db'),
    );
    if (await snapshot.exists()) await snapshot.delete();
    final db = await _openRaw(readOnly: true);
    try {
      await db.execute('VACUUM INTO ?', [snapshot.path]);
    } finally {
      await db.close();
    }
    final size = await snapshot.length();
    var verified = size > 0;
    if (verified) {
      final factory = _databaseFactoryOverride;
      final check = factory == null
          ? await openDatabase(snapshot.path, readOnly: true)
          : await factory.openDatabase(
              snapshot.path,
              options: OpenDatabaseOptions(readOnly: true),
            );
      try {
        final rows = await check.rawQuery('PRAGMA integrity_check');
        verified = rows.first.values.first?.toString() == 'ok';
      } finally {
        await check.close();
      }
    }
    if (!verified) {
      if (await snapshot.exists()) await snapshot.delete();
      throw StateError(
        'Database snapshot verification failed; migration aborted.',
      );
    }
    _lastSnapshotAt = now;
    await _pruneSnapshots();
    return snapshot;
  }

  Future<List<File>> _snapshotFiles() async {
    if (!await _snapshotDir.exists()) return const [];
    final files = await _snapshotDir
        .list()
        .where((entity) => entity is File && entity.path.endsWith('.db'))
        .cast<File>()
        .toList();
    final stats = <(File, DateTime)>[];
    for (final file in files) {
      stats.add((file, (await file.stat()).modified));
    }
    stats.sort((a, b) => b.$2.compareTo(a.$2));
    return stats.map((entry) => entry.$1).toList(growable: false);
  }

  Future<void> _pruneSnapshots() async {
    final files = await _snapshotFiles();
    for (final file in files.skip(AppDatabase.snapshotKeepCount)) {
      try {
        await file.delete();
      } catch (_) {
        // Pruning is housekeeping; a locked old snapshot must not
        // block opening the database.
      }
    }
  }

  Future<void> _restoreSnapshot(File snapshot) async {
    for (final suffix in const ['', '-wal', '-shm', '-journal']) {
      final file = File('$dbPath$suffix');
      if (await file.exists()) await file.delete();
    }
    await snapshot.copy(dbPath);
  }
}
