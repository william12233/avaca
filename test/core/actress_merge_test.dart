import 'dart:io';

import 'package:avaca/core/database.dart';
import 'package:avaca/models/actress_merge.dart';
import 'package:avaca/models/work.dart';
import 'package:avaca/services/data_transfer_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late Directory directory;
  late AppDatabase database;

  Future<int> addActress(
    String name, {
    String mainType = '',
    String tags = '',
    List<String> aliases = const [],
  }) async {
    await database.addActress(name: name, mainType: mainType, tags: tags);
    final sqlite = await database.database;
    final id =
        (await sqlite.query(
              'actresses',
              columns: ['id'],
              where: 'name = ?',
              whereArgs: [name],
            )).single['id']
            as int;
    if (aliases.isNotEmpty) {
      await database.replaceActressAliases(actressId: id, aliases: aliases);
    }
    return id;
  }

  Future<void> addWork(int actressId, String code) async {
    await database.upsertActressWork(
      actressId: actressId,
      work: Work(code: code, title: '作品 $code'),
    );
  }

  setUp(() async {
    directory = await Directory.systemTemp.createTemp(
      'avaca_actress_merge_test_',
    );
    database = AppDatabase.forTesting(
      baseDir: directory.path,
      databaseFactory: databaseFactoryFfi,
    );
    await database.init();
  });

  tearDown(() async {
    await database.close();
    if (directory.existsSync()) {
      await directory.delete(recursive: true);
    }
  });

  group('duplicate detection', () {
    test('finds name, alias and shared-work reasons', () async {
      final a = await addActress('涼森れむ', aliases: ['Remu']);
      final b = await addActress('れむ', aliases: ['涼森れむ']);
      await addWork(a, 'AAA-001');
      await addWork(a, 'AAA-002');
      await addWork(b, 'AAA-001');
      await addWork(b, 'AAA-002');

      final candidates = await database.findDuplicateActressCandidates();
      expect(candidates, hasLength(1));
      final candidate = candidates.single;
      expect(
        candidate.reasons,
        containsAll([
          DuplicateActressReason.nameMatchesAlias,
          DuplicateActressReason.sharedWorks,
        ]),
      );
      expect(candidate.sharedWorkCount, 2);
    });

    test('same name ignoring case and shared alias are detected', () async {
      await addActress('Remu Suzumori', aliases: ['れむたん']);
      await addActress('remu suzumori');
      await addActress('另一位', aliases: ['れむたん']);

      final candidates = await database.findDuplicateActressCandidates();
      final reasons = candidates.expand((c) => c.reasons).toSet();
      expect(reasons, contains(DuplicateActressReason.sameName));
      expect(reasons, contains(DuplicateActressReason.sameAlias));
    });

    test('co-stars sharing one work are not flagged', () async {
      final a = await addActress('女優甲');
      final b = await addActress('女優乙');
      await addWork(a, 'AAA-001');
      await addWork(a, 'AAA-002');
      await addWork(a, 'AAA-003');
      await addWork(b, 'AAA-001');
      await addWork(b, 'BBB-001');
      await addWork(b, 'BBB-002');

      expect(await database.findDuplicateActressCandidates(), isEmpty);
    });
  });

  group('merge', () {
    test('unions works, tags, aliases and fills blank fields', () async {
      final primary = await addActress(
        '涼森れむ',
        mainType: '有碼',
        tags: '清純',
        aliases: ['Remu'],
      );
      final secondary = await addActress(
        'れむ',
        mainType: 'FC2',
        tags: '笑容,清純',
        aliases: ['れむたん'],
      );
      await addWork(primary, 'AAA-001');
      await addWork(primary, 'AAA-002');
      await addWork(secondary, 'AAA-002');
      await addWork(secondary, 'AAA-003');

      final sqlite = await database.database;
      await sqlite.update(
        'actresses',
        {'memo': '主要備註', 'rating_face': 5, 'height': '160'},
        where: 'id = ?',
        whereArgs: [primary],
      );
      await sqlite.update(
        'actresses',
        {
          'memo': '次要備註',
          'rating_face': 3,
          'rating_charm': 4,
          'cup': 'F',
          'birth_date': '1997-12-03',
          'tracking_enabled': 0,
        },
        where: 'id = ?',
        whereArgs: [secondary],
      );

      final report = await database.mergeActresses(
        primaryId: primary,
        secondaryId: secondary,
      );
      expect(report.worksCarriedOver, 1);
      expect(report.totalWorks, 3);

      final merged = await database.getActressById(primary);
      expect(merged, isNotNull);
      expect(await database.getActressById(secondary), isNull);
      expect(merged!['main_type'], '有碼,FC2');
      final tagRow = await sqlite.query(
        'actresses',
        columns: ['tags'],
        where: 'id = ?',
        whereArgs: [primary],
      );
      expect(tagRow.single['tags'], '清純,笑容');
      expect(merged['memo'], '主要備註\n次要備註');
      expect(merged['rating_face'], 5);
      expect(merged['rating_charm'], 4);
      expect(merged['height'], '160');
      expect(merged['cup'], 'F');
      expect(merged['birth_date'], '1997-12-03');
      // Tracking switch keeps the primary's setting.
      expect(merged['tracking_enabled'], 1);
      expect(merged['aliases'], containsAll(['Remu', 'れむたん', 'れむ']));
      final codes = (await database.getWorksForActress(
        primary,
      )).map((work) => work['code']).toSet();
      expect(codes, {'AAA-001', 'AAA-002', 'AAA-003'});
    });

    test('moves inbox, ignores, seen works and batch items', () async {
      final primary = await addActress('主要');
      final secondary = await addActress('次要');
      await addWork(primary, 'AAA-001');
      final workId = await database.upsertActressWork(
        actressId: secondary,
        work: const Work(code: 'AAA-002', title: '新作'),
      );
      final sqlite = await database.database;
      final now = DateTime.now().toUtc().toIso8601String();
      await sqlite.insert('tracking_batches', {
        'id': 'batch-1',
        'state': 'completed',
        'total_count': 2,
        'created_at': now,
        'updated_at': now,
      });
      await sqlite.insert('tracking_batch_items', {
        'batch_id': 'batch-1',
        'actress_id': primary,
        'actress_name_snapshot': '主要',
        'state': 'completed',
        'found_count': 1,
        'updated_at': now,
      });
      await sqlite.insert('tracking_batch_items', {
        'batch_id': 'batch-1',
        'actress_id': secondary,
        'actress_name_snapshot': '次要',
        'state': 'completed',
        'found_count': 2,
        'updated_at': now,
      });
      await sqlite.insert('new_work_inbox', {
        'actress_id': secondary,
        'work_id': workId,
        'code': 'AAA-002',
        'batch_id': 'batch-1',
        'discovered_at': now,
      });
      await sqlite.insert('new_work_ignores', {
        'actress_id': secondary,
        'code': 'AAA-009',
        'created_at': now,
      });
      await sqlite.insert('tracking_seen_works', {
        'actress_id': secondary,
        'code': 'AAA-010',
        'outcome': 'excluded',
        'settings_key': 'key-1',
        'updated_at': now,
      });

      await database.mergeActresses(primaryId: primary, secondaryId: secondary);

      final inbox = await sqlite.query('new_work_inbox');
      expect(inbox.single['actress_id'], primary);
      expect(inbox.single['code'], 'AAA-002');
      final ignores = await sqlite.query('new_work_ignores');
      expect(ignores.single['actress_id'], primary);
      final seen = await sqlite.query('tracking_seen_works');
      expect(seen.single['actress_id'], primary);
      final items = await sqlite.query('tracking_batch_items');
      expect(items, hasLength(1));
      expect(items.single['actress_id'], primary);
      expect(items.single['found_count'], 3);
    });

    test(
      'refuses merge while a scrape job is active, changing nothing',
      () async {
        final primary = await addActress('主要');
        final secondary = await addActress('次要');
        await addWork(secondary, 'AAA-001');
        final sqlite = await database.database;
        final now = DateTime.now().toUtc().toIso8601String();
        await sqlite.insert('scrape_jobs', {
          'id': 'job-1',
          'actress_id': secondary,
          'actress_name_snapshot': '次要',
          'state': 'running',
          'phase': 'collecting',
          'options_snapshot': '{}',
          'source_settings_snapshot': '{}',
          'rules_version_snapshot': '1',
          'rules_snapshot': '{}',
          'created_at': now,
          'updated_at': now,
        });

        await expectLater(
          database.mergeActresses(primaryId: primary, secondaryId: secondary),
          throwsA(isA<ActressMergeActiveJobException>()),
        );
        expect(await database.getActressById(primary), isNotNull);
        expect(await database.getActressById(secondary), isNotNull);
        expect(await database.getWorkCountForActress(primary), 0);
        expect(await database.getWorkCountForActress(secondary), 1);
      },
    );

    test('missing secondary fails atomically', () async {
      final primary = await addActress('主要');
      await addWork(primary, 'AAA-001');
      await expectLater(
        database.mergeActresses(primaryId: primary, secondaryId: 9999),
        throwsStateError,
      );
      expect(await database.getWorkCountForActress(primary), 1);
      expect(
        (await database.getActressById(primary))?['aliases'],
        isNot(contains('主要')),
      );
    });

    test('merged result round-trips through backup and restore', () async {
      final primary = await addActress('涼森れむ', aliases: ['Remu']);
      final secondary = await addActress('れむ', aliases: ['れむたん']);
      await addWork(primary, 'AAA-001');
      await addWork(secondary, 'AAA-002');
      await database.mergeActresses(primaryId: primary, secondaryId: secondary);

      final exported = await DataTransferService(db: database).buildExport();
      expect(exported.summary.actresses, 1);
      expect(exported.summary.works, 2);

      final targetDirectory = await Directory.systemTemp.createTemp(
        'avaca_actress_merge_target_',
      );
      final target = AppDatabase.forTesting(
        baseDir: targetDirectory.path,
        databaseFactory: databaseFactoryFfi,
      );
      await target.init();
      try {
        final result = await DataTransferService(
          db: target,
        ).importArchive(bytes: exported.bytes);
        expect(result.succeeded, isTrue);
        final actresses = await target.getAllActresses();
        expect(actresses, hasLength(1));
        final importedId = actresses.single['id'] as int;
        final details = await target.getActressById(importedId);
        expect(details?['aliases'], containsAll(['Remu', 'れむたん', 'れむ']));
        expect(await target.getWorkCountForActress(importedId), 2);
      } finally {
        await target.close();
        await targetDirectory.delete(recursive: true);
      }
    });
  });
}
