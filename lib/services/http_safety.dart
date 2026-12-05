import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'scrape/scrape_http_queue.dart';
import 'website_verification.dart';

class SafeHttpResponse {
  const SafeHttpResponse({
    required this.statusCode,
    required this.bodyBytes,
    required this.finalUri,
    this.headers = const {},
  });

  final int statusCode;
  final Uint8List bodyBytes;
  final Uri finalUri;
  final Map<String, String> headers;
}

typedef WebsitePageRequest =
    Future<SafeHttpResponse> Function(Uri, Map<String, String>);

class UnsafeHttpUriException implements Exception {
  const UnsafeHttpUriException(this.uri);

  final Uri uri;

  @override
  String toString() => 'HTTP URI is not allowed: $uri';
}

class HttpBodyTooLargeException implements Exception {
  const HttpBodyTooLargeException(this.uri, this.maxBytes);

  final Uri uri;
  final int maxBytes;

  @override
  String toString() => 'HTTP body exceeds $maxBytes bytes: $uri';
}

class SafeHttpFetcher {
  SafeHttpFetcher({
    http.Client? client,
    required Set<String> allowedHosts,
    this.timeout = const Duration(seconds: 20),
    this.maxBytes = 5 * 1024 * 1024,
    this.maxRedirects = 3,
    Map<String, String> defaultHeaders = const {},
    String? initialCookieHeader,
    this.websiteAccess,
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null,
       _allowedHosts = allowedHosts
           .map((host) => host.trim().toLowerCase())
           .toSet() {
    _defaultHeaders.addAll(defaultHeaders);
    _importCookies(initialCookieHeader);
  }

  final http.Client _client;
  final bool _ownsClient;
  final Set<String> _allowedHosts;
  final Map<String, String> _defaultHeaders = {};
  final Map<String, String> _cookies = {};
  final Duration timeout;
  final int maxBytes;
  final int maxRedirects;
  final WebsiteAccess? websiteAccess;
  Future<void>? _websiteSessionLoad;
  Future<WebsiteSession?>? _websiteVerification;
  bool _websiteVerificationDeclined = false;
  WebsiteSession? _websiteSession;

  String get cookieHeader =>
      _cookies.entries.map((entry) => '${entry.key}=${entry.value}').join('; ');

  Future<SafeHttpResponse> get(
    Uri uri, {
    Uri? referer,
    Map<String, String> headers = const {},
  }) async {
    final access = websiteAccess;
    if (access == null) {
      return _request('GET', uri, referer: referer, headers: headers);
    }
    await (_websiteSessionLoad ??= _loadWebsiteSession(access));
    final pending = _websiteVerification;
    if (pending != null) {
      if (ScrapeHttpQueue.optional) {
        throw WebsiteVerificationRequiredException(access.site);
      }
      final session = await pending;
      if (session == null || !session.usable) {
        throw WebsiteVerificationRequiredException(access.site);
      }
    }
    final response = await _request(
      'GET',
      uri,
      referer: referer,
      headers: headers,
    );
    if (!_requiresWebsiteVerification(response, access.site)) {
      await _saveUpdatedWebsiteSession(access, response);
      return response;
    }
    if (_websiteVerificationDeclined || ScrapeHttpQueue.optional) {
      throw WebsiteVerificationRequiredException(access.site);
    }

    final task = _websiteVerification ??= access.verify(
      WebsiteVerification(
        site: access.site,
        uri: response.finalUri,
        testSession: (session) =>
            _testWebsiteSession(session, access.site, uri, referer, headers),
      ),
    );
    final session = await task;
    if (identical(_websiteVerification, task)) _websiteVerification = null;
    if (session == null || !session.usable) {
      _websiteVerificationDeclined = true;
      throw WebsiteVerificationRequiredException(access.site);
    }
    _applyWebsiteSession(session);
    final retry = await _request(
      'GET',
      uri,
      referer: referer,
      headers: headers,
    );
    if (_requiresWebsiteVerification(retry, access.site)) {
      _websiteVerificationDeclined = true;
      throw WebsiteVerificationRequiredException(access.site);
    }
    await _saveUpdatedWebsiteSession(access, retry);
    return retry;
  }

  Future<void> _loadWebsiteSession(WebsiteAccess access) async {
    final session = await access.loadSession();
    if (session != null && session.usable) _applyWebsiteSession(session);
  }

  Future<({bool backgroundReadable, WebsitePage? page})> openDeniedPage({
    required Uri uri,
    required Future<bool> Function(WebsitePageRequest, SafeHttpResponse)
    isExpectedPage,
    required bool Function(WebsitePage) matchesPage,
    bool finishWhenPageReady = false,
  }) async {
    final access = websiteAccess;
    if (access == null ||
        !access.site.allows(uri) ||
        ScrapeHttpQueue.optional) {
      return (backgroundReadable: false, page: null);
    }
    WebsitePage? page;
    final session = await access.verify(
      WebsiteVerification(
        site: access.site,
        uri: uri,
        accessDenied: true,
        finishWhenPageReady: finishWhenPageReady,
        matchesPage: matchesPage,
        acceptPage: (candidate) {
          if (access.site.allows(candidate.uri) && matchesPage(candidate)) {
            page = candidate;
          }
        },
        testSession: (session) => _testWebsiteSession(
          session,
          access.site,
          uri,
          null,
          const {},
          isExpectedPage: isExpectedPage,
        ),
      ),
    );
    if (session != null && session.usable) {
      _applyWebsiteSession(session);
      return (backgroundReadable: true, page: page);
    }

    // Access can recover without a new browser cookie. Recheck after the
    // browser closes without automatically starting a second verification.
    try {
      await (_websiteSessionLoad ??= _loadWebsiteSession(access));
      final response = await _request('GET', uri);
      final readable =
          response.statusCode == 200 &&
          !_requiresWebsiteVerification(response, access.site) &&
          await isExpectedPage(_getWithoutVerification, response);
      return (backgroundReadable: readable, page: page);
    } on Exception {
      return (backgroundReadable: false, page: page);
    }
  }

  void _applyWebsiteSession(WebsiteSession session) {
    _cookies.clear();
    _importCookies(session.cookieHeader);
    _websiteSession = session;
  }

  Future<void> _saveUpdatedWebsiteSession(
    WebsiteAccess access,
    SafeHttpResponse response,
  ) async {
    final session = _websiteSession;
    if (session == null ||
        response.statusCode < 200 ||
        response.statusCode >= 300) {
      return;
    }
    final updated = WebsiteSession(
      cookieHeader: cookieHeader,
      userAgent: session.userAgent,
    );
    if (updated.cookieHeader != session.cookieHeader && updated.usable) {
      await access.saveSession(updated);
      if (identical(_websiteSession, session)) _websiteSession = updated;
    }
  }

  Future<WebsiteSession?> _testWebsiteSession(
    WebsiteSession session,
    WebsiteVerificationSite site,
    Uri uri,
    Uri? referer,
    Map<String, String> headers, {
    Future<bool> Function(WebsitePageRequest, SafeHttpResponse)? isExpectedPage,
  }) async {
    if (!session.usable) return null;
    final probe = SafeHttpFetcher(
      client: _client,
      allowedHosts: site.hosts,
      timeout: timeout,
      maxBytes: maxBytes,
      maxRedirects: maxRedirects,
      defaultHeaders: _defaultHeaders,
    ).._applyWebsiteSession(session);
    try {
      final response = await probe.get(uri, referer: referer, headers: headers);
      final status = response.statusCode;
      final reachedSite =
          (status >= 200 && status < 300) || status == 404 || status == 410;
      if (!reachedSite ||
          _requiresWebsiteVerification(response, site) ||
          (isExpectedPage != null &&
              !await isExpectedPage(probe._getWithoutVerification, response))) {
        return null;
      }
      final verified = WebsiteSession(
        cookieHeader: probe.cookieHeader,
        userAgent: session.userAgent,
      );
      return verified.usable ? verified : null;
    } on Exception {
      return null;
    }
  }

  Future<SafeHttpResponse> _getWithoutVerification(
    Uri uri,
    Map<String, String> headers,
  ) => _request('GET', uri, headers: headers);

  static bool _requiresWebsiteVerification(
    SafeHttpResponse response,
    WebsiteVerificationSite site,
  ) {
    if (response.headers['cf-mitigated']?.toLowerCase() == 'challenge') {
      return true;
    }
    final type = response.headers['content-type']?.toLowerCase();
    if (type != null && !type.contains('html')) return false;
    final bytes = response.bodyBytes;
    final prefix = bytes.length <= 65536
        ? bytes
        : Uint8List.sublistView(bytes, 0, 65536);
    final html = utf8.decode(prefix, allowMalformed: true).toLowerCase();
    return ((site == WebsiteVerificationSite.fc2db ||
                site == WebsiteVerificationSite.fc2) &&
            html.contains('/__verify_age__')) ||
        html.contains('window._cf_chl_opt') ||
        html.contains('id="challenge-form"') ||
        html.contains('<title>just a moment');
  }

  Future<SafeHttpResponse> postForm(Uri uri, Map<String, String> fields) =>
      _request('POST', uri, fields: fields);

  Future<SafeHttpResponse> postJson(Uri uri, Map<String, Object?> body) =>
      _request('POST', uri, jsonBody: jsonEncode(body));

  Future<SafeHttpResponse> _request(
    String initialMethod,
    Uri uri, {
    Map<String, String>? fields,
    Uri? referer,
    Map<String, String> headers = const {},
    String? jsonBody,
  }) async {
    final stopwatch = Stopwatch();
    final queue = ScrapeHttpQueue.current;
    var current = uri;
    var method = initialMethod;
    var currentFields = fields;
    for (var redirects = 0; redirects <= maxRedirects; redirects++) {
      _validate(current);
      Future<SafeHttpResponse> send() async {
        stopwatch.start();
        try {
          return await _requestOnce(
            method,
            current,
            stopwatch,
            currentFields,
            referer,
            headers,
            jsonBody,
          );
        } finally {
          stopwatch.stop();
        }
      }

      final response = queue == null
          ? await send()
          : await queue.run(current, send);
      if (_isRedirect(response.statusCode)) {
        final location = response.headers['location'];
        if (location == null || redirects == maxRedirects) {
          throw UnsafeHttpUriException(current);
        }
        current = current.resolve(location);
        _validate(current);
        if (response.statusCode == 301 ||
            response.statusCode == 302 ||
            response.statusCode == 303) {
          method = 'GET';
          currentFields = null;
        }
        continue;
      }

      return response;
    }
    throw UnsafeHttpUriException(current);
  }

  Future<SafeHttpResponse> _requestOnce(
    String method,
    Uri current,
    Stopwatch stopwatch,
    Map<String, String>? currentFields,
    Uri? referer,
    Map<String, String> headers,
    String? jsonBody,
  ) async {
    final request = http.Request(method, current)..followRedirects = false;
    if (_defaultHeaders.isNotEmpty) {
      request.headers.addAll(_defaultHeaders);
    }
    request.headers.addAll(headers);
    final agent = _websiteSession?.userAgent;
    if (agent != null && agent.isNotEmpty) {
      request.headers['user-agent'] = agent;
    }
    if (referer != null) {
      _validate(referer);
      request.headers['referer'] = referer.toString();
    }
    if (_cookies.isNotEmpty) {
      request.headers['cookie'] = cookieHeader;
    }
    if (method == 'POST' && currentFields != null) {
      request.bodyFields = currentFields;
    }
    if (method == 'POST' && jsonBody != null) {
      request.headers['content-type'] = 'application/json';
      request.body = jsonBody;
    }
    final response = await _client.send(request).timeout(_remaining(stopwatch));
    _captureCookies(response);

    if (response.statusCode == 429) {
      ScrapeHttpQueue.current?.deferHost(
        current,
        response.headers['retry-after'],
      );
    }
    if (_isRedirect(response.statusCode)) {
      await response.stream.listen((_) {}).cancel();
      return SafeHttpResponse(
        statusCode: response.statusCode,
        bodyBytes: Uint8List(0),
        finalUri: current,
        headers: Map.unmodifiable(response.headers),
      );
    }

    final declaredLength = response.contentLength;
    if (declaredLength != null && declaredLength > maxBytes) {
      await response.stream.listen((_) {}).cancel();
      throw HttpBodyTooLargeException(current, maxBytes);
    }

    final builder = BytesBuilder(copy: false);
    var received = 0;
    final iterator = StreamIterator<List<int>>(response.stream);
    try {
      while (await iterator.moveNext().timeout(_remaining(stopwatch))) {
        final chunk = iterator.current;
        received += chunk.length;
        if (received > maxBytes) {
          throw HttpBodyTooLargeException(current, maxBytes);
        }
        builder.add(chunk);
      }
    } finally {
      await iterator.cancel();
    }
    return SafeHttpResponse(
      statusCode: response.statusCode,
      bodyBytes: builder.takeBytes(),
      finalUri: current,
      headers: Map.unmodifiable(response.headers),
    );
  }

  void _captureCookies(http.StreamedResponse response) {
    final values = response.headersSplitValues['set-cookie'] ?? const [];
    for (final value in values) {
      final pair = value.split(';').first.trim();
      final separator = pair.indexOf('=');
      if (separator <= 0) {
        continue;
      }
      final name = pair.substring(0, separator).trim();
      final cookieValue = pair.substring(separator + 1).trim();
      if (cookieValue.isEmpty) {
        _cookies.remove(name);
      } else {
        _cookies[name] = cookieValue;
      }
    }
  }

  void _importCookies(String? header) {
    if (header == null) {
      return;
    }
    for (final value in header.split(';')) {
      final pair = value.trim();
      final separator = pair.indexOf('=');
      if (separator > 0) {
        _cookies[pair.substring(0, separator).trim()] = pair
            .substring(separator + 1)
            .trim();
      }
    }
  }

  Duration _remaining(Stopwatch stopwatch) {
    final remaining = timeout - stopwatch.elapsed;
    if (remaining <= Duration.zero) {
      throw TimeoutException('HTTP request exceeded $timeout.');
    }
    return remaining;
  }

  void close() {
    if (_ownsClient) {
      _client.close();
    }
  }

  void _validate(Uri uri) {
    final host = uri.host.toLowerCase();
    if (uri.scheme != 'https' ||
        uri.userInfo.isNotEmpty ||
        (uri.hasPort && uri.port != 443) ||
        !_allowedHosts.contains(host) ||
        websiteAccess?.site.allows(uri) == false) {
      throw UnsafeHttpUriException(uri);
    }
  }

  bool _isRedirect(int statusCode) {
    return statusCode == 301 ||
        statusCode == 302 ||
        statusCode == 303 ||
        statusCode == 307 ||
        statusCode == 308;
  }
}
