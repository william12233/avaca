import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../l10n/app_localizations.dart';
import '../services/website_verification.dart';

typedef WebsiteBrowserAvailability = ({
  bool embedded,
  WebViewEnvironment? environment,
});

class WebsiteBrowser extends StatelessWidget {
  const WebsiteBrowser({
    super.key,
    required this.site,
    required this.uri,
    this.environment,
    this.onCreated,
    this.onLoadingChanged,
    this.onHttpError,
  });

  final WebsiteVerificationSite site;
  final Uri uri;
  final WebViewEnvironment? environment;
  final ValueChanged<InAppWebViewController>? onCreated;
  final ValueChanged<bool>? onLoadingChanged;
  final ValueChanged<int>? onHttpError;

  @override
  Widget build(BuildContext context) {
    return InAppWebView(
      webViewEnvironment: environment,
      initialUrlRequest: URLRequest(url: WebUri(uri.toString())),
      initialSettings: InAppWebViewSettings(
        useShouldOverrideUrlLoading: true,
        supportMultipleWindows: false,
      ),
      onWebViewCreated: onCreated,
      onLoadStart: (_, _) => onLoadingChanged?.call(true),
      onLoadStop: (_, _) => onLoadingChanged?.call(false),
      onReceivedHttpError: (_, request, error) {
        if (request.isForMainFrame == true) {
          if (error.statusCode case final status?) onHttpError?.call(status);
          onLoadingChanged?.call(false);
        }
      },
      shouldOverrideUrlLoading: (_, navigation) async {
        final uri = navigation.request.url;
        if (navigation.isForMainFrame == false && uri?.scheme == 'https') {
          return NavigationActionPolicy.ALLOW;
        }
        return uri != null && site.allows(uri)
            ? NavigationActionPolicy.ALLOW
            : NavigationActionPolicy.CANCEL;
      },
    );
  }
}

Future<WebsiteSession?> showWebsiteVerificationDialog(
  BuildContext context,
  WebsiteVerification verification, {
  required bool embedded,
  WebViewEnvironment? environment,
}) => showDialog<WebsiteSession>(
  context: context,
  barrierDismissible: false,
  builder: (_) => _WebsiteVerificationDialog(
    verification: verification,
    embedded: embedded,
    environment: environment,
  ),
);

class _WebsiteVerificationDialog extends StatefulWidget {
  const _WebsiteVerificationDialog({
    required this.verification,
    required this.embedded,
    this.environment,
  });

  final WebsiteVerification verification;
  final bool embedded;
  final WebViewEnvironment? environment;

  @override
  State<_WebsiteVerificationDialog> createState() =>
      _WebsiteVerificationDialogState();
}

class _WebsiteVerificationDialogState
    extends State<_WebsiteVerificationDialog> {
  InAppWebViewController? _controller;
  bool _checking = false;
  bool _failed = false;
  bool _loaded = false;
  bool _pageReadable = false;
  int? _httpStatus;
  int _navigation = 0;

  WebsiteVerification get request => widget.verification;

  Future<void> _continue() async {
    setState(() {
      _checking = true;
      _failed = false;
    });
    try {
      final navigation = _navigation;
      final page = await _readPage();
      WebsiteSession? verified;
      try {
        final session = await _readBrowserSession();
        if (session != null && session.usable) {
          verified = await request.testSession(session);
        }
      } on Exception {
        // Browser content can still be used if cookies cannot be exported.
      }
      if (!mounted || navigation != _navigation) return;
      if (page != null || verified != null) {
        if (page != null) request.acceptPage?.call(page);
        Navigator.of(context).pop(verified);
        return;
      }
      setState(() => _failed = true);
    } on Exception {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  void _loadingChanged(bool loading) {
    if (!mounted) return;
    setState(() {
      _loaded = !loading;
      if (loading) {
        _navigation++;
        _pageReadable = false;
        _httpStatus = null;
        _failed = false;
      }
    });
    if (!loading && request.matchesPage != null) _refreshPageStatus();
  }

  Future<void> _refreshPageStatus() async {
    final navigation = _navigation;
    final page = await _readPage();
    if (mounted && navigation == _navigation && _loaded) {
      setState(() => _pageReadable = page != null);
    }
  }

  Future<WebsitePage?> _readPage() async {
    final matches = request.matchesPage;
    final browser = _controller;
    if (matches == null || browser == null) return null;
    try {
      final uri = await browser.getUrl();
      if (uri == null || !request.site.allows(uri)) return null;
      final raw = await browser.evaluateJavascript(
        source: r'''
        (() => {
          const app = document.querySelector('#app');
          const main = document.querySelector('main') || app;
          const data = document.querySelector('script[data-page="app"]')?.textContent
            || app?.getAttribute('data-page');
          const heading = main?.querySelector('h1, h2')?.textContent;
          return JSON.stringify({
            url: location.href,
            data: data?.length <= 3145728 ? data : null,
            heading: heading?.slice(0, 256),
            links: Array.from(main?.querySelectorAll('a[href]') || [])
              .filter((a) => a.getClientRects().length > 0 &&
                (a.pathname.startsWith('/articles/') || a.pathname === location.pathname))
              .slice(0, 500).map((a) => a.href.slice(0, 2048))
          });
        })()
      ''',
      );
      if (raw is! String || raw.length > 5 * 1024 * 1024) return null;
      final payload = jsonDecode(raw);
      if (payload is! Map ||
          payload['url'] != uri.toString() ||
          payload['links'] is! List ||
          (payload['data'] != null && payload['data'] is! String) ||
          (payload['heading'] != null && payload['heading'] is! String)) {
        return null;
      }
      final page = (
        uri: uri,
        data: payload['data'] as String?,
        heading: payload['heading'] as String?,
        links: (payload['links'] as List).whereType<String>().toList(),
      );
      return matches(page) ? page : null;
    } on Exception {
      return null;
    }
  }

  Future<WebsiteSession?> _readBrowserSession() async {
    final browser = _controller;
    if (browser == null) return null;
    final current = await browser.getUrl();
    if (current == null || !request.site.allows(current)) return null;
    final manager = CookieManager.instance(
      webViewEnvironment: widget.environment,
    );
    final cookies = await manager.getCookies(
      url: WebUri(request.uri.toString()),
      webViewController: browser,
    );
    final userAgent = await browser.evaluateJavascript(
      source: 'navigator.userAgent',
    );
    return WebsiteSession(
      cookieHeader: cookies
          .map((cookie) => '${cookie.name}=${cookie.value}')
          .join('; '),
      userAgent: userAgent is String ? userAgent : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final checksPage = request.matchesPage != null;
    final pageStatus = _pageReadable
        ? l10n.catalogFc2ListAvailable
        : switch (_httpStatus) {
            401 || 403 => l10n.scrapeStatusBlocked,
            404 || 410 => l10n.dataNotFound,
            429 => l10n.scrapeStatusRateLimited,
            _ =>
              _failed
                  ? l10n.catalogFc2SampleFailed
                  : l10n.catalogFc2CheckingPage,
          };
    final status = checksPage
        ? pageStatus
        : request.accessDenied
        ? l10n.scrapeStatusBlocked
        : l10n.scrapeSourceVerificationRequired;
    final title = '${request.site.label} · $status';
    final failure = _failed
        ? Text(
            checksPage
                ? l10n.catalogFc2SampleFailed
                : request.accessDenied
                ? l10n.webAccessStillDenied
                : l10n.webVerificationIncomplete,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          )
        : null;

    if (!widget.embedded) {
      return AlertDialog(
        title: Text(title),
        content: Text(l10n.webVerificationUnavailable),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.cancel),
          ),
        ],
      );
    }

    return Dialog.fullscreen(
      child: SafeArea(
        child: Column(
          children: [
            ListTile(
              title: Text(title),
              subtitle: Text(
                checksPage
                    ? l10n.catalogFc2BrowserInstructions
                    : request.accessDenied
                    ? l10n.webAccessDeniedInstructions
                    : l10n.webVerificationInstructions,
              ),
            ),
            if (_checking) const LinearProgressIndicator(),
            Expanded(
              child: WebsiteBrowser(
                site: request.site,
                uri: request.uri,
                environment: widget.environment,
                onCreated: (controller) {
                  setState(() => _controller = controller);
                },
                onLoadingChanged: _loadingChanged,
                onHttpError: (status) {
                  if (mounted) setState(() => _httpStatus = status);
                },
              ),
            ),
            if (failure != null)
              Padding(padding: const EdgeInsets.all(8), child: failure),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(l10n.cancel),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _checking || !_loaded || _controller == null
                        ? null
                        : _continue,
                    child: Text(
                      request.accessDenied
                          ? l10n.webAccessRetest
                          : l10n.webVerificationContinue,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
