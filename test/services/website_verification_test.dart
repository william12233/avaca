import 'dart:io';

import 'package:avaca/core/database.dart';
import 'package:avaca/services/http_safety.dart';
import 'package:avaca/services/website_session_manager.dart';
import 'package:avaca/services/website_verification.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test(
    'verifies one time, retries simultaneous requests, and restores the session after reopening',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'avaca_site_verification_',
      );
      addTearDown(() => directory.delete(recursive: true));
      AppDatabase database() => AppDatabase.forTesting(
        baseDir: directory.path,
        databaseFactory: databaseFactoryFfi,
      );

      const site = WebsiteVerificationSite.fc2db;
      final uri = Uri.https('fc2db.net', '/actress/3/');
      final client = MockClient((request) async {
        final cookie = request.headers['cookie'];
        if (cookie != 'age=confirmed' && cookie != 'age=renewed') {
          return http.Response('<form action="/__verify_age__"></form>', 200);
        }
        expect(request.headers['user-agent'], 'Test WebView');
        return http.Response(
          '<main>Verified catalog</main>',
          200,
          headers: {
            if (request.url.path == '/renew')
              'set-cookie': 'age=renewed; Path=/; Secure',
          },
        );
      });
      addTearDown(client.close);

      SafeHttpFetcher fetcher(AppDatabase db) => SafeHttpFetcher(
        client: client,
        allowedHosts: site.hosts,
        websiteAccess: WebsiteSessionManager.forDatabase(db).forSite(site),
      );

      var promptCount = 0;
      final source = database();
      try {
        await source.init();
        final manager = WebsiteSessionManager.forDatabase(source);
        manager.handler = (request) async {
          promptCount++;
          expect(request.site, site);
          expect(request.uri, uri);
          expect(
            await request.testSession(
              const WebsiteSession(cookieHeader: 'age=invalid'),
            ),
            isNull,
          );
          expect(await source.getSetting(site.settingKey), isNull);
          return request.testSession(
            const WebsiteSession(
              cookieHeader: 'age=confirmed',
              userAgent: 'Test WebView',
            ),
          );
        };

        final transport = fetcher(source);
        await Future.wait([transport.get(uri), transport.get(uri)]);
        expect(promptCount, 1);
        await transport.get(uri.replace(path: '/renew'));
        expect(
          WebsiteSession.decode(
            await source.getSetting(site.settingKey),
          )?.cookieHeader,
          'age=renewed',
        );
      } finally {
        await source.close();
      }

      final reopened = database();
      addTearDown(reopened.close);
      await reopened.init();
      WebsiteSessionManager.forDatabase(reopened).handler = (_) {
        fail('The saved session should be reused.');
      };
      final response = await fetcher(reopened).get(uri);
      expect(response.statusCode, 200);
      expect(promptCount, 1);
    },
  );

  test(
    'offers a detected browser challenge once, and reports plain access denials',
    () async {
      var prompts = 0;
      const site = WebsiteVerificationSite.fc2cmadb;
      final client = MockClient((request) async {
        if (request.url.path == '/challenge') {
          return http.Response(
            'Challenge',
            403,
            headers: {'cf-mitigated': 'challenge'},
          );
        }
        return http.Response('Forbidden', 403);
      });
      addTearDown(client.close);

      final transport = SafeHttpFetcher(
        client: client,
        allowedHosts: site.hosts,
        websiteAccess: WebsiteAccess(
          site: site,
          loadSession: () async => null,
          saveSession: (_) async =>
              fail('A declined challenge should not be saved.'),
          verify: (_) async {
            prompts++;
            return null;
          },
        ),
      );

      final blocked = await transport.get(
        Uri.https('fc2cmadb.com', '/actresses/7'),
      );
      expect(blocked.statusCode, 403);
      expect(prompts, 0);
      for (var attempt = 0; attempt < 2; attempt++) {
        await expectLater(
          transport.get(Uri.https('fc2cmadb.com', '/challenge')),
          throwsA(isA<WebsiteVerificationRequiredException>()),
        );
      }
      expect(prompts, 1);
    },
  );

  test('a verified session can return a missing product', () async {
    const site = WebsiteVerificationSite.fc2db;
    final client = MockClient(
      (request) async => request.headers['cookie'] == 'age=confirmed'
          ? http.Response('Product not found', 404)
          : http.Response('<form action="/__verify_age__"></form>', 200),
    );
    addTearDown(client.close);
    final transport = SafeHttpFetcher(
      client: client,
      allowedHosts: site.hosts,
      websiteAccess: WebsiteAccess(
        site: site,
        loadSession: () async => null,
        saveSession: (_) async {},
        verify: (request) => request.testSession(
          const WebsiteSession(cookieHeader: 'age=confirmed'),
        ),
      ),
    );
    final response = await transport.get(
      Uri.https('fc2db.net', '/work/120001/'),
    );
    expect(response.statusCode, 404);
  });
}
