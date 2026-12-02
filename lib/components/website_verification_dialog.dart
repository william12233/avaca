import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_localizations.dart';
import '../services/website_verification.dart';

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
  late bool _embedded = widget.embedded;
  bool _checking = false;
  bool _failed = false;
  String _cookie = '';

  WebsiteVerification get request => widget.verification;

  Future<void> _continue() async {
    setState(() {
      _checking = true;
      _failed = false;
    });
    try {
      final session = _embedded
          ? await _readBrowserSession()
          : WebsiteSession(
              cookieHeader: _cookie.trim().replaceFirst(
                RegExp(r'^cookie:\s*', caseSensitive: false),
                '',
              ),
            );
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

  Future<void> _openInBrowser() async {
    try {
      if (await launchUrl(request.uri, mode: LaunchMode.externalApplication)) {
        return;
      }
    } on Exception {
      // Keep the dialog available if the operating system cannot open the page.
    }
    if (mounted) setState(() => _failed = true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final title =
        '${request.site.label} · ${l10n.scrapeSourceVerificationRequired}';
    final failure = _failed
        ? Text(
            l10n.webVerificationIncomplete,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          )
        : null;

    if (!_embedded) {
      return AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.webVerificationExternalInstructions),
              TextButton.icon(
                onPressed: _checking ? null : _openInBrowser,
                icon: const Icon(Icons.open_in_new),
                label: Text(l10n.webVerificationOpenBrowser),
              ),
              TextField(
                decoration: const InputDecoration(labelText: 'Cookie'),
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                enabled: !_checking,
                onChanged: (value) => _cookie = value,
              ),
              ?failure,
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: _checking ? null : _continue,
            child: Text(l10n.webVerificationContinue),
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
              subtitle: Text(l10n.webVerificationInstructions),
              trailing: IconButton(
                tooltip: l10n.webVerificationOpenBrowser,
                onPressed: _checking
                    ? null
                    : () => setState(() {
                        _embedded = false;
                        _failed = false;
                      }),
                icon: const Icon(Icons.open_in_new),
              ),
            ),
            if (_checking) const LinearProgressIndicator(),
            Expanded(
              child: InAppWebView(
                webViewEnvironment: widget.environment,
                initialUrlRequest: URLRequest(
                  url: WebUri(request.uri.toString()),
                ),
                initialSettings: InAppWebViewSettings(
                  useShouldOverrideUrlLoading: true,
                  supportMultipleWindows: false,
                ),
                onWebViewCreated: (controller) {
                  setState(() => _controller = controller);
                },
                shouldOverrideUrlLoading: (_, navigation) async {
                  final uri = navigation.request.url;
                  if (navigation.isForMainFrame == false &&
                      uri?.scheme == 'https') {
                    return NavigationActionPolicy.ALLOW;
                  }
                  return uri != null && request.site.allows(uri)
                      ? NavigationActionPolicy.ALLOW
                      : NavigationActionPolicy.CANCEL;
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
                    onPressed: _checking || _controller == null
                        ? null
                        : _continue,
                    child: Text(l10n.webVerificationContinue),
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
