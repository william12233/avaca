import 'dart:async';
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
    this.onHistoryChanged,
  });

  final WebsiteVerificationSite site;
  final Uri uri;
  final WebViewEnvironment? environment;
  final ValueChanged<InAppWebViewController>? onCreated;
  final ValueChanged<bool>? onLoadingChanged;
  final ValueChanged<int>? onHttpError;
  final ValueChanged<Uri>? onHistoryChanged;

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
      onUpdateVisitedHistory: (_, webUri, _) {
        if (webUri != null) onHistoryChanged?.call(webUri);
      },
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
  bool _returnFromSignIn = false;
  int? _httpStatus;
  int _navigation = 0;
  Uri? _visitedUri;
  Timer? _pagePoll;

  WebsiteVerification get request => widget.verification;

  @override
  void dispose() {
    _pagePoll?.cancel();
    super.dispose();
  }

  Future<void> _continue() async {
    if (_checking || !_loaded || _controller == null) return;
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
        _pagePoll?.cancel();
        _pageReadable = false;
        _httpStatus = null;
        _failed = false;
      }
    });
    if (!loading && request.matchesPage != null) _startPageProbe();
  }

  void _historyChanged(Uri uri) {
    if (!mounted || request.matchesPage == null || uri == _visitedUri) return;
    _visitedUri = uri;
    if (!_loaded) return;
    setState(() {
      _navigation++;
      _pageReadable = false;
      _httpStatus = null;
      _failed = false;
    });
    _startPageProbe();
  }

  void _startPageProbe() {
    _pagePoll?.cancel();
    unawaited(_refreshPageStatus(remaining: 16));
  }

  Future<void> _refreshPageStatus({required int remaining}) async {
    final navigation = _navigation;
    final page = await _readPage();
    if (mounted && navigation == _navigation && _loaded) {
      setState(() => _pageReadable = page != null);
      if (page != null && request.finishWhenPageReady) {
        unawaited(_continue());
      } else if (page == null && remaining > 0 && _httpStatus == null) {
        _pagePoll?.cancel();
        _pagePoll = Timer(const Duration(milliseconds: 750), () {
          unawaited(_refreshPageStatus(remaining: remaining - 1));
        });
      }
    }
  }

  Future<void> _openSignInOrProfile() async {
    final browser = _controller;
    if (browser == null) return;
    final returning = _returnFromSignIn;
    final target = returning ? request.uri : request.uri.resolve('/login');
    setState(() => _returnFromSignIn = !returning);
    try {
      await browser.loadUrl(
        urlRequest: URLRequest(url: WebUri(target.toString())),
      );
    } on Exception {
      if (!mounted) return;
      setState(() {
        _returnFromSignIn = returning;
        _failed = true;
      });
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
          const main = app?.querySelector('main');
          const profile = main?.querySelector('.hero');
          const works = profile?.nextElementSibling;
          const totals = works?.querySelector('p.leading-5')?.querySelectorAll('span');
          const raw = document.querySelector('script[data-page="app"]')?.textContent
            || app?.getAttribute('data-page');
          let data = null;
          if (raw?.length <= 3145728) {
            try {
              const page = JSON.parse(raw);
              data = JSON.stringify({
                component: page.component, url: page.url,
                props: {actress: page.props?.actress, articles: page.props?.articles}
              });
            } catch (_) {}
          }
          return JSON.stringify({
            url: location.href,
            data,
            heading: profile?.querySelector('h1')?.textContent?.slice(0, 256),
            emptyWorks: totals?.length >= 3 && totals[totals.length - 1].textContent.trim() === '0',
            links: Array.from(works?.querySelectorAll('a[href]') || [])
              .filter((a) => a.getClientRects().length > 0 &&
                a.origin === location.origin &&
                (a.pathname.startsWith('/articles/') || a.pathname === location.pathname))
              .slice(0, 500).map((a) => a.href.slice(0, 2048))
          });
        })()
      ''',
      );
      if (raw is String && raw.length > 5 * 1024 * 1024) return null;
      final payload = raw is String ? jsonDecode(raw) : raw;
      if (payload is! Map ||
          payload['url'] is! String ||
          payload['links'] is! List ||
          (payload['data'] != null && payload['data'] is! String) ||
          (payload['heading'] != null && payload['heading'] is! String)) {
        return null;
      }
      final activeUri = Uri.tryParse(payload['url'] as String);
      if (activeUri == null || !request.site.allows(activeUri)) return null;
      final page = (
        uri: activeUri,
        data: payload['data'] as String?,
        heading: payload['heading'] as String?,
        links: (payload['links'] as List).whereType<String>().toList(),
        emptyWorks: payload['emptyWorks'] == true,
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
    final canOpenSignIn =
        request.site == WebsiteVerificationSite.fc2cmadb &&
        checksPage &&
        !_pageReadable &&
        (_returnFromSignIn || _httpStatus == 401 || _httpStatus == 403);
    final pageStatus = _pageReadable
        ? l10n.catalogFc2ListAvailable
        : _returnFromSignIn
        ? l10n.catalogFc2SignIn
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
                onHistoryChanged: _historyChanged,
                onHttpError: (status) {
                  if (mounted) setState(() => _httpStatus = status);
                },
              ),
            ),
            if (failure != null)
              Padding(padding: const EdgeInsets.all(8), child: failure),
            Padding(
              padding: const EdgeInsets.all(12),
              child: OverflowBar(
                alignment: MainAxisAlignment.end,
                overflowAlignment: OverflowBarAlignment.end,
                spacing: 8,
                children: [
                  if (canOpenSignIn)
                    TextButton(
                      onPressed: _checking || _controller == null
                          ? null
                          : _openSignInOrProfile,
                      child: Text(
                        _returnFromSignIn
                            ? l10n.catalogFc2ReturnToProfile
                            : l10n.catalogFc2SignIn,
                      ),
                    ),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(l10n.cancel),
                  ),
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
