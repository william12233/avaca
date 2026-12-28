part of '../database.dart';

/// Actress queries and writes for [AppDatabase], split out of
/// database.dart by responsibility. Behavior is unchanged; the
/// abstract members below are provided by [AppDatabase] itself or
/// by the sibling mixins it is composed with.
mixin _ActressQueries {
  Future<Database> get database;
  String get imgDir;
  Future<T> runManagedImageLifecycle<T>(Future<T> Function() operation);
  Future<List<Map<String, Object?>>> _queryActresses({
    String searchKeyword = '',
    String filterType = '全部',
    String sortBy = '新增時間 (新到舊)',
  });
  Future<List<Map<String, Object?>>> getWorksForActress(int actressId);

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
}
