import 'scrape_source_settings.dart';

final class CatalogPerformer {
  const CatalogPerformer({
    required this.source,
    required this.id,
    required this.name,
    this.aliases = const [],
    this.description,
  });

  final ScrapeSourceId source;
  final String id;
  final String name;
  final List<String> aliases;
  final String? description;

  static bool validId(ScrapeSourceId source, String id) {
    if (source.isFc2) return RegExp(r'^[1-9][0-9]{0,11}$').hasMatch(id);
    if (source == ScrapeSourceId.perverzija ||
        source == ScrapeSourceId.adultEmbed) {
      return RegExp(r'^[a-z0-9][a-z0-9_-]{0,159}$').hasMatch(id);
    }
    return source == ScrapeSourceId.stashdb && catalogUuid.hasMatch(id);
  }
}

final catalogUuid = RegExp(
  r'^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$',
  caseSensitive: false,
);

String? fc2ProductId(String code, {bool allowBare = false}) {
  final input = code.trim();
  final match = RegExp(
    r'^FC2[\s_-]*(?:PPV[\s_-]*)?([0-9]{1,12})$',
    caseSensitive: false,
  ).firstMatch(input);
  final digits =
      match?.group(1) ??
      (allowBare && RegExp(r'^[0-9]{1,12}$').hasMatch(input) ? input : null);
  if (digits == null) return null;
  final value = int.parse(digits);
  return value == 0 ? null : value.toString();
}

String fc2WorkCode(String id) => 'FC2-PPV-$id';

(ScrapeSourceId, String)? readFc2PerformerProfileUrl(String input) {
  final uri = Uri.tryParse(input.trim());
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.userInfo.isNotEmpty ||
      uri.port != 443) {
    return null;
  }
  final (source, section) = switch (uri.host) {
    'fc2db.net' => (ScrapeSourceId.fc2db, 'actress'),
    'fc2cmadb.com' => (ScrapeSourceId.fc2cmadb, 'actresses'),
    _ => (null, ''),
  };
  if (source == null) return null;
  final match = RegExp('^/$section/([0-9]+)/*\$').firstMatch(uri.path);
  final id = fc2ProductId(match?.group(1) ?? '', allowBare: true);
  return id == null ? null : (source, id);
}
