import 'dart:convert';

import 'catalog_identity.dart';
import 'new_work_tracking.dart';
import 'scrape_source_settings.dart';
import 'work_storage.dart';

/// The versioned, portable data contract shared by the exporter and importer.
class DataTransferLimits {
  const DataTransferLimits._();

  static const format = 'avaca-data';

  /// Latest manifest version (adds the tracking section).
  static const version = 5;

  /// Version that added catalog profiles / unidentified works.
  static const catalogVersion = 4;
  static const baseVersion = 3;
  static const supportedVersions = {1, 2, baseVersion, catalogVersion, version};
  static const maxArchiveBytes = 1 << 30;
  static const maxEntries = 10000;
  static const maxSingleEntryBytes = 128 << 20;
  static const maxManifestBytes = 16 << 20;
  static const maxTotalUncompressedBytes = 4 << 30;
  static const maxCompressionRatio = 200;
  static const maxActresses = 100000;
  static const maxWorks = 250000;
  static const maxRelations = 1000000;
  static const maxAliasesPerActress = 1000;
  static const maxStringBytes = 1 << 20;
}

class DataTransferManifest {
  const DataTransferManifest({
    required this.exportedAt,
    required this.actresses,
    required this.works,
    required this.relations,
    required this.assets,
    this.catalogProfiles = const [],
    this.unidentifiedWorkIds = const [],
    this.tracking,
  });

  final String exportedAt;
  final List<DataTransferActress> actresses;
  final List<DataTransferWork> works;
  final List<DataTransferRelation> relations;
  final List<DataTransferAsset> assets;
  final List<DataTransferCatalogProfile> catalogProfiles;
  final List<String> unidentifiedWorkIds;

  /// Manual new-work tracking state (inbox, ignores, latest batch).
  /// Null in backups written before tracking existed; those import with
  /// empty tracking state.
  final DataTransferTracking? tracking;

  Map<String, Object?> toJson() => {
    'format': DataTransferLimits.format,
    'version': tracking != null
        ? DataTransferLimits.version
        : catalogProfiles.isEmpty && unidentifiedWorkIds.isEmpty
        ? DataTransferLimits.baseVersion
        : DataTransferLimits.catalogVersion,
    'exportedAt': exportedAt,
    'actresses': actresses.map((item) => item.toJson()).toList(),
    'works': works.map((item) => item.toJson()).toList(),
    'relations': relations.map((item) => item.toJson()).toList(),
    'assets': assets.map((item) => item.toJson()).toList(),
    if (catalogProfiles.isNotEmpty)
      'catalogProfiles': catalogProfiles.map((item) => item.toJson()).toList(),
    if (unidentifiedWorkIds.isNotEmpty)
      'unidentifiedWorkIds': unidentifiedWorkIds,
    if (tracking != null) 'tracking': tracking!.toJson(),
  };

  String encode() => jsonEncode(toJson());

  factory DataTransferManifest.fromJson(Object? source) {
    final map = _asMap(source, 'manifest');
    final format = _requiredString(map, 'format');
    final version = _requiredInt(map, 'version');
    if (format != DataTransferLimits.format) {
      throw const FormatException('Unsupported data transfer format.');
    }
    if (!DataTransferLimits.supportedVersions.contains(version)) {
      throw FormatException('Unsupported data transfer version: $version.');
    }

    final exportedAt = _requiredString(map, 'exportedAt');
    final actresses = _list(map, 'actresses', DataTransferActress.fromJson);
    final works = _list(map, 'works', DataTransferWork.fromJson);
    final relations = _list(map, 'relations', DataTransferRelation.fromJson);
    final assets = _list(map, 'assets', DataTransferAsset.fromJson);
    final catalogProfiles = map.containsKey('catalogProfiles')
        ? _list(map, 'catalogProfiles', DataTransferCatalogProfile.fromJson)
        : const <DataTransferCatalogProfile>[];
    final tracking = map.containsKey('tracking')
        ? DataTransferTracking.fromJson(map['tracking'])
        : null;
    final unidentifiedWorkIds = map.containsKey('unidentifiedWorkIds')
        ? _list(map, 'unidentifiedWorkIds', (id) {
            if (id is! String || id.isEmpty) {
              throw const FormatException('Invalid unidentified work ID.');
            }
            return id;
          })
        : const <String>[];

    if (actresses.length > DataTransferLimits.maxActresses) {
      throw const FormatException('Too many actresses in archive.');
    }
    if (works.length > DataTransferLimits.maxWorks) {
      throw const FormatException('Too many works in archive.');
    }
    if (relations.length > DataTransferLimits.maxRelations) {
      throw const FormatException('Too many relations in archive.');
    }

    _ensureUnique(actresses.map((item) => item.id), 'actress id');
    _ensureUnique(works.map((item) => item.id), 'work id');
    _ensureUnique(assets.map((item) => item.id), 'asset id');
    _ensureUnique(works.map((item) => item.code.toLowerCase()), 'work code');
    _ensureUnique(
      relations.map((item) => '${item.actressId}\u0000${item.workId}'),
      'relation',
    );

    final actressIds = actresses.map((item) => item.id).toSet();
    final workIds = works.map((item) => item.id).toSet();
    final assetIds = assets.map((item) => item.id).toSet();
    _ensureUnique(
      catalogProfiles.map(
        (item) => '${item.source.storageValue}\u0000${item.externalId}',
      ),
      'catalog profile',
    );
    _ensureUnique(
      catalogProfiles.map(
        (item) => '${item.actressId}\u0000${item.source.storageValue}',
      ),
      'catalog profile per actress',
    );
    if (catalogProfiles.any((item) => !actressIds.contains(item.actressId))) {
      throw const FormatException(
        'A catalog profile points to an unknown actress.',
      );
    }
    _ensureUnique(unidentifiedWorkIds, 'unidentified work');
    final assignedWorkIds = relations
        .map((relation) => relation.workId)
        .toSet();
    if (unidentifiedWorkIds.any(
      (id) => !workIds.contains(id) || assignedWorkIds.contains(id),
    )) {
      throw const FormatException('An unidentified work reference is invalid.');
    }
    for (final relation in relations) {
      if (!actressIds.contains(relation.actressId) ||
          !workIds.contains(relation.workId)) {
        throw const FormatException('Relation points to an unknown record.');
      }
    }
    if (tracking != null) {
      _ensureUnique(
        tracking.inbox.map(
          (item) => '${item.actressId}\u0000${item.code.toLowerCase()}',
        ),
        'tracking inbox entry',
      );
      _ensureUnique(
        tracking.ignores.map(
          (item) => '${item.actressId}\u0000${item.code.toLowerCase()}',
        ),
        'tracking ignore',
      );
      _ensureUnique(
        tracking.batch?.items.map((item) => item.actressId) ?? const [],
        'tracking batch item',
      );
      final referenced = <String>{
        ...tracking.inbox.map((item) => item.actressId),
        ...tracking.ignores.map((item) => item.actressId),
        ...?tracking.batch?.items.map((item) => item.actressId),
      };
      if (referenced.any((id) => !actressIds.contains(id))) {
        throw const FormatException(
          'Tracking data points to an unknown actress.',
        );
      }
    }
    for (final actress in actresses) {
      if (actress.aliases.length > DataTransferLimits.maxAliasesPerActress) {
        throw const FormatException('Too many aliases for an actress.');
      }
      _ensureUnique(
        actress.aliases.map((alias) => alias.toLowerCase()),
        'actress alias',
      );
      if (actress.avatarAssetId != null &&
          !assetIds.contains(actress.avatarAssetId)) {
        throw const FormatException('Actress references an unknown asset.');
      }
    }
    for (final work in works) {
      for (final assetId in [work.cardImageAssetId, work.detailImageAssetId]) {
        if (assetId != null && !assetIds.contains(assetId)) {
          throw const FormatException('Work references an unknown asset.');
        }
      }
    }

    return DataTransferManifest(
      exportedAt: exportedAt,
      actresses: List.unmodifiable(actresses),
      works: List.unmodifiable(works),
      relations: List.unmodifiable(relations),
      assets: List.unmodifiable(assets),
      catalogProfiles: List.unmodifiable(catalogProfiles),
      unidentifiedWorkIds: List.unmodifiable(unidentifiedWorkIds),
      tracking: tracking,
    );
  }
}

class DataTransferCatalogProfile {
  const DataTransferCatalogProfile({
    required this.actressId,
    required this.source,
    required this.externalId,
    required this.name,
  });

  final String actressId;
  final ScrapeSourceId source;
  final String externalId;
  final String name;

  Map<String, Object?> toJson() => {
    'actressId': actressId,
    'source': source.storageValue,
    'externalId': externalId,
    'name': name,
  };

  factory DataTransferCatalogProfile.fromJson(Object? value) {
    final row = _asMap(value, 'catalog profile');
    final source = ScrapeSourceId.fromStorage(_requiredString(row, 'source'));
    final id = _requiredString(row, 'externalId');
    if (source == null || !CatalogPerformer.validId(source, id)) {
      throw const FormatException('Invalid catalog profile identity.');
    }
    return DataTransferCatalogProfile(
      actressId: _requiredString(row, 'actressId'),
      source: source,
      externalId: id,
      name: _requiredString(row, 'name'),
    );
  }
}

class DataTransferActress {
  const DataTransferActress({
    required this.id,
    required this.name,
    required this.avatarAssetId,
    required this.birthDate,
    required this.mainType,
    required this.tags,
    required this.memo,
    required this.height,
    required this.weight,
    required this.bwh,
    required this.cup,
    required this.aliases,
    this.faceRating,
    this.chestRating,
    this.bodyRating,
    this.charmRating,
    this.trackingEnabled = true,
  });

  final String id;
  final String name;
  final String? avatarAssetId;
  final String? birthDate;
  final String? mainType;
  final String? tags;
  final String? memo;
  final String? height;
  final String? weight;
  final String? bwh;
  final String? cup;
  final List<String> aliases;
  final int? faceRating;
  final int? chestRating;
  final int? bodyRating;
  final int? charmRating;

  /// Per-actress batch new-work check opt-out. Absent in older backups,
  /// which import as enabled.
  final bool trackingEnabled;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'avatarAssetId': avatarAssetId,
    'birthDate': birthDate,
    'mainType': mainType,
    'tags': tags,
    'memo': memo,
    'height': height,
    'weight': weight,
    'bwh': bwh,
    'cup': cup,
    'aliases': aliases,
    'faceRating': faceRating,
    'chestRating': chestRating,
    'bodyRating': bodyRating,
    'charmRating': charmRating,
    if (!trackingEnabled) 'trackingEnabled': false,
  };

  factory DataTransferActress.fromJson(Object? source) {
    final map = _asMap(source, 'actress');
    return DataTransferActress(
      id: _requiredString(map, 'id'),
      name: _requiredString(map, 'name'),
      avatarAssetId: _nullableString(map, 'avatarAssetId'),
      birthDate: _nullableString(map, 'birthDate'),
      mainType: _nullableString(map, 'mainType'),
      tags: _nullableString(map, 'tags'),
      memo: _nullableString(map, 'memo'),
      height: _nullableString(map, 'height'),
      weight: _nullableString(map, 'weight'),
      bwh: _nullableString(map, 'bwh'),
      cup: _nullableString(map, 'cup'),
      aliases: _stringList(map, 'aliases'),
      faceRating: _ratingInt(map, 'faceRating'),
      chestRating: _ratingInt(map, 'chestRating'),
      bodyRating: _ratingInt(map, 'bodyRating'),
      charmRating: _ratingInt(map, 'charmRating'),
      trackingEnabled: map['trackingEnabled'] != false,
    );
  }
}

class DataTransferWork {
  const DataTransferWork({
    required this.id,
    required this.code,
    required this.title,
    required this.releaseDate,
    required this.durationMinutes,
    required this.studio,
    required this.publisher,
    required this.series,
    required this.cardImageAssetId,
    required this.detailImageAssetId,
    required this.createdAt,
    required this.modifiedAt,
    this.storageOptions = const [],
    this.storageQuality,
    this.storageFrameRate,
    this.provenance = const [],
  });

  final String id;
  final String code;
  final String title;
  final String? releaseDate;
  final int? durationMinutes;
  final String? studio;
  final String? publisher;
  final String? series;
  final String? cardImageAssetId;
  final String? detailImageAssetId;
  final String? createdAt;
  final String? modifiedAt;
  final List<String> storageOptions;
  final String? storageQuality;
  final int? storageFrameRate;
  final List<DataTransferProvenance> provenance;

  Map<String, Object?> toJson() => {
    'id': id,
    'code': code,
    'title': title,
    'releaseDate': releaseDate,
    'durationMinutes': durationMinutes,
    'studio': studio,
    'publisher': publisher,
    'series': series,
    'cardImageAssetId': cardImageAssetId,
    'detailImageAssetId': detailImageAssetId,
    'createdAt': createdAt,
    'modifiedAt': modifiedAt,
    'storageOptions': storageOptions,
    'storageQuality': storageQuality,
    'storageFrameRate': storageFrameRate,
    'provenance': provenance
        .map((item) => item.toJson())
        .toList(growable: false),
  };

  factory DataTransferWork.fromJson(Object? source) {
    final map = _asMap(source, 'work');
    return DataTransferWork(
      id: _requiredString(map, 'id'),
      code: _requiredString(map, 'code'),
      title: _requiredString(map, 'title'),
      releaseDate: _nullableString(map, 'releaseDate'),
      durationMinutes: _nullableInt(map, 'durationMinutes'),
      studio: _nullableString(map, 'studio'),
      publisher: _nullableString(map, 'publisher'),
      series: _nullableString(map, 'series'),
      cardImageAssetId: _nullableString(map, 'cardImageAssetId'),
      detailImageAssetId: _nullableString(map, 'detailImageAssetId'),
      createdAt: _nullableString(map, 'createdAt'),
      modifiedAt: _nullableString(map, 'modifiedAt'),
      storageOptions: _storageOptions(map),
      storageQuality: _nullableString(map, 'storageQuality'),
      storageFrameRate: _nullableInt(map, 'storageFrameRate'),
      provenance: _optionalList(
        map,
        'provenance',
        DataTransferProvenance.fromJson,
      ),
    );
  }
}

List<String> _storageOptions(Map<String, Object?> map) {
  final options = _optionalStringList(map, 'storageOptions');
  final seen = <String>{};
  for (final value in options) {
    if (!seen.add(value)) {
      throw FormatException('Duplicate storage option: $value.');
    }
    if (WorkStorageOption.fromStorageValue(value) == null) {
      throw FormatException('Unsupported storage option: $value.');
    }
  }
  return options;
}

class DataTransferProvenance {
  const DataTransferProvenance({
    required this.field,
    required this.source,
    this.sourceUri,
    this.observedAt,
  });

  final String field;
  final String source;
  final String? sourceUri;
  final String? observedAt;

  Map<String, Object?> toJson() => {
    'field': field,
    'source': source,
    if (sourceUri != null) 'sourceUri': sourceUri,
    if (observedAt != null) 'observedAt': observedAt,
  };

  factory DataTransferProvenance.fromJson(Object? source) {
    final map = _asMap(source, 'provenance');
    final field = _requiredString(map, 'field');
    const allowed = {
      'title',
      'release_date',
      'duration_minutes',
      'studio',
      'publisher',
      'series',
    };
    if (!allowed.contains(field)) {
      throw FormatException('Unsupported provenance field: $field.');
    }
    return DataTransferProvenance(
      field: field,
      source: _requiredString(map, 'source'),
      sourceUri: _nullableString(map, 'sourceUri'),
      observedAt: _nullableString(map, 'observedAt'),
    );
  }
}

class DataTransferRelation {
  const DataTransferRelation({required this.actressId, required this.workId});

  final String actressId;
  final String workId;

  Map<String, Object?> toJson() => {'actressId': actressId, 'workId': workId};

  factory DataTransferRelation.fromJson(Object? source) {
    final map = _asMap(source, 'relation');
    return DataTransferRelation(
      actressId: _requiredString(map, 'actressId'),
      workId: _requiredString(map, 'workId'),
    );
  }
}

class DataTransferAsset {
  const DataTransferAsset({
    required this.id,
    required this.path,
    required this.size,
    required this.sha256,
  });

  final String id;
  final String path;
  final int size;
  final String sha256;

  Map<String, Object?> toJson() => {
    'id': id,
    'path': path,
    'size': size,
    'sha256': sha256,
  };

  factory DataTransferAsset.fromJson(Object? source) {
    final map = _asMap(source, 'asset');
    final size = _requiredInt(map, 'size');
    if (size < 0 || size > DataTransferLimits.maxSingleEntryBytes) {
      throw const FormatException('Asset size is outside supported limits.');
    }
    final sha256 = _requiredString(map, 'sha256').toLowerCase();
    if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(sha256)) {
      throw const FormatException('Asset SHA-256 is invalid.');
    }
    return DataTransferAsset(
      id: _requiredString(map, 'id'),
      path: _requiredString(map, 'path'),
      size: size,
      sha256: sha256,
    );
  }
}

/// Manual new-work tracking state carried by a backup: the inbox,
/// dismissed-work ignores, and the latest batch (without job ids or
/// baselines, which are session-local).
class DataTransferTracking {
  const DataTransferTracking({
    this.inbox = const [],
    this.ignores = const [],
    this.batch,
  });

  final List<DataTransferInboxEntry> inbox;
  final List<DataTransferIgnore> ignores;
  final DataTransferTrackingBatch? batch;

  bool get isEmpty => inbox.isEmpty && ignores.isEmpty && batch == null;

  Map<String, Object?> toJson() => {
    'inbox': inbox.map((item) => item.toJson()).toList(growable: false),
    'ignores': ignores.map((item) => item.toJson()).toList(growable: false),
    if (batch != null) 'batch': batch!.toJson(),
  };

  factory DataTransferTracking.fromJson(Object? source) {
    final map = _asMap(source, 'tracking');
    return DataTransferTracking(
      inbox: _optionalList(map, 'inbox', DataTransferInboxEntry.fromJson),
      ignores: _optionalList(map, 'ignores', DataTransferIgnore.fromJson),
      batch: map['batch'] == null
          ? null
          : DataTransferTrackingBatch.fromJson(map['batch']),
    );
  }
}

class DataTransferInboxEntry {
  const DataTransferInboxEntry({
    required this.actressId,
    required this.code,
    required this.discoveredAt,
    this.seenAt,
  });

  final String actressId;
  final String code;
  final String discoveredAt;
  final String? seenAt;

  Map<String, Object?> toJson() => {
    'actressId': actressId,
    'code': code,
    'discoveredAt': discoveredAt,
    if (seenAt != null) 'seenAt': seenAt,
  };

  factory DataTransferInboxEntry.fromJson(Object? source) {
    final map = _asMap(source, 'tracking inbox entry');
    return DataTransferInboxEntry(
      actressId: _requiredString(map, 'actressId'),
      code: _requiredString(map, 'code'),
      discoveredAt: _requiredString(map, 'discoveredAt'),
      seenAt: _nullableString(map, 'seenAt'),
    );
  }
}

class DataTransferIgnore {
  const DataTransferIgnore({
    required this.actressId,
    required this.code,
    required this.createdAt,
  });

  final String actressId;
  final String code;
  final String createdAt;

  Map<String, Object?> toJson() => {
    'actressId': actressId,
    'code': code,
    'createdAt': createdAt,
  };

  factory DataTransferIgnore.fromJson(Object? source) {
    final map = _asMap(source, 'tracking ignore');
    return DataTransferIgnore(
      actressId: _requiredString(map, 'actressId'),
      code: _requiredString(map, 'code'),
      createdAt: _requiredString(map, 'createdAt'),
    );
  }
}

class DataTransferTrackingBatch {
  const DataTransferTrackingBatch({
    required this.state,
    required this.totalCount,
    this.excludedCount = 0,
    required this.foundCount,
    required this.createdAt,
    this.startedAt,
    this.finishedAt,
    this.lastError,
    this.items = const [],
  });

  final TrackingBatchState state;
  final int totalCount;
  final int excludedCount;
  final int foundCount;
  final String createdAt;
  final String? startedAt;
  final String? finishedAt;
  final String? lastError;
  final List<DataTransferTrackingItem> items;

  Map<String, Object?> toJson() => {
    'state': state.storageValue,
    'totalCount': totalCount,
    if (excludedCount > 0) 'excludedCount': excludedCount,
    'foundCount': foundCount,
    'createdAt': createdAt,
    if (startedAt != null) 'startedAt': startedAt,
    if (finishedAt != null) 'finishedAt': finishedAt,
    if (lastError != null) 'lastError': lastError,
    'items': items.map((item) => item.toJson()).toList(growable: false),
  };

  factory DataTransferTrackingBatch.fromJson(Object? source) {
    final map = _asMap(source, 'tracking batch');
    final state = _requiredString(map, 'state');
    if (!TrackingBatchState.values.any(
      (value) => value.storageValue == state,
    )) {
      throw FormatException('Unsupported tracking batch state: $state.');
    }
    return DataTransferTrackingBatch(
      state: TrackingBatchState.parse(state),
      totalCount: _requiredInt(map, 'totalCount'),
      excludedCount: map['excludedCount'] is int
          ? map['excludedCount'] as int
          : 0,
      foundCount: _requiredInt(map, 'foundCount'),
      createdAt: _requiredString(map, 'createdAt'),
      startedAt: _nullableString(map, 'startedAt'),
      finishedAt: _nullableString(map, 'finishedAt'),
      lastError: _nullableString(map, 'lastError'),
      items: _optionalList(map, 'items', DataTransferTrackingItem.fromJson),
    );
  }
}

class DataTransferTrackingItem {
  const DataTransferTrackingItem({
    required this.actressId,
    required this.actressName,
    required this.state,
    this.reason,
    this.reasonDetail,
    this.foundCount = 0,
  });

  final String actressId;
  final String actressName;
  final TrackingItemState state;
  final TrackingSkipReason? reason;
  final String? reasonDetail;
  final int foundCount;

  Map<String, Object?> toJson() => {
    'actressId': actressId,
    'actressName': actressName,
    'state': state.storageValue,
    if (reason != null) 'reason': reason!.storageValue,
    if (reasonDetail != null) 'reasonDetail': reasonDetail,
    'foundCount': foundCount,
  };

  factory DataTransferTrackingItem.fromJson(Object? source) {
    final map = _asMap(source, 'tracking batch item');
    final state = _requiredString(map, 'state');
    if (!TrackingItemState.values.any((value) => value.storageValue == state)) {
      throw FormatException('Unsupported tracking item state: $state.');
    }
    return DataTransferTrackingItem(
      actressId: _requiredString(map, 'actressId'),
      actressName: _requiredString(map, 'actressName'),
      state: TrackingItemState.parse(state),
      reason: TrackingSkipReason.parse(map['reason']),
      reasonDetail: _nullableString(map, 'reasonDetail'),
      foundCount: _nullableInt(map, 'foundCount') ?? 0,
    );
  }
}

Map<String, Object?> _asMap(Object? value, String label) {
  if (value is! Map) {
    throw FormatException('$label must be a JSON object.');
  }
  return Map<String, Object?>.from(value);
}

String _requiredString(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('$key must be a non-empty string.');
  }
  if (utf8.encode(value).length > DataTransferLimits.maxStringBytes) {
    throw FormatException('$key is too long.');
  }
  return value;
}

String? _nullableString(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value == null) return null;
  if (value is! String) {
    throw FormatException('$key must be a string or null.');
  }
  if (utf8.encode(value).length > DataTransferLimits.maxStringBytes) {
    throw FormatException('$key is too long.');
  }
  return value;
}

int _requiredInt(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value is! int) {
    throw FormatException('$key must be an integer.');
  }
  return value;
}

int? _nullableInt(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value == null) return null;
  if (value is! int) {
    throw FormatException('$key must be an integer or null.');
  }
  return value;
}

int? _ratingInt(Map<String, Object?> map, String key) {
  final value = _nullableInt(map, key);
  if (value != null && (value < 1 || value > 10)) {
    throw FormatException('$key must be between 1 and 10.');
  }
  return value;
}

List<String> _stringList(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value is! List) {
    throw FormatException('$key must be an array.');
  }
  return value
      .map((item) {
        if (item is! String || item.trim().isEmpty) {
          throw FormatException('$key must contain non-empty strings.');
        }
        if (utf8.encode(item).length > DataTransferLimits.maxStringBytes) {
          throw FormatException('$key contains an oversized string.');
        }
        return item;
      })
      .toList(growable: false);
}

List<String> _optionalStringList(Map<String, Object?> map, String key) {
  if (!map.containsKey(key) || map[key] == null) return const [];
  return _stringList(map, key);
}

List<T> _list<T>(
  Map<String, Object?> map,
  String key,
  T Function(Object?) parse,
) {
  final value = map[key];
  if (value is! List) {
    throw FormatException('$key must be an array.');
  }
  return value.map(parse).toList(growable: false);
}

List<T> _optionalList<T>(
  Map<String, Object?> map,
  String key,
  T Function(Object?) parse,
) {
  if (!map.containsKey(key) || map[key] == null) return const [];
  return _list(map, key, parse);
}

void _ensureUnique(Iterable<String> values, String label) {
  final seen = <String>{};
  for (final value in values) {
    if (!seen.add(value)) {
      throw FormatException('Duplicate $label: $value.');
    }
  }
}
