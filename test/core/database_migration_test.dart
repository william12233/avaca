import 'dart:io';

import 'package:avaca/core/database.dart';
import 'package:avaca/models/work_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late Directory directory;
  AppDatabase? database;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('avaca-migration-');
  });

  tearDown(() async {
    await database?.close();
    database = null;
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  });

  AppDatabase open({
    Future<void> Function(int from, int to)? migrationHookForTesting,
  }) {
    return database = AppDatabase.forTesting(
      baseDir: directory.path,
      databaseFactory: databaseFactoryFfi,
      migrationHookForTesting: migrationHookForTesting,
    );
  }

  Future<List<File>> snapshots() async {
    final dir = Directory(
      path.join(directory.path, AppDatabase.snapshotDirName),
    );
    if (!await dir.exists()) return const [];
    return dir
        .listSync()
        .whereType<File>()
        .where((file) => file.path.endsWith('.db'))
        .toList();
  }

  /// A version-1 database as shipped before versioned migrations:
  /// minimal actresses/works tables, user_version 1, real rows.
  Future<void> createLegacyV1() async {
    final legacy = await databaseFactoryFfi.openDatabase(
      path.join(directory.path, AppDatabase.databaseFileName),
    );
    await legacy.execute('''
      CREATE TABLE actresses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        img_path TEXT,
        modified_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
      )
    ''');
    await legacy.execute('''
      CREATE TABLE works (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        code TEXT NOT NULL COLLATE NOCASE UNIQUE,
        title TEXT NOT NULL
      )
    ''');
    await legacy.insert('actresses', {'name': '舊女優'});
    await legacy.insert('works', {'code': 'OLD-001', 'title': '舊作品'});
    await legacy.execute('PRAGMA user_version = 1');
    await legacy.close();
  }

  test('fresh install starts at target version without a snapshot', () async {
    final db = open();
    await db.init();
    expect(db.openedSchemaVersion, AppDatabase.schemaVersion);
    expect(db.migrationError, isNull);
    expect(await snapshots(), isEmpty);
    await db.close();

    final reopened = open();
    await reopened.init();
    expect(reopened.openedSchemaVersion, AppDatabase.schemaVersion);
    expect(await snapshots(), isEmpty);
  });

  test('legacy v1 migrates with one snapshot and keeps its data', () async {
    await createLegacyV1();
    final db = open();
    await db.init();

    expect(db.openedSchemaVersion, AppDatabase.schemaVersion);
    expect(db.migrationError, isNull);
    final taken = await snapshots();
    expect(taken, hasLength(1));
    expect(path.basename(taken.single.path), contains('v1-to-v2'));

    final actresses = await db.getAllActresses();
    expect(actresses.single['name'], '舊女優');
    expect(actresses.single['tracking_enabled'], 1);
    final sqlite = await db.database;
    final works = await sqlite.query('works');
    expect(works.single['code'], 'OLD-001');
    await db.close();

    // Up-to-date launches do not snapshot again.
    final reopened = open();
    await reopened.init();
    expect(reopened.openedSchemaVersion, AppDatabase.schemaVersion);
    expect(await snapshots(), hasLength(1));
  });

  test('failed migration restores snapshot and reopens at old version, '
      'then the next launch retries', () async {
    await createLegacyV1();
    final failing = open(
      migrationHookForTesting: (from, to) async =>
          throw StateError('injected migration failure'),
    );
    await failing.init();

    expect(failing.migrationError, contains('injected migration failure'));
    expect(failing.openedSchemaVersion, 1);
    expect(await snapshots(), hasLength(1));
    final sqlite = await failing.database;
    final actresses = await sqlite.query('actresses');
    expect(actresses.single['name'], '舊女優');
    final works = await sqlite.query('works');
    expect(works.single['title'], '舊作品');
    await failing.close();

    final retried = open();
    await retried.init();
    expect(retried.migrationError, isNull);
    expect(retried.openedSchemaVersion, AppDatabase.schemaVersion);
    final migrated = await retried.getAllActresses();
    expect(migrated.single['name'], '舊女優');
    expect((await snapshots()).length, lessThanOrEqualTo(3));
  });

  test('snapshots are pruned to the newest three', () async {
    await createLegacyV1();
    final dir = Directory(
      path.join(directory.path, AppDatabase.snapshotDirName),
    );
    await dir.create(recursive: true);
    for (var i = 0; i < 5; i++) {
      final file = File(path.join(dir.path, 'avaca-v0-to-v1-old-$i.db'));
      await file.writeAsBytes([i]);
      await file.setLastModified(DateTime(2020, 1, i + 1));
    }

    final db = open();
    await db.init();
    final kept = await snapshots();
    expect(kept, hasLength(AppDatabase.snapshotKeepCount));
    expect(
      kept.map((file) => path.basename(file.path)),
      contains(contains('v1-to-v2')),
    );
  });

  test('batch storage patch applies only changed fields atomically', () async {
    final db = open();
    await db.init();
    final sqlite = await db.database;
    Future<int> insertWork(
      String code, {
      int cracked = 0,
      int original = 0,
      int subtitles = 0,
      String? quality,
      int? frameRate,
    }) {
      return sqlite.insert('works', {
        'code': code,
        'title': code,
        'is_stored': (cracked + original + subtitles) > 0 ? 1 : 0,
        'storage_cracked': cracked,
        'storage_original': original,
        'storage_subtitles': subtitles,
        'storage_quality': quality,
        'storage_frame_rate': frameRate,
      });
    }

    final a = await insertWork(
      'AAA-001',
      cracked: 1,
      quality: '1080',
      frameRate: 30,
    );
    final b = await insertWork(
      'BBB-002',
      original: 1,
      subtitles: 1,
      quality: '720',
      frameRate: 60,
    );
    final c = await insertWork('CCC-003');

    // Only subtitles on + quality 2K: cracked/original/frameRate keep
    // each work's own value; the unstored work gains subtitles only.
    final updated = await db.updateWorksStorageBatch(
      workIds: [a, b, c],
      patch: const WorkStoragePatch(
        optionChanges: {WorkStorageOption.subtitles: true},
        qualityChanged: true,
        quality: '2K',
      ),
    );
    expect(updated, 3);

    Future<Map<String, Object?>> row(int id) async =>
        (await sqlite.query('works', where: 'id = ?', whereArgs: [id])).single;
    final rowA = await row(a);
    expect(rowA['storage_cracked'], 1);
    expect(rowA['storage_original'], 0);
    expect(rowA['storage_subtitles'], 1);
    expect(rowA['storage_quality'], '2K');
    expect(rowA['storage_frame_rate'], 30);
    final rowB = await row(b);
    expect(rowB['storage_cracked'], 0);
    expect(rowB['storage_original'], 1);
    expect(rowB['storage_quality'], '2K');
    expect(rowB['storage_frame_rate'], 60);
    final rowC = await row(c);
    expect(rowC['is_stored'], 1);
    expect(rowC['storage_subtitles'], 1);
    expect(rowC['storage_frame_rate'], isNull);

    // Removing every option clears quality/frame rate (single-work
    // semantics), untouched works outside the selection stay put.
    await db.updateWorksStorageBatch(
      workIds: [a],
      patch: const WorkStoragePatch(
        optionChanges: {
          WorkStorageOption.cracked: false,
          WorkStorageOption.subtitles: false,
        },
      ),
    );
    final cleared = await row(a);
    expect(cleared['is_stored'], 0);
    expect(cleared['storage_quality'], isNull);
    expect(cleared['storage_frame_rate'], isNull);
    expect((await row(b))['storage_quality'], '2K');

    // Empty patch and empty selection are no-ops.
    expect(
      await db.updateWorksStorageBatch(
        workIds: [b],
        patch: const WorkStoragePatch(),
      ),
      0,
    );
    expect(
      await db.updateWorksStorageBatch(
        workIds: const [],
        patch: const WorkStoragePatch(qualityChanged: true, quality: '4K'),
      ),
      0,
    );
  });
}
