import 'dart:convert';

enum WebsiteVerificationSite {
  javbus('JavBus', {'www.javbus.com'}),
  avbase('AVBASE', {'www.avbase.net'}),
  avwiki('AV-Wiki', {'av-wiki.net', 'www.av-wiki.net'}),
  fc2db('FC2DB', {'fc2db.net'}),
  fc2cmadb('FC2CMADB', {'fc2cmadb.com'}),
  fc2('FC2', {'adult.contents.fc2.com'});

  const WebsiteVerificationSite(this.label, this.hosts);

  final String label;
  final Set<String> hosts;

  String get settingKey => 'website_session_$name';

  bool allows(Uri uri) =>
      uri.scheme == 'https' &&
      uri.userInfo.isEmpty &&
      uri.port == 443 &&
      hosts.contains(uri.host);
}

final class WebsiteSession {
  const WebsiteSession({required this.cookieHeader, this.userAgent});

  final String cookieHeader;
  final String? userAgent;

  bool get usable =>
      cookieHeader.isNotEmpty &&
      cookieHeader.length <= 32768 &&
      !_nonPrintable.hasMatch(cookieHeader) &&
      cookieHeader.split(';').every((pair) {
        final value = pair.trim();
        return value.isEmpty || _cookiePair.hasMatch(value);
      }) &&
      (userAgent == null ||
          (userAgent!.length <= 1024 && !_nonPrintable.hasMatch(userAgent!)));

  static final _nonPrintable = RegExp(r'[^\x20-\x7E]');
  static final _cookiePair = RegExp(r'^[^\s=;]+=[^;]*$');

  String encode() => jsonEncode({
    'cookies': cookieHeader,
    if (userAgent != null) 'userAgent': userAgent,
  });

  static WebsiteSession? decode(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    try {
      final data = jsonDecode(value);
      if (data is! Map<String, dynamic> ||
          data['cookies'] is! String ||
          (data['userAgent'] != null && data['userAgent'] is! String)) {
        return null;
      }
      final session = WebsiteSession(
        cookieHeader: data['cookies'] as String,
        userAgent: data['userAgent'] as String?,
      );
      return session.usable ? session : null;
    } on FormatException {
      return null;
    }
  }
}

typedef TestWebsiteSession = Future<WebsiteSession?> Function(WebsiteSession);

typedef WebsitePage = ({
  Uri uri,
  String? data,
  String? heading,
  List<String> links,
  bool emptyWorks,
});

final class WebsiteVerification {
  const WebsiteVerification({
    required this.site,
    required this.uri,
    required this.testSession,
    this.accessDenied = false,
    this.matchesPage,
    this.acceptPage,
    this.finishWhenPageReady = false,
  });

  final WebsiteVerificationSite site;
  final Uri uri;
  final TestWebsiteSession testSession;
  final bool accessDenied;
  final bool Function(WebsitePage)? matchesPage;
  final void Function(WebsitePage)? acceptPage;
  final bool finishWhenPageReady;
}

typedef WebsiteVerificationHandler =
    Future<WebsiteSession?> Function(WebsiteVerification verification);

final class WebsiteVerificationRequiredException implements Exception {
  const WebsiteVerificationRequiredException(this.site);
  final WebsiteVerificationSite site;

  @override
  String toString() => '${site.label}: Website verification is required.';
}

final class WebsiteAccess {
  const WebsiteAccess({
    required this.site,
    required this.loadSession,
    required this.saveSession,
    required this.verify,
  });

  final WebsiteVerificationSite site;
  final Future<WebsiteSession?> Function() loadSession;
  final Future<void> Function(WebsiteSession) saveSession;
  final WebsiteVerificationHandler verify;
}
