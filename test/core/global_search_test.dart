import 'dart:io';

import 'package:avaca/core/database.dart';
import 'package:avaca/models/work.dart';
import 'package:avaca/models/work_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  group('global search', () {
    late Directory directory;
    late AppDatabase database;
    late int remuId;
    late int otherId;

    Future<int> actressId(String name) async {
      final sqlite = await database.database;
      final rows = await sqlite.query(
        'actresses',
        columns: ['id'],
        where: 'name = ?',
        whereArgs: [name],
      );
      return rows.single['id'] as int;
    }

    setUp(() async {
      directory = await Directory.systemTemp.createTemp(
        'avaca_global_search_test_',
      );
      database = AppDatabase.forTesting(
        baseDir: directory.path,
        databaseFactory: databaseFactoryFfi,
      );
      await database.init();
      await database.addActress(name: '涼森れむ', tags: '清純,笑容');
      await database.addActress(name: '另一位女優', tags: '成熟');
      remuId = await actressId('涼森れむ');
      otherId = await actressId('另一位女優');
      await database.replaceActressAliases(
        actressId: remuId,
        aliases: const ['Remu Suzumori', 'れむたん'],
      );
      final workId = await database.upsertActressWork(
        actressId: remuId,
        work: const Work(
          code: 'ABC-123',
          title: '夏日物語',
          releaseDate: '2024-07-16',
          studio: '測試製作商',
          publisher: '測試發行商',
          series: '四季系列',
        ),
        performerSource: 'javbus',
        performers: const [WorkPerformer(name: '客串演員')],
      );
      await database.updateWorkStorage(
        workId: workId,
        record: const WorkStorageRecord(
          storageOptions: {WorkStorageOption.original},
        ),
      );
      await database.upsertActressWork(
        actressId: otherId,
        work: const Work(code: 'XYZ-999', title: '冬日物語'),
      );
    });

    tearDown(() async {
      await database.close();
      if (directory.existsSync()) {
        await directory.delete(recursive: true);
      }
    });

    test('matches actresses by name, alias, and tag', () async {
      final byName = await database.searchCollection('涼森');
      expect(byName.actresses.map((hit) => hit.id), [remuId]);
      expect(byName.actresses.single.matchedAlias, isNull);

      final byAlias = await database.searchCollection('れむたん');
      expect(byAlias.actresses.single.id, remuId);
      expect(byAlias.actresses.single.matchedAlias, 'れむたん');

      final byTag = await database.searchCollection('笑容');
      expect(byTag.actresses.single.id, remuId);
      expect(byTag.actresses.single.matchedTag, '笑容');
      expect(byTag.actressCount, 1);
    });

    test('matches work codes in any separator or case form', () async {
      for (final query in ['abc123', 'ABC 123', 'ABC-123', 'abc_123']) {
        final results = await database.searchCollection(query);
        expect(results.works.map((hit) => hit.code), [
          'ABC-123',
        ], reason: query);
        expect(results.works.single.isStored, isTrue, reason: query);
        expect(results.works.single.actressNames, ['涼森れむ'], reason: query);
        expect(results.works.single.releaseDate, '2024-07-16');
      }
    });

    test(
      'matches works by title, series, studio, publisher, performer',
      () async {
        for (final query in ['夏日', '四季系列', '測試製作商', '測試發行商', '客串演員']) {
          final results = await database.searchCollection(query);
          expect(
            results.works.map((hit) => hit.code),
            contains('ABC-123'),
            reason: query,
          );
        }
        // A linked actress name also finds her works.
        final byActress = await database.searchCollection('涼森れむ');
        expect(byActress.works.map((hit) => hit.code), contains('ABC-123'));
      },
    );

    test('escapes LIKE wildcards in user input', () async {
      await database.addActress(name: '100%女優');
      await database.addActress(name: '1000女優');
      final percent = await database.searchCollection('100%');
      expect(percent.actresses.map((hit) => hit.name), ['100%女優']);

      await database.addActress(name: 'A_B女優');
      await database.addActress(name: 'AXB女優');
      final underscore = await database.searchCollection('A_B');
      expect(underscore.actresses.map((hit) => hit.name), ['A_B女優']);

      await database.upsertWork(const Work(code: 'PCT-001', title: '100%完成'));
      await database.upsertWork(const Work(code: 'PCT-002', title: '1000完成'));
      final workPercent = await database.searchCollection('100%完成');
      expect(workPercent.works.map((hit) => hit.code), ['PCT-001']);
    });

    test('orders exact matches before partial matches', () async {
      await database.addActress(name: 'れむ');
      final actresses = await database.searchCollection('れむ');
      expect(actresses.actresses.first.name, 'れむ');

      await database.upsertWork(const Work(code: 'ABC-1234', title: '續集'));
      final works = await database.searchCollection('ABC-123');
      expect(works.works.first.code, 'ABC-123');
    });

    test('caps each section but reports full counts', () async {
      for (var i = 0; i < 5; i++) {
        await database.addActress(name: '同名系列$i');
      }
      final results = await database.searchCollection(
        '同名系列',
        limitPerSection: 2,
      );
      expect(results.actresses, hasLength(2));
      expect(results.actressCount, 5);
    });

    test('empty and separator-only queries match nothing', () async {
      expect((await database.searchCollection('  ')).isEmpty, isTrue);
      expect((await database.searchCollection('---')).isEmpty, isTrue);
    });
  });
}
