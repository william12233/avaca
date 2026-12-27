import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:avaca/core/database.dart';
import 'package:crypto/crypto.dart';
import 'package:avaca/models/data_transfer_manifest.dart';
import 'package:avaca/models/work_storage.dart';
import 'package:avaca/models/data_transfer_models.dart';
import 'package:avaca/models/work.dart';
import 'package:avaca/models/new_work_tracking.dart';
import 'package:avaca/services/data_transfer_service.dart';
import 'package:avaca/services/new_work_tracking_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late Directory sourceDirectory;
  late Directory targetDirectory;
  late AppDatabase source;
  late AppDatabase target;

  setUp(() async {
    sourceDirectory = await Directory.systemTemp.createTemp(
      'avaca_transfer_source_',
    );
    targetDirectory = await Directory.systemTemp.createTemp(
      'avaca_transfer_target_',
    );
    source = AppDatabase.forTesting(
      baseDir: sourceDirectory.path,
      databaseFactory: databaseFactoryFfi,
    );
    target = AppDatabase.forTesting(
      baseDir: targetDirectory.path,
      databaseFactory: databaseFactoryFfi,
    );
    await source.init();
    await target.init();
  });

  tearDown(() async {
    await source.close();
    await target.close();
    if (sourceDirectory.existsSync()) {
      await sourceDirectory.delete(recursive: true);
    }
    if (targetDirectory.existsSync()) {
      await targetDirectory.delete(recursive: true);
    }
  });

  test(
    'work images use actress folders and original ps and pl files',
    () async {
      final card = File(path.join(source.imgDir, 'card.jpg'));
      final detail = File(path.join(source.imgDir, 'detail.webp'));
      final avatar = File(path.join(source.imgDir, 'avatar.png'));
      await card.writeAsBytes([1, 2, 3]);
      await detail.writeAsBytes([4, 5, 6]);
      await avatar.writeAsBytes([7, 8, 9]);
      final sqlite = await source.database;
      final first = await sqlite.insert('actresses', {
        'name': 'Actor/Test',
        'img_path': avatar.path,
      });
      final second = await sqlite.insert('actresses', {'name': 'Actor:Test'});
      final work = await sqlite.insert('works', {
        'code': 'SONE-561',
        'title': 'Shared work',
        'card_image_path': card.path,
        'detail_image_path': detail.path,
      });
      final collision = await sqlite.insert('works', {
        'code': 'A/B-001',
        'title': 'First collision',
        'card_image_path': card.path,
      });
      final other = await sqlite.insert('works', {
        'code': 'A:B-001',
        'title': 'Second collision',
        'card_image_path': card.path,
        'detail_image_path': path.join(source.imgDir, 'missing.jpg'),
      });
      for (final (actress, workId) in [
        (first, work),
        (second, work),
        (second, collision),
        (second, other),
      ]) {
        await sqlite.insert('actress_works', {
          'actress_id': actress,
          'work_id': workId,
        });
      }
      final service = DataTransferService(db: source);
      expect(
        (await service.listExportActresses()).first.imagePath,
        avatar.path,
      );
      final single = await service.buildWorkImageExport(actressId: first);
      final singleZip = ZipDecoder().decodeBytes(single.bytes);
      expect(singleZip.files.map((file) => file.name), [
        'Actor_Test/avatar.png',
        'Actor_Test/SONE-561ps.jpg',
        'Actor_Test/SONE-561pl.webp',
      ]);
      expect(singleZip.files.first.content, [7, 8, 9]);
      expect(singleZip.files[1].content, [1, 2, 3]);
      expect(singleZip.files.last.content, [4, 5, 6]);
      expect(single.summary.images, 3);

      final output = File(path.join(targetDirectory.path, 'work-images.zip'));
      final all = await service.buildWorkImageExport(outputPath: output.path);
      final allZip = ZipDecoder().decodeBytes(await output.readAsBytes());
      final secondFolder = 'Actor_Test ($second)';
      expect(allZip.files.map((file) => file.name), [
        'Actor_Test/SONE-561ps.jpg',
        'Actor_Test/SONE-561pl.webp',
        '$secondFolder/SONE-561ps.jpg',
        '$secondFolder/SONE-561pl.webp',
        '$secondFolder/A_B-001ps.jpg',
        '$secondFolder/work-$other/A_B-001ps.jpg',
      ]);
      expect(all.summary.skippedImages, 2);
      expect(all.summary.works, 3);
      expect(all.summary.actresses, 2);
      expect(all.summary.images, 6);
    },
  );

  test('single actress export can contain just the avatar', () async {
    final avatar = File(path.join(source.imgDir, 'avatar.webp'));
    await avatar.writeAsBytes([7, 8, 9]);
    final id = await (await source.database).insert('actresses', {
      'name': 'Avatar only',
      'img_path': avatar.path,
    });
    final export = await DataTransferService(
      db: source,
    ).buildWorkImageExport(actressId: id);
    final entry = ZipDecoder().decodeBytes(export.bytes).files.single;
    expect(entry.name, 'Avatar only/avatar.webp');
    expect(entry.content, [7, 8, 9]);
    expect(export.summary.actresses, 1);
    expect(export.summary.works, 0);
    expect(export.summary.images, 1);
  });

  test('an export without work images leaves the destination intact', () async {
    final destination = File(path.join(targetDirectory.path, 'empty.zip'));
    await destination.writeAsString('existing');
    await expectLater(
      DataTransferService(
        db: source,
      ).buildWorkImageExport(outputPath: destination.path),
      throwsA(
        isA<DataTransferException>().having(
          (error) => error.code,
          'code',
          'no_work_images',
        ),
      ),
    );
    expect(await destination.readAsString(), 'existing');
  });

  test(
    'exported ZIP imports into a clean database with usable images',
    () async {
      final avatar = File(path.join(source.imgDir, 'avatar.jpg'));
      final card = File(path.join(source.imgDir, 'works', 'card.jpg'));
      final detail = File(path.join(source.imgDir, 'works', 'detail.jpg'));
      await card.parent.create(recursive: true);
      await avatar.writeAsBytes([1, 2, 3, 4]);
      await card.writeAsBytes([5, 6, 7]);
      await detail.writeAsBytes([8, 9]);

      await source.addActress(
        name: 'Round Trip Actor',
        imgPath: avatar.path,
        mainType: '無碼',
        tags: 'tag-a,tag-b',
        memo: 'memo',
        birthDate: '1999-01-01',
      );
      final sqlite = await source.database;
      final actressId =
          (await sqlite.query('actresses', columns: ['id'])).single['id']
              as int;
      await sqlite.update(
        'actresses',
        {'height': '160', 'weight': '48', 'bwh': '85-55-85', 'cup': 'F'},
        where: 'id = ?',
        whereArgs: [actressId],
      );
      await source.replaceActressAliases(
        actressId: actressId,
        aliases: const ['RTA', 'Round Trip'],
      );
      final workId = await source.upsertActressWork(
        actressId: actressId,
        work: Work(
          code: 'RT-001',
          title: 'Round Trip Work',
          releaseDate: '2026-01-02',
          durationMinutes: 120,
          studio: 'Studio',
          publisher: 'Publisher',
          series: 'Series',
          cardImagePath: card.path,
          detailImagePath: detail.path,
        ),
      );
      await source.updateWorkStorage(
        workId: workId,
        record: const WorkStorageRecord(
          storageOptions: {
            WorkStorageOption.cracked,
            WorkStorageOption.original,
          },
          quality: '4K',
          frameRate: 30,
        ),
      );

      final exported = await DataTransferService(db: source).buildExport();
      expect(exported.bytes, isNotEmpty);
      expect(exported.summary.actresses, 1);
      expect(exported.summary.works, 1);
      expect(exported.summary.images, 3);
      final archive = ZipDecoder().decodeBytes(exported.bytes);
      expect(
        archive.files.map((file) => file.name),
        containsAll(['assets/rt00001ps.jpg', 'assets/rt00001pl.jpg']),
      );

      final result = await DataTransferService(
        db: target,
      ).importArchive(bytes: exported.bytes);
      expect(result.succeeded, isTrue);

      final importedActors = await target.getAllActresses();
      expect(importedActors, hasLength(1));
      expect(importedActors.single['name'], 'Round Trip Actor');
      final importedId = importedActors.single['id'] as int;
      final importedDetails = await target.getActressById(importedId);
      expect(importedDetails?['birth_date'], '1999-01-01');
      expect(importedDetails?['aliases'], containsAll(['RTA', 'Round Trip']));
      expect(await target.getWorkCountForActress(importedId), 1);
      final importedWork = (await target.getWorksForActress(importedId)).single;
      expect(importedWork['code'], 'RT-001');
      expect(importedWork['is_stored'], 1);
      expect(importedWork['storage_cracked'], 1);
      expect(importedWork['storage_original'], 1);
      expect(importedWork['storage_subtitles'], 0);
      expect(importedWork['storage_quality'], '4K');
      expect(importedWork['storage_frame_rate'], 30);
      expect(
        path.basename(importedWork['card_image_path'] as String),
        'rt00001ps.jpg',
      );
      expect(
        path.basename(importedWork['detail_image_path'] as String),
        'rt00001pl.jpg',
      );
      expect(
        await File(importedActors.single['img_path'] as String).exists(),
        isTrue,
      );
      expect(
        await File(importedWork['card_image_path'] as String).exists(),
        isTrue,
      );
      expect(
        await File(importedWork['detail_image_path'] as String).exists(),
        isTrue,
      );
    },
  );

  test(
    'duplicate actor resolution keeps existing details but imports relations',
    () async {
      await source.addActress(name: 'Duplicate Actor', mainType: 'imported');
      final sourceDb = await source.database;
      final sourceActorId =
          (await sourceDb.query('actresses')).single['id'] as int;
      await source.upsertActressWork(
        actressId: sourceActorId,
        work: const Work(code: 'DUP-001', title: 'Imported Work'),
      );
      await target.addActress(name: 'duplicate actor', mainType: 'existing');

      DataTransferDuplicateCandidate? candidate;
      final exported = await DataTransferService(db: source).buildExport();
      final result = await DataTransferService(db: target).importArchive(
        bytes: exported.bytes,
        resolveDuplicate: (value) async {
          candidate = value;
          return DataTransferDuplicateResolution.keepExisting;
        },
      );

      expect(result.succeeded, isTrue);
      expect(candidate, isNotNull);
      expect(candidate!.existingWorkCount, 0);
      expect(candidate!.importedWorkCount, 1);
      final actors = await target.getAllActresses();
      expect(actors, hasLength(1));
      final targetActorId = actors.single['id'] as int;
      expect(
        (await target.getActressById(targetActorId))?['main_type'],
        'existing',
      );
      expect(await target.getWorkCountForActress(targetActorId), 1);
    },
  );

  test(
    'imports a file-backed archive without loading its assets map',
    () async {
      final assetBytes = Uint8List.fromList([1, 2, 3, 4]);
      final manifest = DataTransferManifest(
        exportedAt: DateTime.utc(2026, 1, 1).toIso8601String(),
        actresses: const [
          DataTransferActress(
            id: 'a000001',
            name: 'Streamed Actor',
            avatarAssetId: 'asset000001',
            birthDate: null,
            mainType: null,
            tags: null,
            memo: null,
            height: null,
            weight: null,
            bwh: null,
            cup: null,
            aliases: [],
          ),
        ],
        works: const [],
        relations: const [],
        assets: [
          DataTransferAsset(
            id: 'asset000001',
            path: 'assets/avatar.jpg',
            size: assetBytes.length,
            sha256: sha256.convert(assetBytes).toString(),
          ),
        ],
      );
      final bytes = Uint8List.fromList(
        ZipEncoder().encode(
          Archive()
            ..addFile(ArchiveFile.string('manifest.json', manifest.encode()))
            ..addFile(ArchiveFile.bytes('assets/avatar.jpg', assetBytes)),
        ),
      );
      final archivePath = path.join(sourceDirectory.path, 'streamed.zip');
      await File(archivePath).writeAsBytes(bytes);

      final result = await DataTransferService(
        db: target,
      ).importArchiveFile(file: File(archivePath));

      expect(result.succeeded, isTrue);
      final imported = (await target.getAllActresses()).single;
      expect(
        await File(imported['img_path'] as String).readAsBytes(),
        assetBytes,
      );
    },
  );

  test('invalid ZIP returns an error without changing the database', () async {
    final before = await (await target.database).rawQuery(
      'SELECT COUNT(*) AS count FROM actresses',
    );
    final result = await DataTransferService(
      db: target,
    ).importArchive(bytes: Uint8List.fromList([1, 2, 3, 4]));
    final after = await (await target.database).rawQuery(
      'SELECT COUNT(*) AS count FROM actresses',
    );
    expect(result.succeeded, isFalse);
    expect(result.error, isNotNull);
    expect(after.single['count'], before.single['count']);
  });

  test('ZIP traversal entries are rejected before staging files', () async {
    final manifest = DataTransferManifest(
      exportedAt: '2026-08-10T00:00:00Z',
      actresses: const [],
      works: const [],
      relations: const [],
      assets: [
        DataTransferAsset(
          id: 'asset000001',
          path: '../outside.jpg',
          size: 3,
          sha256:
              '039058c6f2c0cb492c533b0a4d14ef77cc0f78abccced5287d84a2b5f6a7c5be',
        ),
      ],
    );
    final archive = Archive()
      ..addFile(
        ArchiveFile.bytes('manifest.json', utf8.encode(manifest.encode())),
      )
      ..addFile(ArchiveFile.bytes('../outside.jpg', [1, 2, 3]));

    final result = await DataTransferService(
      db: target,
    ).importArchive(bytes: Uint8List.fromList(ZipEncoder().encode(archive)));

    expect(result.succeeded, isFalse);
    expect(result.error?.code, 'unsafe_archive');
    final count = await (await target.database).rawQuery(
      'SELECT COUNT(*) AS count FROM actresses',
    );
    expect(count.single['count'], 0);
  });

  test(
    'import keeps staged images referenced by the committed database rows',
    () async {
      final avatar = File(path.join(source.imgDir, 'avatar.jpg'));
      await avatar.writeAsBytes([1, 2, 3, 4]);
      await source.addActress(name: 'Staged Image Actor', imgPath: avatar.path);

      final exported = await DataTransferService(db: source).buildExport();
      final result = await DataTransferService(
        db: target,
      ).importArchive(bytes: exported.bytes);

      expect(result.succeeded, isTrue);
      final imported = (await target.getAllActresses()).single;
      final importedPath = imported['img_path'] as String;
      expect(importedPath, contains('.imports'));
      expect(await File(importedPath).readAsBytes(), [1, 2, 3, 4]);
    },
  );

  test('import normalizes legacy work asset names to the work code', () async {
    const payload = [1, 2, 3];
    const checksum =
        '039058c6f2c0cb492c533b0a4d14ef77cc0f78abccced5287d84a1a2011cfb81';
    final manifest = DataTransferManifest(
      exportedAt: '2026-08-10T00:00:00Z',
      actresses: const [],
      works: const [
        DataTransferWork(
          id: 'w000001',
          code: 'START-489',
          title: 'Legacy asset names',
          releaseDate: null,
          durationMinutes: null,
          studio: null,
          publisher: null,
          series: null,
          cardImageAssetId: 'asset000001',
          detailImageAssetId: 'asset000002',
          createdAt: null,
          modifiedAt: null,
        ),
      ],
      relations: const [],
      assets: const [
        DataTransferAsset(
          id: 'asset000001',
          path: 'assets/asset000001.jpg',
          size: 3,
          sha256: checksum,
        ),
        DataTransferAsset(
          id: 'asset000002',
          path: 'assets/asset000002.jpg',
          size: 3,
          sha256: checksum,
        ),
      ],
    );
    final archive = Archive()
      ..addFile(
        ArchiveFile.bytes('manifest.json', utf8.encode(manifest.encode())),
      )
      ..addFile(ArchiveFile.bytes('assets/asset000001.jpg', payload))
      ..addFile(ArchiveFile.bytes('assets/asset000002.jpg', payload));

    final result = await DataTransferService(
      db: target,
    ).importArchive(bytes: Uint8List.fromList(ZipEncoder().encode(archive)));

    expect(result.succeeded, isTrue, reason: result.error?.toString());
    final imported = (await target.database).query(
      'works',
      columns: const ['card_image_path', 'detail_image_path'],
      where: 'code = ?',
      whereArgs: ['START-489'],
    );
    final work = (await imported).single;
    expect(
      path.basename(work['card_image_path'] as String),
      'start00489ps.jpg',
    );
    expect(
      path.basename(work['detail_image_path'] as String),
      'start00489pl.jpg',
    );
  });

  test('tracking inbox, ignores, and paused batch round-trip without '
      'resurrecting dismissed works', () async {
    await source.addActress(name: 'Tracking Actor');
    final sourceDb = await source.database;
    final actressId = (await sourceDb.query('actresses')).single['id'] as int;
    await source.addActress(name: 'Other Actor');
    final otherId =
        (await sourceDb.query(
              'actresses',
              where: 'name = ?',
              whereArgs: ['Other Actor'],
            )).single['id']
            as int;
    final newWorkId = await source.upsertActressWork(
      actressId: actressId,
      work: const Work(code: 'NEW-001', title: 'New Work'),
    );
    final dismissedWorkId = await source.upsertActressWork(
      actressId: actressId,
      work: const Work(code: 'OLD-001', title: 'Dismissed Work'),
    );
    final now = DateTime.utc(2026, 12, 27, 12);
    await sourceDb.insert('new_work_inbox', {
      'actress_id': actressId,
      'work_id': newWorkId,
      'code': 'NEW-001',
      'batch_id': 'batch-source',
      'discovered_at': now.toIso8601String(),
      'seen_at': null,
    });
    // Stale inbox row for a dismissed work must not come back on restore.
    await sourceDb.insert('new_work_inbox', {
      'actress_id': actressId,
      'work_id': dismissedWorkId,
      'code': 'OLD-001',
      'batch_id': 'batch-source',
      'discovered_at': now.toIso8601String(),
      'seen_at': null,
    });
    await sourceDb.insert('new_work_ignores', {
      'actress_id': actressId,
      'code': 'OLD-001',
      'created_at': now.toIso8601String(),
    });
    await source.updateActressTrackingEnabled(
      actressId: otherId,
      enabled: false,
    );
    final repository = NewWorkTrackingRepository(db: source);
    final created = await repository.createBatch(
      [(actressId: actressId, actressName: 'Tracking Actor')],
      excludedCount: 1,
    );
    await repository.updateItem(
      created.items
          .firstWhere((item) => item.actressId == actressId)
          .copyWith(state: TrackingItemState.completed, foundCount: 1),
    );
    await repository.updateBatch(
      created.copyWith(state: TrackingBatchState.paused, foundCount: 1),
    );

    final exported = await DataTransferService(db: source).buildExport();
    final manifestJson =
        jsonDecode(
              utf8.decode(
                ZipDecoder()
                        .decodeBytes(exported.bytes)
                        .files
                        .firstWhere((file) => file.name == 'manifest.json')
                        .content
                    as List<int>,
              ),
            )
            as Map<String, Object?>;
    expect(manifestJson['version'], DataTransferLimits.version);
    expect(manifestJson['tracking'], isNotNull);

    final result = await DataTransferService(
      db: target,
    ).importArchive(bytes: exported.bytes);
    expect(result.succeeded, isTrue, reason: result.error?.toString());

    final targetRepository = NewWorkTrackingRepository(db: target);
    final inbox = await targetRepository.listInbox();
    expect(inbox.map((entry) => entry.code), ['NEW-001']);
    expect(await targetRepository.unseenCount(), 1);
    final targetActressId =
        (await target.getAllActresses()).firstWhere(
              (row) => row['name'] == 'Tracking Actor',
            )['id']
            as int;
    expect(
      await targetRepository.knownCodeKeys(targetActressId),
      containsAll(['NEW-001', 'OLD-001']),
    );
    final batch = await targetRepository.latestBatch();
    expect(batch, isNotNull);
    expect(batch!.state, TrackingBatchState.paused);
    expect(batch.totalCount, 1);
    expect(batch.excludedCount, 1);
    expect(batch.settledCount, 1);
    expect(batch.percent, 100);
    final targetRows = await target.getAllActresses();
    expect(
      targetRows.firstWhere(
        (row) => row['name'] == 'Tracking Actor',
      )['tracking_enabled'],
      1,
    );
    expect(
      targetRows.firstWhere(
        (row) => row['name'] == 'Other Actor',
      )['tracking_enabled'],
      0,
    );
    expect(batch.foundCount, 1);
    expect(
      batch.items.map((item) => item.state),
      [TrackingItemState.completed],
    );
  });

  test('old backup without tracking data imports as empty', () async {
    final manifest = DataTransferManifest(
      exportedAt: '2026-01-01T00:00:00.000Z',
      actresses: const [
        DataTransferActress(
          id: 'a000001',
          name: 'Legacy Actor',
          avatarAssetId: null,
          birthDate: null,
          mainType: null,
          tags: null,
          memo: null,
          height: null,
          weight: null,
          bwh: null,
          cup: null,
          aliases: [],
        ),
      ],
      works: const [],
      relations: const [],
      assets: const [],
    );
    final encoded = jsonDecode(manifest.encode()) as Map<String, Object?>;
    expect(encoded['version'], DataTransferLimits.baseVersion);
    expect(encoded.containsKey('tracking'), isFalse);
    final archive = Archive()
      ..addFile(
        ArchiveFile.bytes('manifest.json', utf8.encode(manifest.encode())),
      );

    final result = await DataTransferService(
      db: target,
    ).importArchive(bytes: Uint8List.fromList(ZipEncoder().encode(archive)));

    expect(result.succeeded, isTrue, reason: result.error?.toString());
    final repository = NewWorkTrackingRepository(db: target);
    expect(await repository.listInbox(), isEmpty);
    expect(await repository.latestBatch(), isNull);
    expect((await target.getAllActresses()).single['name'], 'Legacy Actor');
    // Old backups have no sync flag: imports as enabled.
    expect(
      (await target.getAllActresses()).single['tracking_enabled'],
      1,
    );
  });
}
