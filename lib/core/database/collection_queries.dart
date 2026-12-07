part of '../database.dart';

extension _CollectionQueries on AppDatabase {
  Future<List<Map<String, Object?>>> _queryActresses({
    String searchKeyword = '',
    String filterType = '全部',
    String sortBy = '新增時間 (新到舊)',
  }) async {
    final db = await database;
    final whereClauses = <String>['1=1'];
    final params = <Object?>[];

    if (searchKeyword.isNotEmpty) {
      whereClauses.add('name LIKE ?');
      params.add('%$searchKeyword%');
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
      SELECT id, name, img_path, main_type,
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
            'rating_face': row['rating_face'],
            'rating_chest': row['rating_chest'],
            'rating_body': row['rating_body'],
            'rating_charm': row['rating_charm'],
            'rating_average': row['rating_average'],
          },
        )
        .toList();
  }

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
  Future<List<Map<String, Object?>>> _queryWorksForActress(
    int actressId,
  ) async {
    final db = await database;
    return db.rawQuery(
      '''
      SELECT ${AppDatabase._workColumns.map((column) => 'w.$column').join(', ')}
      FROM works w
      INNER JOIN actress_works aw ON aw.work_id = w.id
      WHERE aw.actress_id = ?
      ORDER BY w.release_date IS NULL, w.release_date DESC, w.id DESC
      ''',
      [actressId],
    );
  }
}
