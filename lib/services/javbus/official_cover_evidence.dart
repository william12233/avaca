/// Resolves cover pairs from exact FANZA product evidence on a work page.
library;

import 'package:html/dom.dart';

Uri? officialCoverEvidenceFromPage(String code, Iterable<Element> elements) =>
    officialCoverEvidence(code, [
      for (final element in elements)
        for (final attribute in ['src', 'data-src', 'data-original', 'href'])
          ?element.attributes[attribute],
    ]);

final _makerCode = RegExp(r'^([a-z0-9]+)-(\d+)([a-z]*)$');
final _productId = RegExp(r'^(?:h_\d+|\d*)[a-z0-9]+$');
final _coverFile = RegExp(r'^(?:ps|pl|pt|jp-\d+)\.jpg$');
const _cdn = 'awsimgsrc.dmm.co.jp';

String? _matchingToken(String token, String code) {
  final maker = _makerCode.firstMatch(code.trim().toLowerCase());
  final lower = token.toLowerCase();
  if (maker == null || lower.length > 64 || !_productId.hasMatch(lower)) {
    return null;
  }
  final prefix = RegExp.escape(maker[1]!);
  final suffix = RegExp.escape(maker[3]!);
  final number = int.tryParse(maker[2]!);
  final match = RegExp(
    '^(?:h_\\d+|\\d*)$prefix(\\d{1,7})$suffix\$',
  ).firstMatch(lower);
  return match != null && int.tryParse(match[1]!) == number ? lower : null;
}

bool _regularHttps(Uri uri) =>
    uri.scheme == 'https' && uri.port == 443 && uri.userInfo.isEmpty;

String? _coverToken(Uri uri, String code) {
  if (!_regularHttps(uri) || uri.hasFragment) return null;
  if (uri.hasQuery && uri.query != 'f=webp') return null;
  final parts = uri.pathSegments;
  final offset = switch (uri.host) {
    'pics.dmm.co.jp' when parts.length == 4 => 0,
    _cdn
        when parts.length == 5 &&
            (parts.first == 'pics_dig' || parts.first == 'pics') =>
      1,
    _ => -1,
  };
  if (offset < 0 ||
      parts[offset] != 'digital' ||
      parts[offset + 1] != 'video') {
    return null;
  }
  final token = _matchingToken(parts[offset + 2], code);
  final file = parts.last.toLowerCase();
  if (token == null ||
      !file.startsWith(token) ||
      !_coverFile.hasMatch(file.substring(token.length))) {
    return null;
  }
  return token;
}

String? _linkedToken(Uri uri, String code) {
  if (!_regularHttps(uri)) return null;
  if (uri.host == 'al.fanza.co.jp') {
    final target = Uri.tryParse(uri.queryParameters['lurl'] ?? '');
    if (target == null || !_regularHttps(target)) return null;
    uri = target;
  }
  if (uri.host != 'video.dmm.co.jp' || uri.path != '/av/content/') return null;
  final ids = uri.queryParametersAll['id'];
  if (ids == null || ids.length != 1) return null;
  return _matchingToken(ids.single.replaceFirst(RegExp(r'/$'), ''), code);
}

Uri _imageUri(String token, String size) =>
    Uri.https(_cdn, '/pics_dig/digital/video/$token/$token$size.jpg');

/// Returns one canonical evidence URI for a page with unambiguous identity.
Uri? officialCoverEvidence(String code, Iterable<String> pageAttributes) {
  final linked = <String>{};
  final images = <String>{};
  for (final value in pageAttributes) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null) continue;
    if (_linkedToken(uri, code) case final String token) linked.add(token);
    if (_coverToken(uri, code) case final String token) images.add(token);
  }
  final tokens = linked.isEmpty ? images : linked;
  if (tokens.length != 1) return null;
  return _imageUri(tokens.single, 'pl');
}

/// Rebuilds both approved CDN URLs for the same observed product.
({Uri card, Uri detail})? officialCoverPair(
  String code,
  Iterable<Uri> evidence,
) {
  final tokens = evidence
      .map((uri) => _coverToken(uri, code))
      .whereType<String>()
      .toSet();
  if (tokens.length != 1) return null;
  final token = tokens.single;
  return (card: _imageUri(token, 'ps'), detail: _imageUri(token, 'pl'));
}

/// Prefixes where a guessed route can point at another maker's same number.
bool requiresExactOfficialCover(String code) {
  final match = _makerCode.firstMatch(code.trim().toLowerCase());
  return match != null && (match[1] == 'ss' || match[3]!.isNotEmpty);
}
