part of '../database.dart';

/// Work queries and upserts for [AppDatabase], split out of
/// database.dart by responsibility. Behavior is unchanged; the
/// abstract members below are provided by [AppDatabase] itself or
/// by the sibling mixins it is composed with.
mixin _WorkQueries {
  Future<Database> get database;
  String get imgDir;
  Future<T> runManagedImageLifecycle<T>(Future<T> Function() operation);
  Future<Map<String, Object?>?> _queryRandomWork({required bool storedOnly});
  Future<List<Map<String, Object?>>> _queryWorksForActress(int actressId);
  Future<GlobalSearchResults> _searchCollection(
    String query, {
    required int limitPerSection,
  });
  Future<ManagedFileCleanupReport> _flushPendingFileDeletions(
    Database db, {
    // ignore: unused_element_parameter -- mirrors sibling mixin signature
    List<_FileDeletionCandidate> validatedCandidates,
  });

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

  /// Applies [patch] to every work in [workIds] in one transaction.
  /// Only fields the patch marks as changed are written; each work
  /// keeps its own value for untouched fields. Returns how many works
  /// were updated.
  Future<int> updateWorksStorageBatch({
    required List<int> workIds,
    required WorkStoragePatch patch,
  }) async {
    if ((patch.qualityChanged &&
            patch.quality != null &&
            !WorkStorageRecord.qualities.contains(patch.quality)) ||
        (patch.frameRateChanged &&
            patch.frameRate != null &&
            !WorkStorageRecord.frameRates.contains(patch.frameRate))) {
      throw ArgumentError('Unsupported work storage settings.');
    }
    final ids = workIds.toSet().toList(growable: false);
    if (ids.isEmpty || patch.isEmpty) return 0;
    final db = await database;
    return db.transaction((transaction) async {
      var updated = 0;
      final now = DateTime.now().toUtc().toIso8601String();
      for (var start = 0; start < ids.length; start += _sqliteBindBatchSize) {
        final chunk = ids.sublist(
          start,
          start + _sqliteBindBatchSize > ids.length
              ? ids.length
              : start + _sqliteBindBatchSize,
        );
        final placeholders = List.filled(chunk.length, '?').join(', ');
        final rows = await transaction.query(
          'works',
          columns: _workColumns,
          where: 'id IN ($placeholders)',
          whereArgs: chunk,
        );
        for (final row in rows) {
          final record = patch.applyTo(WorkStorageRecord.fromDatabase(row));
          updated += await transaction.update(
            'works',
            {...record.toDatabaseMap(), 'modified_at': now},
            where: 'id = ?',
            whereArgs: [row['id']],
          );
        }
      }
      return updated;
    });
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
}
