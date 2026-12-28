part of '../database.dart';

/// Collection listing/search queries for [AppDatabase].
mixin _CollectionQueries {
  Future<Database> get database;

  // ignore: unused_element -- called via sibling mixin abstract declaration
  Future<List<Map<String, Object?>>> _queryActresses({
    String searchKeyword = '',
    String filterType = '全部',
    String sortBy = '新增時間 (新到舊)',
  }) async {
    final db = await database;
    final whereClauses = <String>['1=1'];
    final params = <Object?>[];

    if (searchKeyword.isNotEmpty) {
      whereClauses.add("name LIKE ? ESCAPE '\\'");
      params.add('%${_escapeLike(searchKeyword)}%');
    }

    if (filterType != '全部') {
      whereClauses.add('main_type LIKE ?');
      params.add('%$filterType%');
    }

    const ratingAverage = '''
      CASE
        WHEN rating_face IS NULL AND rating_chest IS NULL
          AND rating_body IS NULL AND rating_charm IS NULL THEN NULL
        ELSE (
          (COALESCE(rating_face, 0) + COALESCE(rating_chest, 0) +
           COALESCE(rating_body, 0) + COALESCE(rating_charm, 0)) * 1.0 /
          ((CASE WHEN rating_face IS NULL THEN 0 ELSE 1 END) +
           (CASE WHEN rating_chest IS NULL THEN 0 ELSE 1 END) +
           (CASE WHEN rating_body IS NULL THEN 0 ELSE 1 END) +
           (CASE WHEN rating_charm IS NULL THEN 0 ELSE 1 END))
        )
      END
    ''';
    final orderBy = switch (sortBy) {
      '新增時間 (新到舊)' => 'id DESC',
      '新增時間 (舊到新)' => 'id ASC',
      '修改時間 (新到舊)' => 'modified_at DESC, id DESC',
      '修改時間 (舊到新)' => 'modified_at ASC, id DESC',
      '年齡 (低到高)' => 'birth_date IS NULL, birth_date DESC, id DESC',
      '年齡 (高到低)' => 'birth_date IS NULL, birth_date ASC, id DESC',
      '名稱 (A-Z)' => 'name ASC',
      '名稱 (Z-A)' => 'name DESC',
      'rating_face_desc' =>
        'rating_face IS NULL ASC, rating_face DESC, name COLLATE NOCASE ASC, id ASC',
      'rating_chest_desc' =>
        'rating_chest IS NULL ASC, rating_chest DESC, name COLLATE NOCASE ASC, id ASC',
      'rating_body_desc' =>
        'rating_body IS NULL ASC, rating_body DESC, name COLLATE NOCASE ASC, id ASC',
      'rating_charm_desc' =>
        'rating_charm IS NULL ASC, rating_charm DESC, name COLLATE NOCASE ASC, id ASC',
      'rating_average_desc' =>
        '($ratingAverage) IS NULL ASC, ($ratingAverage) DESC, name COLLATE NOCASE ASC, id ASC',
      _ => 'id DESC',
    };

    final rows = await db.rawQuery('''
      SELECT id, name, img_path, main_type, tracking_enabled,
             rating_face, rating_chest, rating_body, rating_charm,
             $ratingAverage AS rating_average
      FROM actresses
      WHERE ${whereClauses.join(' AND ')}
      ORDER BY $orderBy
      ''', params);

    return rows
        .map(
          (row) => {
            'id': row['id'],
            'name': row['name'],
            'img_path': row['img_path'],
            'main_type': row['main_type'],
            'tracking_enabled': row['tracking_enabled'],
            'rating_face': row['rating_face'],
            'rating_chest': row['rating_chest'],
            'rating_body': row['rating_body'],
            'rating_charm': row['rating_charm'],
            'rating_average': row['rating_average'],
          },
        )
        .toList();
  }

  // ignore: unused_element -- called via sibling mixin abstract declaration
  Future<Map<String, Object?>?> _queryRandomWork({
    required bool storedOnly,
  }) async {
    final db = await database;
    final rows = await db.query(
      'works',
      columns: const ['code', 'title', 'card_image_path', 'detail_image_path'],
      where: storedOnly ? 'is_stored = 1' : null,
      orderBy: 'RANDOM()',
      limit: 1,
    );
    return rows.isEmpty ? null : rows.single;
  }

  // 取得指定女優的本機作品，最新發行日期優先。
  // ignore: unused_element -- called via sibling mixin abstract declaration
  Future<List<Map<String, Object?>>> _queryWorksForActress(
    int actressId,
  ) async {
    final db = await database;
    return db.rawQuery(
      '''
      SELECT ${_workColumns.map((column) => 'w.$column').join(', ')}
      FROM works w
      INNER JOIN actress_works aw ON aw.work_id = w.id
      WHERE aw.actress_id = ?
      ORDER BY w.release_date IS NULL, w.release_date DESC, w.id DESC
      ''',
      [actressId],
    );
  }

  static String _escapeLike(String value) => value
      .replaceAll(r'\', r'\\')
      .replaceAll('%', r'\%')
      .replaceAll('_', r'\_');

  // ignore: unused_element -- called via sibling mixin abstract declaration
  Future<GlobalSearchResults> _searchCollection(
    String query, {
    required int limitPerSection,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty || limitPerSection <= 0) {
      return GlobalSearchResults.empty;
    }
    final db = await database;
    final like = '%${_escapeLike(trimmed)}%';
    final prefix = '${_escapeLike(trimmed)}%';

    // --- Actresses: name, alias, tags. ---
    const aliasExists =
        'EXISTS (SELECT 1 FROM actress_aliases aa '
        'WHERE aa.actress_id = a.id AND aa.alias LIKE ? ESCAPE \'\\\')';
    const aliasExactExists =
        'EXISTS (SELECT 1 FROM actress_aliases aa '
        'WHERE aa.actress_id = a.id AND aa.alias = ? COLLATE NOCASE)';
    const actressWhere =
        "(a.name LIKE ? ESCAPE '\\' OR a.tags LIKE ? ESCAPE '\\' "
        'OR $aliasExists)';
    final actressCountRows = await db.rawQuery(
      'SELECT COUNT(*) AS total FROM actresses a WHERE $actressWhere',
      [like, like, like],
    );
    final actressRows = await db.rawQuery(
      '''
      SELECT a.id, a.name, a.img_path, a.tags,
        (SELECT aa.alias FROM actress_aliases aa
         WHERE aa.actress_id = a.id AND aa.alias LIKE ? ESCAPE '\\'
         ORDER BY (aa.alias = ? COLLATE NOCASE) DESC,
                  aa.alias COLLATE NOCASE ASC
         LIMIT 1) AS matched_alias
      FROM actresses a
      WHERE $actressWhere
      ORDER BY
        CASE
          WHEN a.name = ? COLLATE NOCASE THEN 0
          WHEN $aliasExactExists THEN 1
          WHEN a.name LIKE ? ESCAPE '\\' THEN 2
          WHEN $aliasExists THEN 3
          WHEN a.name LIKE ? ESCAPE '\\' THEN 4
          WHEN $aliasExists THEN 5
          ELSE 6
        END,
        a.name COLLATE NOCASE ASC, a.id ASC
      LIMIT ?
      ''',
      [
        like, trimmed, // matched_alias subquery
        like, like, like, // WHERE
        trimmed, trimmed, prefix, prefix, like, like, // relevance CASE
        limitPerSection,
      ],
    );
    final actresses = actressRows
        .map((row) {
          final name = row['name']?.toString() ?? '';
          final matchedAlias = row['matched_alias']?.toString();
          final nameMatched = name.toLowerCase().contains(
            trimmed.toLowerCase(),
          );
          return ActressSearchHit(
            id: row['id'] as int,
            name: name,
            imagePath: row['img_path']?.toString(),
            matchedAlias: matchedAlias,
            matchedTag: matchedAlias == null && !nameMatched
                ? _matchedTag(row['tags']?.toString(), trimmed)
                : null,
          );
        })
        .toList(growable: false);

    // --- Works: code, title, series, studio, publisher, performer. ---
    final canonicalQuery = canonicalizeWorkCode(trimmed);
    const canonicalCode =
        "replace(replace(replace(replace(replace(upper(w.code),"
        "' ',''),'-',''),'_',''),'.',''),'/','')";
    const performerLike =
        'EXISTS (SELECT 1 FROM work_performers wp '
        'WHERE wp.work_id = w.id AND wp.name LIKE ? ESCAPE \'\\\')';
    const linkedActressLike =
        'EXISTS (SELECT 1 FROM actress_works aw '
        'JOIN actresses a ON a.id = aw.actress_id '
        'WHERE aw.work_id = w.id AND a.name LIKE ? ESCAPE \'\\\')';
    const performerExact =
        'EXISTS (SELECT 1 FROM work_performers wp '
        'WHERE wp.work_id = w.id AND wp.name = ? COLLATE NOCASE)';
    const linkedActressExact =
        'EXISTS (SELECT 1 FROM actress_works aw '
        'JOIN actresses a ON a.id = aw.actress_id '
        'WHERE aw.work_id = w.id AND a.name = ? COLLATE NOCASE)';

    final workWhere = <String>[];
    final workWhereParams = <Object?>[];
    if (canonicalQuery.isNotEmpty) {
      workWhere.add("$canonicalCode LIKE ? ESCAPE '\\'");
      workWhereParams.add('%${_escapeLike(canonicalQuery)}%');
    }
    workWhere.addAll([
      "w.title LIKE ? ESCAPE '\\'",
      "w.series LIKE ? ESCAPE '\\'",
      "w.studio LIKE ? ESCAPE '\\'",
      "w.publisher LIKE ? ESCAPE '\\'",
      performerLike,
      linkedActressLike,
    ]);
    workWhereParams.addAll([like, like, like, like, like, like]);
    final workWhereSql = '(${workWhere.join(' OR ')})';

    final workCountRows = await db.rawQuery(
      'SELECT COUNT(*) AS total FROM works w WHERE $workWhereSql',
      workWhereParams,
    );

    final tiers = <String>[];
    final tierParams = <Object?>[];
    if (canonicalQuery.isNotEmpty) {
      tiers.add('WHEN $canonicalCode = ? THEN 0');
      tierParams.add(canonicalQuery);
      tiers.add("WHEN $canonicalCode LIKE ? ESCAPE '\\' THEN 1");
      tierParams.add('${_escapeLike(canonicalQuery)}%');
      tiers.add("WHEN $canonicalCode LIKE ? ESCAPE '\\' THEN 2");
      tierParams.add('%${_escapeLike(canonicalQuery)}%');
    }
    tiers.addAll([
      'WHEN w.title = ? COLLATE NOCASE THEN 3',
      "WHEN w.title LIKE ? ESCAPE '\\' THEN 4",
      "WHEN w.title LIKE ? ESCAPE '\\' THEN 5",
      'WHEN $performerExact OR $linkedActressExact THEN 6',
      'WHEN $performerLike OR $linkedActressLike THEN 7',
    ]);
    tierParams.addAll([trimmed, prefix, like, trimmed, trimmed, like, like]);

    final workRows = await db.rawQuery(
      '''
      SELECT w.id, w.code, w.title, w.release_date, w.is_stored,
        COALESCE(NULLIF(w.card_image_path, ''), w.detail_image_path)
          AS cover_image_path,
        COALESCE(
          (SELECT group_concat(name, char(31)) FROM (
             SELECT DISTINCT a2.name AS name
             FROM actress_works aw2
             JOIN actresses a2 ON a2.id = aw2.actress_id
             WHERE aw2.work_id = w.id
             ORDER BY a2.name COLLATE NOCASE ASC)),
          (SELECT group_concat(name, char(31)) FROM (
             SELECT DISTINCT wp2.name AS name
             FROM work_performers wp2
             WHERE wp2.work_id = w.id
             ORDER BY wp2.name COLLATE NOCASE ASC))
        ) AS actress_names
      FROM works w
      WHERE $workWhereSql
      ORDER BY
        CASE ${tiers.join(' ')} ELSE 8 END,
        w.release_date IS NULL ASC, w.release_date DESC,
        w.code COLLATE NOCASE ASC, w.id ASC
      LIMIT ?
      ''',
      [...workWhereParams, ...tierParams, limitPerSection],
    );
    final works = workRows
        .map((row) {
          final names = row['actress_names']?.toString();
          return WorkSearchHit(
            id: row['id'] as int,
            code: row['code']?.toString() ?? '',
            title: row['title']?.toString() ?? '',
            releaseDate: row['release_date']?.toString(),
            coverImagePath: row['cover_image_path']?.toString(),
            actressNames: names == null || names.isEmpty
                ? const []
                : names.split('\x1f'),
            isStored: (row['is_stored'] as num? ?? 0) != 0,
          );
        })
        .toList(growable: false);

    return GlobalSearchResults(
      actresses: actresses,
      actressCount: (actressCountRows.single['total'] as num).toInt(),
      works: works,
      workCount: (workCountRows.single['total'] as num).toInt(),
    );
  }

  static String? _matchedTag(String? tags, String query) {
    final value = tags?.trim() ?? '';
    if (value.isEmpty) return null;
    final needle = query.toLowerCase();
    for (final token in value.split(RegExp(r'[,，、;；/|]+'))) {
      final tag = token.trim();
      if (tag.isNotEmpty && tag.toLowerCase().contains(needle)) {
        return tag;
      }
    }
    return value.toLowerCase().contains(needle) ? value : null;
  }
}
