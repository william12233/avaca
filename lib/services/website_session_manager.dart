import '../core/database.dart';
import '../models/scrape_source_settings.dart';
import 'website_verification.dart';

/// Shares a single verification prompt per site, including concurrent requests
/// from the lookup page, connection checks, and background jobs.
final class WebsiteSessionManager {
  WebsiteSessionManager._(this._db);

  static final _instances = Expando<WebsiteSessionManager>();

  static WebsiteSessionManager forDatabase(AppDatabase db) =>
      _instances[db] ??= WebsiteSessionManager._(db);

  final AppDatabase _db;
  WebsiteVerificationHandler? handler;
  final _pending = <WebsiteVerificationSite, Future<WebsiteSession?>>{};
  Future<void> _queue = Future<void>.value();

  WebsiteAccess forSite(WebsiteVerificationSite site) => WebsiteAccess(
    site: site,
    loadSession: () => _loadSession(site),
    saveSession: (session) => _db.setSetting(site.settingKey, session.encode()),
    verify: _verify,
  );

  Future<WebsiteSession?> _loadSession(WebsiteVerificationSite site) async {
    final session = WebsiteSession.decode(
      await _db.getSetting(site.settingKey),
    );
    if (session != null || site != WebsiteVerificationSite.fc2db) {
      return session;
    }

    // FC2DB settings written before the in-app verification flow are portable
    // to the new client on the same device.
    final legacy = await _db.getSetting(fc2DbCookieSetting);
    final old = WebsiteSession(cookieHeader: legacy ?? '');
    return old.usable ? old : null;
  }

  Future<WebsiteSession?> _verify(WebsiteVerification verification) {
    final source = verification.site;
    final pending = _pending[source];
    if (pending != null) {
      return verification.accessDenied
          ? pending.then((_) => _verify(verification))
          : pending;
    }
    final result = _queue.then((_) async {
      WebsiteSession? tested;
      final confirmed = await handler?.call(
        WebsiteVerification(
          site: source,
          uri: verification.uri,
          accessDenied: verification.accessDenied,
          matchesPage: verification.matchesPage,
          acceptPage: verification.acceptPage,
          finishWhenPageReady: verification.finishWhenPageReady,
          testSession: (candidate) async =>
              tested = await verification.testSession(candidate),
        ),
      );
      if (confirmed == null ||
          !identical(confirmed, tested) ||
          !confirmed.usable) {
        return null;
      }
      await _db.setSetting(source.settingKey, confirmed.encode());
      return confirmed;
    });
    final task = result.whenComplete(() {
      _pending.remove(source);
    });
    _pending[source] = task;
    _queue = task.then<void>((_) {}, onError: (Object _) {});
    return task;
  }
}
