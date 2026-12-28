import 'package:sqflite/sqflite.dart';

import '../core/database.dart';
import '../models/data_health.dart';

class DataHealthService {
  DataHealthService({required this.db});

  final AppDatabase db;

  Future<DataHealthSnapshot> load() async {
    final database = await db.database;
    final warnings = <String>[];

    void warn(String key) {
      if (!warnings.contains(key)) warnings.add(key);
    }

    Future<T> safe<T>(
      String warningKey,
      T fallback,
      Future<T> Function() operation,
    ) async {
      try {
        return await operation();
      } on Object {
        warn(warningKey);
        return fallback;
      }
    }

    final actressCount = await safe(
      'actresses',
      0,
      () => _count(database, 'actresses'),
    );
    final workCount = await safe('works', 0, () => _count(database, 'works'));
    final storedWorkCount = await safe(
      'storedWorks',
      0,
      () => _count(database, 'works', where: 'is_stored = 1'),
    );
    // Drill-down counts come from the same listing code so the tile
    // number always equals the list length.
    final pendingDeletionCount = await safe(
      'pendingDeletions',
      0,
      () async =>
          (await listIssues(DataHealthIssueKind.pendingDeletions)).length,
    );
    final missingReleaseDateCount = await safe(
      'metadata',
      0,
      () => _missing(database, 'release_date'),
    );
    final missingStudioCount = await safe(
      'metadata',
      0,
      () => _missing(database, 'studio'),
    );
    final missingPublisherCount = await safe(
      'metadata',
      0,
      () => _missing(database, 'publisher'),
    );
    final missingSeriesCount = await safe(
      'metadata',
      0,
      () => _missing(database, 'series'),
    );
    final metadataWorkCount = await safe(
      'metadata',
      0,
      () async => (await listIssues(DataHealthIssueKind.metadata)).length,
    );
    final missingCardImageCount = await safe(
      'images',
      0,
      () => _missingImageReferences(database, 'card_image_path'),
    );
    final missingDetailImageCount = await safe(
      'images',
      0,
      () => _missingImageReferences(database, 'detail_image_path'),
    );
    final missingImageWorkCount = await safe(
      'images',
      0,
      () async => (await listIssues(DataHealthIssueKind.missingImages)).length,
    );
    final missingProvenanceCount = await safe(
      'provenance',
      0,
      () async =>
          (await listIssues(DataHealthIssueKind.missingProvenance)).length,
    );
    final jobCounts = await safe('jobStates', const <String, int>{}, () async {
      final rows = await database.rawQuery(
        'SELECT state, COUNT(*) AS count FROM scrape_jobs GROUP BY state ORDER BY state',
      );
      return _countsBy(rows, 'state');
    });
    final sourceErrorCounts = await safe(
      'sourceErrors',
      const <String, int>{},
      () async {
        final rows = await database.rawQuery('''
          SELECT COALESCE(source, 'unknown') AS source, COUNT(*) AS count
          FROM scrape_job_events
          WHERE severity IN ('warning', 'error')
            AND created_at >= datetime('now', '-7 day')
          GROUP BY source
          ORDER BY count DESC, source ASC
        ''');
        return _countsBy(rows, 'source');
      },
    );
    return DataHealthSnapshot(
      generatedAt: DateTime.now().toUtc(),
      actressCount: actressCount,
      workCount: workCount,
      storedWorkCount: storedWorkCount,
      notStoredWorkCount: (workCount - storedWorkCount).clamp(0, workCount),
      missingReleaseDateCount: missingReleaseDateCount,
      missingStudioCount: missingStudioCount,
      missingPublisherCount: missingPublisherCount,
      missingSeriesCount: missingSeriesCount,
      missingCardImageCount: missingCardImageCount,
      missingDetailImageCount: missingDetailImageCount,
      metadataWorkCount: metadataWorkCount,
      missingImageWorkCount: missingImageWorkCount,
      missingProvenanceCount: missingProvenanceCount,
      pendingDeletionCount: pendingDeletionCount,
      jobCounts: Map.unmodifiable(jobCounts),
      sourceErrorCounts: Map.unmodifiable(sourceErrorCounts),
      warnings: List.unmodifiable(warnings),
    );
  }

  /// Lists the rows behind a health tile/metric. The same predicates
  /// back the counts in [load], so counts equal list lengths.
  Future<List<DataHealthIssueItem>> listIssues(DataHealthIssueKind kind) async {
    final database = await db.database;
    switch (kind) {
      case DataHealthIssueKind.actresses:
        final rows = await database.rawQuery('''
          SELECT a.id, a.name, COUNT(aw.work_id) AS work_count
          FROM actresses a
          LEFT JOIN actress_works aw ON aw.actress_id = a.id
          GROUP BY a.id, a.name
          ORDER BY a.name COLLATE NOCASE, a.id
        ''');
        return [
          for (final row in rows)
            DataHealthIssueItem(
              actressId: _number(row['id']),
              title: row['name']?.toString() ?? '',
              workCount: _number(row['work_count']),
            ),
        ];
      case DataHealthIssueKind.pendingDeletions:
        final rows = await database.query(
          'pending_file_deletions',
          columns: ['path'],
          orderBy: 'path',
        );
        return [
          for (final row in rows)
            DataHealthIssueItem(path: row['path']?.toString() ?? ''),
        ];
      case DataHealthIssueKind.works:
      case DataHealthIssueKind.storedWorks:
      case DataHealthIssueKind.notStoredWorks:
      case DataHealthIssueKind.metadata:
      case DataHealthIssueKind.missingImages:
      case DataHealthIssueKind.missingProvenance:
        final works = await _worksWithActresses(database);
        final items = <DataHealthIssueItem>[];
        for (final work in works) {
          final item = await _issueItem(kind, work);
          if (item != null) items.add(item);
        }
        return items;
    }
  }

  Future<DataHealthIssueItem?> _issueItem(
    DataHealthIssueKind kind,
    _WorkRow work,
  ) async {
    final missing = <DataHealthMissingField>[];
    switch (kind) {
      case DataHealthIssueKind.works:
        break;
      case DataHealthIssueKind.storedWorks:
        if (!work.isStored) return null;
      case DataHealthIssueKind.notStoredWorks:
        if (work.isStored) return null;
      case DataHealthIssueKind.metadata:
        if (_isBlank(work.releaseDate)) {
          missing.add(DataHealthMissingField.releaseDate);
        }
        if (_isBlank(work.studio)) missing.add(DataHealthMissingField.studio);
        if (_isBlank(work.publisher)) {
          missing.add(DataHealthMissingField.publisher);
        }
        if (_isBlank(work.series)) missing.add(DataHealthMissingField.series);
        if (missing.isEmpty) return null;
      case DataHealthIssueKind.missingImages:
        if (await _imageMissing(work.cardImagePath)) {
          missing.add(DataHealthMissingField.cardImage);
        }
        if (await _imageMissing(work.detailImagePath)) {
          missing.add(DataHealthMissingField.detailImage);
        }
        if (missing.isEmpty) return null;
      case DataHealthIssueKind.missingProvenance:
        if (work.hasProvenance) return null;
        missing.add(DataHealthMissingField.provenance);
      case DataHealthIssueKind.actresses:
      case DataHealthIssueKind.pendingDeletions:
        return null;
    }
    return DataHealthIssueItem(
      workId: work.id,
      actressId: work.actressIds.firstOrNull,
      actressIds: work.actressIds,
      actressName: work.actressNames.isEmpty
          ? null
          : work.actressNames.join('、'),
      code: work.code,
      title: work.title,
      missingFields: missing,
    );
  }

  Future<List<_WorkRow>> _worksWithActresses(DatabaseExecutor database) async {
    final rows = await database.rawQuery('''
      SELECT w.id, w.code, w.title, w.release_date, w.studio, w.publisher,
             w.series, w.card_image_path, w.detail_image_path, w.is_stored,
             EXISTS (
               SELECT 1 FROM work_field_provenance p WHERE p.work_id = w.id
             ) AS has_provenance,
             a.id AS actress_id, a.name AS actress_name
      FROM works w
      LEFT JOIN actress_works aw ON aw.work_id = w.id
      LEFT JOIN actresses a ON a.id = aw.actress_id
      ORDER BY w.code COLLATE NOCASE, w.id, a.name COLLATE NOCASE, a.id
    ''');
    final works = <int, _WorkRow>{};
    for (final row in rows) {
      final id = _number(row['id']);
      final work = works.putIfAbsent(
        id,
        () => _WorkRow(
          id: id,
          code: row['code']?.toString() ?? '',
          title: row['title']?.toString() ?? '',
          releaseDate: row['release_date']?.toString(),
          studio: row['studio']?.toString(),
          publisher: row['publisher']?.toString(),
          series: row['series']?.toString(),
          cardImagePath: row['card_image_path']?.toString(),
          detailImagePath: row['detail_image_path']?.toString(),
          isStored: _number(row['is_stored']) == 1,
          hasProvenance: _number(row['has_provenance']) == 1,
        ),
      );
      final actressId = row['actress_id'];
      if (actressId != null) {
        work.actressIds.add(_number(actressId));
        final name = row['actress_name']?.toString() ?? '';
        if (name.isNotEmpty) work.actressNames.add(name);
      }
    }
    return works.values.toList(growable: false);
  }

  Future<bool> _imageMissing(String? storedPath) async {
    final path = storedPath?.trim() ?? '';
    try {
      return path.isEmpty ||
          await db.resolveManagedImageForTransfer(path) == null;
    } on Object {
      return true;
    }
  }

  Map<String, int> _countsBy(List<Map<String, Object?>> rows, String key) {
    final counts = <String, int>{};
    for (final row in rows) {
      counts[row[key]?.toString() ?? 'unknown'] = _number(row['count']);
    }
    return counts;
  }

  Future<int> _count(
    DatabaseExecutor database,
    String table, {
    String? where,
  }) async {
    final rows = await database.rawQuery(
      'SELECT COUNT(*) AS count FROM $table${where == null ? '' : ' WHERE $where'}',
    );
    return _number(rows.firstOrNull?['count']);
  }

  Future<int> _missing(DatabaseExecutor database, String column) => _count(
    database,
    'works',
    where: '$column IS NULL OR TRIM(CAST($column AS TEXT)) = \'\'',
  );

  Future<int> _missingImageReferences(
    DatabaseExecutor database,
    String column,
  ) async {
    final rows = await database.query('works', columns: [column]);
    var missing = 0;
    for (final row in rows) {
      if (await _imageMissing(row[column]?.toString())) missing++;
    }
    return missing;
  }
}

bool _isBlank(String? value) => value == null || value.trim().isEmpty;

class _WorkRow {
  _WorkRow({
    required this.id,
    required this.code,
    required this.title,
    required this.releaseDate,
    required this.studio,
    required this.publisher,
    required this.series,
    required this.cardImagePath,
    required this.detailImagePath,
    required this.isStored,
    required this.hasProvenance,
  });

  final int id;
  final String code;
  final String title;
  final String? releaseDate;
  final String? studio;
  final String? publisher;
  final String? series;
  final String? cardImagePath;
  final String? detailImagePath;
  final bool isStored;
  final bool hasProvenance;
  final List<int> actressIds = [];
  final List<String> actressNames = [];
}

int _number(Object? value) =>
    value is num ? value.toInt() : int.tryParse('$value') ?? 0;
