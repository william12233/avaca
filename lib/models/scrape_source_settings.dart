import 'dart:convert';

const String scrapeSourceSettingsKey = 'scrape_source_settings';

enum ScrapeWorksGroup {
  japanese([
    ScrapeSourceId.javbus,
    ScrapeSourceId.avbase,
    ScrapeSourceId.avwiki,
  ]),
  fc2([ScrapeSourceId.fc2db, ScrapeSourceId.fc2cmadb]),
  western([ScrapeSourceId.perverzija]);

  const ScrapeWorksGroup(this.sources);
  final List<ScrapeSourceId> sources;

  static Set<ScrapeWorksGroup> forLabels(String value) {
    final labels = value
        .split(',')
        .map((label) => label.trim().toLowerCase())
        .where((label) => label.isNotEmpty)
        .toSet();
    return {
      if (labels.intersection({
        '有碼',
        '有码',
        '無碼',
        '无码',
        'censored',
        'uncensored',
        'モザイクあり',
        '無修正',
      }).isNotEmpty)
        japanese,
      if (labels.contains('fc2')) fc2,
      if (labels.intersection({'歐美', '欧美', 'western', '洋物'}).isNotEmpty)
        western,
    };
  }
}

const String fc2DbCookieSetting = 'fc2db_cookie';

enum ScrapeSourceId {
  javbus('javbus'),
  avbase('avbase'),
  avwiki('avwiki'),
  fc2db('fc2db'),
  fc2cmadb('fc2cmadb'),
  stashdb('stashdb'), // Serialized identifier for historical records.
  perverzija('perverzija'),
  adultEmbed('adultembed');

  const ScrapeSourceId(this.storageValue);

  final String storageValue;

  bool get isFc2 => this == fc2db || this == fc2cmadb;
  bool get usesConfirmedPerformer => isFc2 || this == perverzija;
  bool get supportsCatalogPerformer =>
      usesConfirmedPerformer || this == adultEmbed;

  String? get catalogLabel => switch (this) {
    fc2db => 'FC2DB',
    fc2cmadb => 'FC2CMADB',
    stashdb => 'StashDB',
    perverzija => 'Perverzija DB',
    adultEmbed => 'AdultEmbed',
    _ => null,
  };

  static ScrapeSourceId? fromStorage(String? value) {
    // Migrate the removed legacy source to the current Av-Wiki actress and
    // alias source without invalidating persisted settings or queued jobs.
    if (value == 'minnanoAv') return ScrapeSourceId.avwiki;
    for (final source in values) {
      if (source.storageValue == value) {
        return source;
      }
    }
    return null;
  }
}

final class ScrapeSourceSettings {
  const ScrapeSourceSettings({
    this.actressDetailsSource = ScrapeSourceId.avwiki,
    this.worksSources = const [ScrapeSourceId.javbus],
    this.aliasSource = ScrapeSourceId.avwiki,
    this.confirmedPerformers = const {},
  });

  final ScrapeSourceId actressDetailsSource;
  final List<ScrapeSourceId> worksSources;
  final ScrapeSourceId aliasSource;
  final Map<ScrapeSourceId, String> confirmedPerformers;

  ScrapeSourceId? get fallbackActressDetailsSource =>
      switch (actressDetailsSource) {
        ScrapeSourceId.avbase => ScrapeSourceId.avwiki,
        ScrapeSourceId.avwiki => ScrapeSourceId.avbase,
        _ => null,
      };

  bool get onlyRetiredWorksSource =>
      worksSources.isNotEmpty &&
      worksSources.every((source) => source == ScrapeSourceId.stashdb);

  List<ScrapeSourceId> worksForLabels(String labels) {
    final groups = ScrapeWorksGroup.forLabels(labels);
    return [
      for (final group in ScrapeWorksGroup.values)
        if (groups.contains(group))
          ...worksSources.where(group.sources.contains),
    ];
  }

  String encode({bool asPreferences = false}) {
    return jsonEncode({
      if (asPreferences) 'groupedWorksSources': true,
      'actressDetailsSource': actressDetailsSource.storageValue,
      'worksSources': worksSources
          .map((source) => source.storageValue)
          .toList(growable: false),
      'aliasSource': aliasSource.storageValue,
      if (confirmedPerformers.isNotEmpty)
        'confirmedPerformers': confirmedPerformers.map(
          (source, performerId) => MapEntry(source.storageValue, performerId),
        ),
    });
  }

  ScrapeSourceSettings copyWith({
    ScrapeSourceId? actressDetailsSource,
    List<ScrapeSourceId>? worksSources,
    ScrapeSourceId? aliasSource,
    Map<ScrapeSourceId, String>? confirmedPerformers,
  }) {
    return ScrapeSourceSettings(
      actressDetailsSource: actressDetailsSource ?? this.actressDetailsSource,
      worksSources: List.unmodifiable(worksSources ?? this.worksSources),
      aliasSource: aliasSource ?? this.aliasSource,
      confirmedPerformers: confirmedPerformers ?? this.confirmedPerformers,
    );
  }

  static ScrapeSourceSettings decodePreferences(String? raw) {
    final legacy = decode(raw);
    try {
      final json = jsonDecode(raw ?? '');
      if (json is Map &&
          json['groupedWorksSources'] == true &&
          json['worksSources'] is List) {
        final sources = (json['worksSources'] as List)
            .whereType<String>()
            .map(ScrapeSourceId.fromStorage)
            .whereType<ScrapeSourceId>()
            .where((source) => source != ScrapeSourceId.adultEmbed)
            .map(
              (source) => source == ScrapeSourceId.stashdb
                  ? ScrapeSourceId.perverzija
                  : source,
            )
            .toSet()
            .toList();
        return legacy.copyWith(worksSources: sources, confirmedPerformers: {});
      }
    } on FormatException {
      // Preserve the legacy decoder's fallback for invalid settings.
    }
    return legacy.copyWith(
      worksSources: {
        ...legacy.worksSources.where(
          (source) => source != ScrapeSourceId.stashdb,
        ),
        ScrapeSourceId.fc2db,
        ScrapeSourceId.perverzija,
      }.toList(),
      confirmedPerformers: {},
    );
  }

  static ScrapeSourceSettings decode(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return const ScrapeSourceSettings();
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return const ScrapeSourceSettings();
      }
      final decodedDetails = ScrapeSourceId.fromStorage(
        decoded['actressDetailsSource']?.toString(),
      );
      final details = _isDetailsSource(decodedDetails) ? decodedDetails : null;
      final performers = <ScrapeSourceId, String>{};
      final rawPerformers = decoded['confirmedPerformers'];
      if (rawPerformers is Map) {
        for (final entry in rawPerformers.entries) {
          final source = ScrapeSourceId.fromStorage(entry.key.toString());
          if ((source?.supportsCatalogPerformer == true ||
                  source == ScrapeSourceId.stashdb) &&
              entry.value is String &&
              (entry.value as String).trim().isNotEmpty) {
            performers[source!] = (entry.value as String).trim();
          }
        }
      }
      final works = _decodeWorksSources(decoded, performers);
      final decodedAliases = ScrapeSourceId.fromStorage(
        decoded['aliasSource']?.toString(),
      );
      final aliases = _isAliasSource(decodedAliases) ? decodedAliases : null;
      return ScrapeSourceSettings(
        actressDetailsSource: details ?? ScrapeSourceId.avwiki,
        worksSources: works,
        aliasSource: aliases ?? ScrapeSourceId.avwiki,
        confirmedPerformers: Map.unmodifiable(performers),
      );
    } on Object {
      return const ScrapeSourceSettings();
    }
  }

  static List<ScrapeSourceId> _decodeWorksSources(
    Map<dynamic, dynamic> json,
    Map<ScrapeSourceId, String> performers,
  ) {
    final decoded = <ScrapeSourceId>[];
    final rawSources = json['worksSources'];
    if (rawSources is Iterable) {
      for (final raw in rawSources) {
        final source = ScrapeSourceId.fromStorage(raw?.toString());
        if ((_isWorksSource(source) ||
                source?.isFc2 == true ||
                source == ScrapeSourceId.stashdb ||
                (source?.usesConfirmedPerformer == true &&
                    performers.containsKey(source))) &&
            !decoded.contains(source)) {
          decoded.add(source!);
        }
      }
    }
    if (decoded.isNotEmpty) return List.unmodifiable(decoded);

    // One compact migration for 0.9.7 snapshots. New writes only use the
    // ordered worksSources list above.
    return switch (json['worksSource']?.toString()) {
      'all' => const [ScrapeSourceId.javbus, ScrapeSourceId.avbase],
      'avbase' => const [ScrapeSourceId.avbase],
      _ => const [ScrapeSourceId.javbus],
    };
  }

  static bool _isWorksSource(ScrapeSourceId? source) =>
      source == ScrapeSourceId.javbus ||
      source == ScrapeSourceId.avbase ||
      source == ScrapeSourceId.avwiki;

  static bool _isDetailsSource(ScrapeSourceId? source) =>
      source == ScrapeSourceId.avbase || source == ScrapeSourceId.avwiki;

  static bool _isAliasSource(ScrapeSourceId? source) =>
      source == ScrapeSourceId.avbase || source == ScrapeSourceId.avwiki;
}
