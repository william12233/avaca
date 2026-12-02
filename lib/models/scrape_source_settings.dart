import 'dart:convert';

const String scrapeSourceSettingsKey = 'scrape_source_settings';
const String stashDbApiKeySetting = 'stashdb_api_key';
const String fc2DbCookieSetting = 'fc2db_cookie';

enum ScrapeSourceId {
  javbus('javbus'),
  avbase('avbase'),
  avwiki('avwiki'),
  fc2db('fc2db'),
  fc2cmadb('fc2cmadb'),
  stashdb('stashdb');

  const ScrapeSourceId(this.storageValue);

  final String storageValue;

  bool get isFc2 => this == fc2db || this == fc2cmadb;
  bool get usesConfirmedPerformer => isFc2 || this == stashdb;

  String? get catalogLabel => switch (this) {
    fc2db => 'FC2DB',
    fc2cmadb => 'FC2CMADB',
    stashdb => 'StashDB',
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

  String encode() {
    return jsonEncode({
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
  }) {
    return ScrapeSourceSettings(
      actressDetailsSource: actressDetailsSource ?? this.actressDetailsSource,
      worksSources: List.unmodifiable(worksSources ?? this.worksSources),
      aliasSource: aliasSource ?? this.aliasSource,
      confirmedPerformers: confirmedPerformers,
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
          if (source?.usesConfirmedPerformer == true &&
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
        if ((_isWorksSource(source) || performers.containsKey(source)) &&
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
