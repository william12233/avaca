import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../l10n/app_localizations.dart';
import '../services/website_verification.dart';

typedef WebsiteBrowserAvailability = ({
  bool embedded,
  WebViewEnvironment? environment,
});

class WebsiteBrowserEnvironment extends InheritedWidget {
  const WebsiteBrowserEnvironment({
    super.key,
    required this.load,
    required super.child,
  });

  final Future<WebsiteBrowserAvailability> Function() load;

  static Future<WebsiteBrowserAvailability>? loadFor(BuildContext context) =>
      context
          .getInheritedWidgetOfExactType<WebsiteBrowserEnvironment>()
          ?.load();

  @override
  bool updateShouldNotify(WebsiteBrowserEnvironment oldWidget) =>
      load != oldWidget.load;
}

class WebsiteBrowser extends StatelessWidget {
  const WebsiteBrowser({
    super.key,
    required this.site,
    required this.uri,
    this.environment,
    this.onCreated,
    this.onLoadingChanged,
  });

  final WebsiteVerificationSite site;
  final Uri uri;
  final WebViewEnvironment? environment;
  final ValueChanged<InAppWebViewController>? onCreated;
  final ValueChanged<bool>? onLoadingChanged;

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
      onReceivedHttpError: (_, request, _) {
        if (request.isForMainFrame == true) onLoadingChanged?.call(false);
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

  WebsiteVerification get request => widget.verification;

  Future<void> _continue() async {
    setState(() {
      _checking = true;
      _failed = false;
    });
    try {
      final session = await _readBrowserSession();
      final verified = session != null && session.usable
          ? await request.testSession(session)
          : null;
      if (!mounted) return;
      if (verified != null) {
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
    final title =
        '${request.site.label} · '
        '${request.accessDenied ? l10n.scrapeStatusBlocked : l10n.scrapeSourceVerificationRequired}';
    final failure = _failed
        ? Text(
            request.accessDenied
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
                request.accessDenied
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
                onLoadingChanged: (loading) {
                  if (mounted) setState(() => _loaded = !loading);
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
