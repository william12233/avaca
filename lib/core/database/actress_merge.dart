part of '../database.dart';

extension ActressMergeQueries on AppDatabase {
  static String _normalizeActressName(String value) =>
      value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  static List<String> _splitCsvTokens(Object? value) {
    final tokens = <String>[];
    final seen = <String>{};
    for (final raw in (value?.toString() ?? '').split(',')) {
      final token = raw.trim();
      if (token.isNotEmpty && seen.add(token.toLowerCase())) {
        tokens.add(token);
      }
    }
    return tokens;
  }

  Future<List<ActressCardSummary>> listActressCardSummaries() async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT a.id, a.name, a.img_path, a.tracking_enabled,
             (SELECT COUNT(*) FROM actress_works aw
              WHERE aw.actress_id = a.id) AS work_count
      FROM actresses a
      ORDER BY a.name COLLATE NOCASE ASC
    ''');
    final aliasRows = await db.query(
      'actress_aliases',
      columns: ['actress_id', 'alias'],
      orderBy: 'alias COLLATE NOCASE ASC',
    );
    final aliasesByActress = <int, List<String>>{};
    for (final row in aliasRows) {
      final actressId = row['actress_id'];
      final alias = row['alias']?.toString().trim() ?? '';
      if (actressId is int && alias.isNotEmpty) {
        aliasesByActress.putIfAbsent(actressId, () => []).add(alias);
      }
    }
    return [
      for (final row in rows)
        ActressCardSummary(
          id: row['id'] as int,
          name: row['name']?.toString() ?? '',
          imgPath: row['img_path']?.toString() ?? '',
          workCount: (row['work_count'] as num?)?.toInt() ?? 0,
          aliases: aliasesByActress[row['id']] ?? const [],
          trackingEnabled: row['tracking_enabled'] is num
              ? (row['tracking_enabled'] as num) != 0
              : true,
        ),
    ];
  }

  /// Finds card pairs that may be the same person. Reasons: same name
  /// (ignoring case/spacing), one card's name matching the other's
  /// alias, a shared alias, or heavily overlapping works. Shared works
  /// alone only count when at least two works overlap and they make up
  /// at least 60% of the smaller card, because different performers
  /// legitimately co-star in the same works.
  Future<List<DuplicateActressCandidate>>
  findDuplicateActressCandidates() async {
    final db = await database;
    final cards = await listActressCardSummaries();
    if (cards.length < 2) return const [];
    final workRows = await db.query(
      'actress_works',
      columns: ['actress_id', 'work_id'],
    );
    final worksByActress = <int, Set<int>>{};
    for (final row in workRows) {
      final actressId = row['actress_id'];
      final workId = row['work_id'];
      if (actressId is int && workId is int) {
        worksByActress.putIfAbsent(actressId, () => {}).add(workId);
      }
    }

    final candidates = <DuplicateActressCandidate>[];
    for (var i = 0; i < cards.length; i++) {
      for (var j = i + 1; j < cards.length; j++) {
        final a = cards[i];
        final b = cards[j];
        final reasons = <DuplicateActressReason>{};
        final aName = _normalizeActressName(a.name);
        final bName = _normalizeActressName(b.name);
        final aAliases = a.aliases.map(_normalizeActressName).toSet();
        final bAliases = b.aliases.map(_normalizeActressName).toSet();
        if (aName.isNotEmpty && aName == bName) {
          reasons.add(DuplicateActressReason.sameName);
        }
        if ((aName.isNotEmpty && bAliases.contains(aName)) ||
            (bName.isNotEmpty && aAliases.contains(bName))) {
          reasons.add(DuplicateActressReason.nameMatchesAlias);
        }
        if (aAliases.intersection(bAliases).isNotEmpty) {
          reasons.add(DuplicateActressReason.sameAlias);
        }
        final aWorks = worksByActress[a.id] ?? const <int>{};
        final bWorks = worksByActress[b.id] ?? const <int>{};
        final shared = aWorks.intersection(bWorks).length;
        final smaller = min(aWorks.length, bWorks.length);
        if (shared >= 2 && smaller > 0 && shared / smaller >= 0.6) {
          reasons.add(DuplicateActressReason.sharedWorks);
        }
        if (reasons.isNotEmpty) {
          candidates.add(
            DuplicateActressCandidate(
              first: a,
              second: b,
              reasons: reasons,
              sharedWorkCount: shared,
            ),
          );
        }
      }
    }
    candidates.sort((left, right) {
      final byShared = right.sharedWorkCount.compareTo(left.sharedWorkCount);
      if (byShared != 0) return byShared;
      return left.first.name.compareTo(right.first.name);
    });
    return candidates;
  }

  /// Merges [secondaryId] into [primaryId] in one transaction and
  /// deletes the secondary card only after everything carried over.
  ///
  /// No-loss rules: works/tags/aliases are unioned (the secondary name
  /// becomes an alias), ratings and bio fields keep the primary's
  /// non-empty values and fill blanks from the secondary, memos are
  /// concatenated when both exist, the avatar keeps the primary's (or
  /// adopts the secondary's when the primary has none), and the
  /// new-work check switch keeps the primary's setting. Inbox entries,
  /// ignores, seen-work records, tracking batch items, catalog
  /// profiles and finished scrape jobs move to the survivor. A merge
  /// is refused while either card has an active scrape job.
  Future<ActressMergeReport> mergeActresses({
    required int primaryId,
    required int secondaryId,
  }) async {
    if (primaryId == secondaryId) {
      throw ArgumentError('Cannot merge an actress into herself.');
    }
    final db = await database;
    return db.transaction((txn) async {
      Future<Map<String, Object?>?> loadActress(int id) async {
        final rows = await txn.query(
          'actresses',
          where: 'id = ?',
          whereArgs: [id],
          limit: 1,
        );
        return rows.isEmpty ? null : rows.first;
      }

      final primary = await loadActress(primaryId);
      final secondary = await loadActress(secondaryId);
      if (primary == null || secondary == null) {
        throw StateError('Actress to merge was not found.');
      }
      final activeJobs = await txn.rawQuery(
        '''
        SELECT COUNT(*) AS c FROM scrape_jobs
        WHERE actress_id IN (?, ?)
          AND state IN ('queued', 'running', 'paused',
                        'waiting_for_verification')
        ''',
        [primaryId, secondaryId],
      );
      if (((activeJobs.first['c'] as num?)?.toInt() ?? 0) > 0) {
        throw const ActressMergeActiveJobException();
      }

      String text(Map<String, Object?> row, String key) =>
          row[key]?.toString().trim() ?? '';
      String preferPrimary(String key) {
        final value = text(primary, key);
        return value.isNotEmpty ? value : text(secondary, key);
      }

      final primaryMemo = text(primary, 'memo');
      final secondaryMemo = text(secondary, 'memo');
      final memo = primaryMemo.isEmpty
          ? secondaryMemo
          : (secondaryMemo.isEmpty || secondaryMemo == primaryMemo
                ? primaryMemo
                : '$primaryMemo\n$secondaryMemo');
      final mainTypes = _splitCsvTokens(
        '${text(primary, 'main_type')},${text(secondary, 'main_type')}',
      );
      final tags = _splitCsvTokens(
        '${text(primary, 'tags')},${text(secondary, 'tags')}',
      );
      Object? rating(String key) => primary[key] ?? secondary[key];

      final primaryWorkRows = await txn.query(
        'actress_works',
        columns: ['work_id'],
        where: 'actress_id = ?',
        whereArgs: [primaryId],
      );
      final primaryWorkIds = {
        for (final row in primaryWorkRows) row['work_id'] as int,
      };
      final secondaryWorkRows = await txn.query(
        'actress_works',
        columns: ['work_id'],
        where: 'actress_id = ?',
        whereArgs: [secondaryId],
      );
      final carriedOver = secondaryWorkRows
          .map((row) => row['work_id'] as int)
          .where((id) => !primaryWorkIds.contains(id))
          .length;

      // Works union.
      await txn.rawInsert(
        '''
        INSERT OR IGNORE INTO actress_works (actress_id, work_id)
        SELECT ?, work_id FROM actress_works WHERE actress_id = ?
        ''',
        [primaryId, secondaryId],
      );
      await txn.delete(
        'actress_works',
        where: 'actress_id = ?',
        whereArgs: [secondaryId],
      );

      // Aliases union, plus the secondary name as an alias.
      final primaryName = text(primary, 'name');
      final secondaryName = text(secondary, 'name');
      await txn.rawInsert(
        '''
        INSERT OR IGNORE INTO actress_aliases (actress_id, alias)
        SELECT ?, alias FROM actress_aliases WHERE actress_id = ?
        ''',
        [primaryId, secondaryId],
      );
      if (secondaryName.isNotEmpty &&
          _normalizeActressName(secondaryName) !=
              _normalizeActressName(primaryName)) {
        await txn.insert('actress_aliases', {
          'actress_id': primaryId,
          'alias': secondaryName,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
      await txn.delete(
        'actress_aliases',
        where: 'actress_id = ?',
        whereArgs: [secondaryId],
      );
      // An alias identical to the survivor's own name is redundant.
      await txn.rawDelete(
        'DELETE FROM actress_aliases WHERE actress_id = ? '
        'AND alias = ? COLLATE NOCASE',
        [primaryId, primaryName],
      );

      // Catalog profiles: keep the primary's per source, move the rest.
      final primaryProfiles = await txn.query(
        'actress_catalog_profiles',
        columns: ['source'],
        where: 'actress_id = ?',
        whereArgs: [primaryId],
      );
      final primarySources = {
        for (final row in primaryProfiles) row['source']?.toString(),
      };
      final secondaryProfiles = await txn.query(
        'actress_catalog_profiles',
        where: 'actress_id = ?',
        whereArgs: [secondaryId],
      );
      for (final profile in secondaryProfiles) {
        if (primarySources.contains(profile['source']?.toString())) {
          await txn.delete(
            'actress_catalog_profiles',
            where: 'source = ? AND external_id = ?',
            whereArgs: [profile['source'], profile['external_id']],
          );
        } else {
          await txn.update(
            'actress_catalog_profiles',
            {'actress_id': primaryId},
            where: 'source = ? AND external_id = ?',
            whereArgs: [profile['source'], profile['external_id']],
          );
        }
      }

      // Finished scrape jobs move to the survivor (active ones refused
      // above, so the active-scope unique index cannot conflict).
      await txn.update(
        'scrape_jobs',
        {'actress_id': primaryId},
        where: 'actress_id = ?',
        whereArgs: [secondaryId],
      );

      // Tracking batch items: merge same-batch rows, move the rest.
      final secondaryItems = await txn.query(
        'tracking_batch_items',
        where: 'actress_id = ?',
        whereArgs: [secondaryId],
      );
      for (final item in secondaryItems) {
        final existing = await txn.query(
          'tracking_batch_items',
          columns: ['found_count'],
          where: 'batch_id = ? AND actress_id = ?',
          whereArgs: [item['batch_id'], primaryId],
          limit: 1,
        );
        if (existing.isEmpty) {
          await txn.update(
            'tracking_batch_items',
            {'actress_id': primaryId, 'actress_name_snapshot': primaryName},
            where: 'batch_id = ? AND actress_id = ?',
            whereArgs: [item['batch_id'], secondaryId],
          );
        } else {
          final found =
              ((existing.first['found_count'] as num?)?.toInt() ?? 0) +
              ((item['found_count'] as num?)?.toInt() ?? 0);
          await txn.update(
            'tracking_batch_items',
            {'found_count': found},
            where: 'batch_id = ? AND actress_id = ?',
            whereArgs: [item['batch_id'], primaryId],
          );
          await txn.delete(
            'tracking_batch_items',
            where: 'batch_id = ? AND actress_id = ?',
            whereArgs: [item['batch_id'], secondaryId],
          );
        }
      }

      // Inbox, ignores and seen-work records move without duplicates.
      await txn.rawInsert(
        '''
        INSERT OR IGNORE INTO new_work_inbox
          (actress_id, work_id, code, batch_id, discovered_at, seen_at)
        SELECT ?, work_id, code, batch_id, discovered_at, seen_at
        FROM new_work_inbox WHERE actress_id = ?
        ''',
        [primaryId, secondaryId],
      );
      await txn.delete(
        'new_work_inbox',
        where: 'actress_id = ?',
        whereArgs: [secondaryId],
      );
      await txn.rawInsert(
        '''
        INSERT OR IGNORE INTO new_work_ignores (actress_id, code, created_at)
        SELECT ?, code, created_at FROM new_work_ignores
        WHERE actress_id = ?
        ''',
        [primaryId, secondaryId],
      );
      await txn.delete(
        'new_work_ignores',
        where: 'actress_id = ?',
        whereArgs: [secondaryId],
      );
      await txn.rawInsert(
        '''
        INSERT OR IGNORE INTO tracking_seen_works
          (actress_id, code, outcome, settings_key, updated_at)
        SELECT ?, code, outcome, settings_key, updated_at
        FROM tracking_seen_works WHERE actress_id = ?
        ''',
        [primaryId, secondaryId],
      );
      await txn.delete(
        'tracking_seen_works',
        where: 'actress_id = ?',
        whereArgs: [secondaryId],
      );

      // Survivor fields. tracking_enabled intentionally keeps the
      // primary's value; the merge dialog notes when they differ.
      final primaryImg = text(primary, 'img_path');
      final secondaryImg = text(secondary, 'img_path');
      await txn.update(
        'actresses',
        {
          'img_path': primaryImg.isNotEmpty ? primaryImg : secondaryImg,
          'main_type': mainTypes.join(','),
          'tags': tags.join(','),
          'memo': memo,
          'height': preferPrimary('height'),
          'weight': preferPrimary('weight'),
          'bwh': preferPrimary('bwh'),
          'cup': preferPrimary('cup'),
          'birth_date': preferPrimary('birth_date').isEmpty
              ? null
              : preferPrimary('birth_date'),
          'rating_face': rating('rating_face'),
          'rating_chest': rating('rating_chest'),
          'rating_body': rating('rating_body'),
          'rating_charm': rating('rating_charm'),
          'modified_at': DateTime.now().toUtc().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [primaryId],
      );

      // The secondary avatar file is orphaned only when it was not
      // adopted; queue it for the existing managed-file cleanup.
      if (primaryImg.isNotEmpty &&
          secondaryImg.isNotEmpty &&
          secondaryImg != primaryImg) {
        await txn.insert('pending_file_deletions', {
          'path': secondaryImg,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }

      final deleted = await txn.delete(
        'actresses',
        where: 'id = ?',
        whereArgs: [secondaryId],
      );
      if (deleted != 1) {
        throw StateError('Actress $secondaryId disappeared during merge.');
      }

      final totalRows = await txn.rawQuery(
        'SELECT COUNT(*) AS c FROM actress_works WHERE actress_id = ?',
        [primaryId],
      );
      return ActressMergeReport(
        primaryId: primaryId,
        primaryName: primaryName,
        secondaryId: secondaryId,
        secondaryName: secondaryName,
        worksCarriedOver: carriedOver,
        totalWorks: (totalRows.first['c'] as num?)?.toInt() ?? 0,
      );
    });
  }
}
