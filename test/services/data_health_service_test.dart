import 'dart:io';

import 'package:avaca/core/database.dart';
import 'package:avaca/models/data_health.dart';
import 'package:avaca/models/work.dart';
import 'package:avaca/services/data_health_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test('loads all health sections for an operational database', () async {
    final directory = await Directory.systemTemp.createTemp(
      'avaca-data-health-test-',
    );
    final db = AppDatabase.forTesting(
      baseDir: directory.path,
      databaseFactory: databaseFactoryFfi,
    );
    try {
      await db.init();
      await db.addActress(name: '健康度測試女優');
      final actressId =
          (await (await db.database).query('actresses')).single['id'] as int;
      await db.upsertActressWork(
        actressId: actressId,
        work: const Work(code: 'HEALTH-1', title: '健康度測試作品'),
      );
      final snapshot = await DataHealthService(db: db).load();

      expect(snapshot.actressCount, 1);
      expect(snapshot.workCount, 1);
      expect(snapshot.notStoredWorkCount, 1);
      expect(snapshot.warnings, isEmpty);
    } finally {
      await db.close();
      if (await directory.exists()) await directory.delete(recursive: true);
    }
  });

  test('keeps other sections available when one health query fails', () async {
    final directory = await Directory.systemTemp.createTemp(
      'avaca-data-health-partial-test-',
    );
    final db = AppDatabase.forTesting(
      baseDir: directory.path,
      databaseFactory: databaseFactoryFfi,
    );
    try {
      await db.init();
      await db.addActress(name: '部分失敗測試女優');
      final database = await db.database;
      await database.execute('DROP TABLE pending_file_deletions');

      final snapshot = await DataHealthService(db: db).load();

      expect(snapshot.actressCount, 1);
      expect(snapshot.workCount, 0);
      expect(snapshot.pendingDeletionCount, 0);
      expect(snapshot.warnings, contains('pendingDeletions'));
    } finally {
      await db.close();
      if (await directory.exists()) await directory.delete(recursive: true);
    }
  });

  test(
    'tile counts equal drill-down list lengths with distinct works',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'avaca-data-health-distinct-test-',
      );
      final db = AppDatabase.forTesting(
        baseDir: directory.path,
        databaseFactory: databaseFactoryFfi,
      );
      try {
        await db.init();
        final database = await db.database;
        final actressId = await database.insert('actresses', {'name': '女優甲'});
        Future<int> insertWork(Map<String, Object?> values) =>
            database.insert('works', values);
        // Missing two metadata fields and both images, no provenance.
        final multiId = await insertWork({
          'code': 'MULTI-001',
          'title': '多重缺漏',
          'publisher': '發行商',
          'series': '系列',
          'is_stored': 0,
        });
        // Missing one metadata field and both image references.
        final secondId = await insertWork({
          'code': 'SECOND-002',
          'title': '第二部',
          'release_date': '2026-01-01',
          'studio': '製作商',
          'series': '系列',
          'detail_image_path': 'missing-detail.jpg',
          'is_stored': 1,
        });
        // Complete fields, images missing, not linked to any actress.
        await insertWork({
          'code': 'THIRD-003',
          'title': '第三部',
          'release_date': '2026-01-02',
          'studio': '製作商',
          'publisher': '發行商',
          'series': '系列',
          'is_stored': 0,
        });
        for (final workId in [multiId, secondId]) {
          await database.insert('actress_works', {
            'actress_id': actressId,
            'work_id': workId,
          });
        }
        for (final workId in [secondId]) {
          await database.insert('work_field_provenance', {
            'work_id': workId,
            'field': 'title',
            'source': 'test',
          });
        }
        final thirdId =
            (await database.query(
                  'works',
                  columns: ['id'],
                  where: 'code = ?',
                  whereArgs: ['THIRD-003'],
                )).single['id']
                as int;
        await database.insert('work_field_provenance', {
          'work_id': thirdId,
          'field': 'title',
          'source': 'test',
        });
        await database.insert('pending_file_deletions', {'path': '/tmp/a.jpg'});
        await database.insert('pending_file_deletions', {'path': '/tmp/b.jpg'});

        final service = DataHealthService(db: db);
        final snapshot = await service.load();

        // Per-field counts sum higher; displayed counts are distinct works.
        expect(
          snapshot.missingReleaseDateCount +
              snapshot.missingStudioCount +
              snapshot.missingPublisherCount +
              snapshot.missingSeriesCount,
          3,
        );
        expect(snapshot.metadataWorkCount, 2);
        expect(snapshot.metadataIssueCount, 2);
        expect(
          snapshot.missingCardImageCount + snapshot.missingDetailImageCount,
          6,
        );
        expect(snapshot.missingImageWorkCount, 3);
        expect(snapshot.missingProvenanceCount, 1);
        expect(snapshot.pendingDeletionCount, 2);
        expect(snapshot.notStoredWorkCount, 2);

        final counts = <DataHealthIssueKind, int>{
          DataHealthIssueKind.actresses: snapshot.actressCount,
          DataHealthIssueKind.works: snapshot.workCount,
          DataHealthIssueKind.storedWorks: snapshot.storedWorkCount,
          DataHealthIssueKind.notStoredWorks: snapshot.notStoredWorkCount,
          DataHealthIssueKind.metadata: snapshot.metadataWorkCount,
          DataHealthIssueKind.missingImages: snapshot.missingImageWorkCount,
          DataHealthIssueKind.missingProvenance:
              snapshot.missingProvenanceCount,
          DataHealthIssueKind.pendingDeletions: snapshot.pendingDeletionCount,
        };
        for (final entry in counts.entries) {
          final items = await service.listIssues(entry.key);
          expect(items.length, entry.value, reason: '${entry.key}');
        }

        final metadata = await service.listIssues(DataHealthIssueKind.metadata);
        final multi = metadata.singleWhere((item) => item.code == 'MULTI-001');
        expect(multi.missingFields, [
          DataHealthMissingField.releaseDate,
          DataHealthMissingField.studio,
        ]);
        expect(multi.actressName, '女優甲');
        expect(multi.actressIds, [actressId]);

        final images = await service.listIssues(
          DataHealthIssueKind.missingImages,
        );
        expect(
          images.singleWhere((item) => item.code == 'MULTI-001').missingFields,
          [
            DataHealthMissingField.cardImage,
            DataHealthMissingField.detailImage,
          ],
        );
        final third = images.singleWhere((item) => item.code == 'THIRD-003');
        expect(third.actressIds, isEmpty);
        expect(third.actressName, isNull);

        final pending = await service.listIssues(
          DataHealthIssueKind.pendingDeletions,
        );
        expect(pending.map((item) => item.path), ['/tmp/a.jpg', '/tmp/b.jpg']);
      } finally {
        await db.close();
        if (await directory.exists()) await directory.delete(recursive: true);
      }
    },
  );
}
