import 'dart:convert';
import 'dart:io';

import 'package:avaca/core/database.dart';
import 'package:avaca/models/catalog_identity.dart';
import 'package:avaca/models/scrape_source_settings.dart';
import 'package:avaca/models/work.dart';
import 'package:avaca/models/work_scrape_options.dart';
import 'package:avaca/models/work_storage.dart';
import 'package:avaca/services/catalog/confirmed_catalog_source.dart';
import 'package:avaca/services/catalog/fc2_source.dart';
import 'package:avaca/services/data_transfer_service.dart';
import 'package:avaca/services/scrape/scrape_models.dart';
import 'package:avaca/services/scrape_job_repository.dart';
import 'package:avaca/services/website_session_manager.dart';
import 'package:avaca/services/website_verification.dart';
import 'package:avaca/services/works_scrape_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const databasePerformer = CatalogPerformer(
  source: ScrapeSourceId.fc2db,
  id: '3',
  name: 'FC2 Alias',
);
const communityPerformer = CatalogPerformer(
  source: ScrapeSourceId.fc2cmadb,
  id: '7',
  name: 'Other Alias',
);

void main() {
  sqfliteFfiInit();

  test(
    'resolves credits and exact names independently on the two FC2 sites',
    () async {
      final transport = MockClient((request) async {
        final uri = request.url;
        if (uri.host == 'fc2db.net') {
          expect(uri.path, '/work/110001/');
          return _structuredPage({
            '@type': 'VideoObject',
            'url': uri.toString(),
            'actor': [
              {'name': 'An Alias', 'url': 'https://fc2db.net/actress/3/'},
              {
                'name': 'Another performer',
                'url': 'https://fc2db.net/actress/9/',
              },
            ],
          });
        }
        if (uri.path == '/articles/110001') return http.Response('', 404);
        expect(uri.queryParameters['stype'], 'actress');
        final query = uri.queryParameters['keyword'];
        return _inertia('Search/Actress', {
          'actresses': {
            'data': [
              {'id': 11, 'name': 'Longer name than $query'},
              if (query == 'Card Name') {'id': 7, 'name': query},
            ],
            'last_page': 1,
          },
        });
      });
      final client = Fc2CatalogClient(client: transport);
      addTearDown(client.close);
      addTearDown(transport.close);
      final ids = await Future.wait([
        for (final source in fc2CatalogSources)
          client.resolvePerformer(
            source,
            names: ['Card Name', 'An Alias'],
            productIds: ['110001'],
          ),
      ]);
      expect(ids, ['3', '7']);
    },
  );

  test('refuses to select a same-name FC2 profile arbitrarily', () async {
    final transport = MockClient(
      (request) async => _inertia('Search/Actress', {
        'actresses': {
          'data': [
            {'id': 7, 'name': 'Name'},
            {'id': 8, 'name': 'Name'},
          ],
        },
      }),
    );
    final client = Fc2CatalogClient(client: transport);
    addTearDown(client.close);
    addTearDown(transport.close);
    await expectLater(
      client.resolvePerformer(
        ScrapeSourceId.fc2cmadb,
        names: ['Name'],
        productIds: [],
      ),
      throwsA(isA<CatalogSourceException>()),
    );
  });

  test(
    'creating an FC2 card saves one work and rolls back duplicate names',
    () async {
      final db = await _database();
      const code = 'FC2-PPV-110001';
      const details = ScrapeWorkDetails(
        source: ScrapeSourceId.fc2db,
        code: code,
        title: 'A work',
      );
      final service = WorksScrapeService(db: db, sources: const {});
      addTearDown(service.close);
      await service.saveFc2Work(
        details,
        newCardName: 'Selected name',
        selectedPerformerName: 'Credited name',
      );
      final card = (await db.getAllActresses()).single;
      final id = card['id'] as int;
      expect(card['name'], 'Selected name');
      expect((await db.getActressById(id))?['main_type'], 'FC2');
      expect((await db.getWorksForActress(id)).single['code'], code);
      expect(await db.getCatalogPerformers(id), isEmpty);
      expect(await db.getActressAliases(id), ['Credited name']);
      await expectLater(
        service.saveFc2Work(
          const ScrapeWorkDetails(
            source: ScrapeSourceId.fc2db,
            code: 'FC2-PPV-110002',
            title: 'Other work',
          ),
          newCardName: 'selected name',
        ),
        throwsA(isA<DuplicateActressNameException>()),
      );
      expect(await db.getAllActresses(), hasLength(1));
      expect(await db.getWorksForActress(id), hasLength(1));
      expect(await db.getUnidentifiedWorks(), isEmpty);
    },
  );

  test(
    'FC2CMADB checks distinct women and stops sampling when rate limited',
    () async {
      for (final secondStatus in [200, 429, 404]) {
        final requests = <String>[];
        final transport = MockClient((request) async {
          final path = request.url.path;
          return switch (path) {
            '/' => _inertia('Home', {
              'ranking': [
                {'video_id': '110001'},
              ],
            }),
            '/articles/110001' when request.headers.containsKey('x-inertia') =>
              _inertia('Articles/Show', {
                'actresses': [
                  for (final id in [1, 1, 2, 3, 4])
                    {'id': id, 'name': 'Performer $id'},
                ],
              }),
            '/articles/110001' => _inertia('Articles/Show', {
              'article': {'video_id': '110001'},
            }),
            '/actresses/1' || '/actresses/2' || '/actresses/3' => () {
              requests.add(path);
              if (path == '/actresses/1') return http.Response('', 403);
              if (path == '/actresses/3') return http.Response('', 404);
              if (secondStatus != 200) return http.Response('', secondStatus);
              return _inertia('Actresses/Show', {
                'actress': {'id': 2},
                'articles': {'data': []},
              });
            }(),
            _ => throw StateError('Unexpected request: $path'),
          };
        });
        final client = Fc2CatalogClient(client: transport);
        try {
          final check = client.checkConnection(ScrapeSourceId.fc2cmadb);
          switch (secondStatus) {
            case 200:
              await check;
            case 429:
              await expectLater(
                check,
                throwsA(
                  isA<CatalogSourceException>().having(
                    (e) => e.status,
                    'HTTP status',
                    429,
                  ),
                ),
              );
            default:
              await expectLater(
                check,
                throwsA(
                  isA<Fc2CommunitySamplesUnavailable>().having(
                    (e) => e.attempts.map((item) => item.uri.path).toList(),
                    'attempted pages',
                    ['/actresses/1', '/actresses/2', '/actresses/3'],
                  ),
                ),
              );
          }
          expect(requests, [
            '/actresses/1',
            '/actresses/2',
            if (secondStatus == 404) '/actresses/3',
          ]);
        } finally {
          client.close();
          transport.close();
        }
      }
    },
  );

  test(
    'FC2CMADB title search recovers only the exact missing number',
    () async {
      var searchRequests = 0;
      final transport = MockClient((request) async {
        if (request.url.path != '/search') return http.Response('', 404);
        final number = request.url.queryParameters['keyword'];
        expect(request.url.host, 'fc2cmadb.com');
        expect(request.url.queryParameters['stype'], 'title');
        searchRequests++;
        if (request.headers['x-inertia-partial-data'] == null) {
          return _inertia('Search/Title', {'keyword': number});
        }
        expect(request.headers['x-inertia-partial-data'], 'articles');
        return _inertia('Search/Title', {
          'articles': {
            'data': [
              {'video_id': '1100010', 'title': 'Similar number'},
              {'video_id': 110001, 'title': 'Exact match'},
            ],
          },
        });
      });
      final client = Fc2CatalogClient(client: transport);
      addTearDown(client.close);
      addTearDown(transport.close);
      final exact = await client.lookup(
        '110001',
        sources: [ScrapeSourceId.fc2cmadb],
      );
      expect(exact.work?.title, 'Exact match');
      expect(exact.work?.code, 'FC2-PPV-110001');
      expect(exact.work?.sourceUri?.path, '/search');
      expect(exact.performers, isEmpty);
      final missing = await client.lookup(
        '110002',
        sources: [ScrapeSourceId.fc2cmadb],
      );
      expect(missing.work, isNull);
      expect(searchRequests, 4);
    },
  );

  test(
    'FC2CMADB default test verifies a known page on a clean install',
    () async {
      final db = await _database();
      final manager = WebsiteSessionManager.forDatabase(db);
      final requests = <Uri>[];
      final transport = MockClient((request) async {
        final uri = request.url;
        requests.add(uri);
        if (request.headers['cookie'] != 'session=confirmed') {
          return http.Response('', 403);
        }
        return _inertia('Actresses/Show', {
          'actress': {'id': uri.pathSegments.last},
          'articles': {'data': []},
        });
      });
      addTearDown(transport.close);

      var prompts = 0;
      var exportSession = false;
      manager.handler = (verification) async {
        prompts++;
        expect(verification.finishWhenPageReady, isTrue);
        expect(
          verification.uri,
          Uri.https('fc2cmadb.com', '/actresses/12502', {'page': '1'}),
        );
        verification.acceptPage!((
          uri: verification.uri,
          heading: 'Test performer',
          data: null,
          links: ['https://fc2cmadb.com/articles/5017485'],
          emptyWorks: false,
        ));
        return exportSession
            ? verification.testSession(
                const WebsiteSession(cookieHeader: 'session=confirmed'),
              )
            : null;
      };

      final first = Fc2CatalogClient(
        client: transport,
        websiteAccess: manager.forSite,
      );
      addTearDown(first.close);
      expect(await first.checkCommunityConnection(), (
        performerId: '12502',
        backgroundReadable: false,
      ));
      expect(prompts, 1);
      expect(requests.every((uri) => uri.path == '/actresses/12502'), isTrue);

      exportSession = true;
      expect(await first.checkCommunityConnection(), (
        performerId: '12502',
        backgroundReadable: true,
      ));
      expect(prompts, 2);

      final reopened = Fc2CatalogClient(
        client: transport,
        websiteAccess: manager.forSite,
      );
      addTearDown(reopened.close);
      requests.clear();
      expect(
        await reopened.checkCommunityConnection(
          preferredId: '7',
          confirmedIds: ['8'],
        ),
        (performerId: '7', backgroundReadable: true),
      );
      expect(requests.single.path, '/actresses/7');
      expect(prompts, 2);
    },
  );

  test(
    'database upgrade removes old credentials and preserves StashDB works',
    () async {
      final db = await _database();
      await db.addActress(name: 'Western card', mainType: 'Western');
      final actressId = (await db.getAllActresses()).single['id'] as int;
      const oldWork = Work(
        code: 'STASHDB-11111111-0000-0000-0000-000000000001',
        title: 'Saved scene',
      );
      final workId = await db.upsertActressWork(
        actressId: actressId,
        work: oldWork,
      );
      const oldSources = ScrapeSourceSettings(
        worksSources: [ScrapeSourceId.stashdb],
      );
      await db.setSetting(
        scrapeSourceSettingsKey,
        oldSources.encode(asPreferences: true),
      );
      await db.setSetting('stashdb_api_key', 'private-test-token');
      await db.setSetting('website_session_stashdb', 'old-session');

      await db.close();
      await db.init();

      expect(await db.getSetting('stashdb_api_key'), isNull);
      expect(await db.getSetting('website_session_stashdb'), isNull);
      expect(
        ScrapeSourceSettings.decodePreferences(
          await db.getSetting(scrapeSourceSettingsKey),
        ).worksSources,
        [ScrapeSourceId.perverzija],
      );
      expect((await db.getWorkById(workId))?['code'], oldWork.code);
      expect(
        (await db.getWorksForActress(actressId)).single['title'],
        oldWork.title,
      );
    },
  );

  test(
    'FC2 lookup can use cast unique to either site and prefers official metadata',
    () async {
      final contactedHosts = <String>{};
      final client = Fc2CatalogClient(
        client: MockClient((request) async {
          contactedHosts.add(request.url.host);
          final id = request.url.pathSegments.lastWhere(
            (part) => part.isNotEmpty,
          );
          if (request.url.host == 'fc2db.net' && id == '110001') {
            return _structuredPage({
              '@type': 'VideoObject',
              'url': 'https://fc2db.net/work/$id/',
              'name': 'Community title',
              'duration': '01:54:51',
              'publisher': {'name': 'Database seller'},
              'actor': [
                {'name': '別名', 'url': 'https://fc2db.net/actress/3/'},
              ],
            });
          }
          if (request.url.host == 'fc2cmadb.com' && id == '110002') {
            if (request.headers['x-inertia-partial-data'] == 'actresses') {
              expect(request.headers['x-inertia-version'], 'test-version');
              return http.Response(
                jsonEncode({
                  'component': 'Articles/Show',
                  'props': {
                    'actresses': [
                      {'id': 7, 'name': 'Other Alias'},
                      {'id': 8, 'name': 'Co-star'},
                    ],
                  },
                }),
                200,
              );
            }
            return _inertia('Articles/Show', {
              'article': {'video_id': id, 'title': 'Secondary title'},
            });
          }
          if (request.url.host == 'adult.contents.fc2.com') {
            return _structuredPage({
              '@type': 'Product',
              'sku': id,
              'name': 'Publisher title',
              'brand': {'name': 'Studio'},
              'offers': {
                'seller': {'name': 'Official seller'},
              },
              'image': {
                'url': 'https://storage202000.contents.fc2.com/file/cover.jpg',
              },
            });
          }
          return http.Response('', 404);
        }),
      );
      addTearDown(client.close);
      final primary = await client.lookup('110001');
      expect(primary.work?.title, 'Publisher title');
      expect(primary.work?.publisher, 'Official seller');
      expect(primary.work?.durationMinutes, 115);
      expect(primary.work?.fieldSources['publisher']?.source, 'fc2');
      expect(primary.work?.fieldSources['duration_minutes']?.source, 'fc2db');
      expect(primary.work?.fieldSources['title']?.source, 'fc2');
      expect(
        primary.work?.imageUris.single.host,
        'storage202000.contents.fc2.com',
      );
      expect(primary.performers.single.name, '別名');
      expect(primary.performers.single.source, ScrapeSourceId.fc2db);
      expect(primary.unavailableSources, isEmpty);
      final secondary = await client.lookup('110002');
      expect(secondary.work?.code, 'FC2-PPV-110002');
      expect(secondary.performers.map((person) => person.id), ['7', '8']);
      expect(secondary.work?.performers?.map((person) => person.name), [
        'Other Alias',
        'Co-star',
      ]);
      expect(secondary.unavailableSources, isEmpty);
      final uncredited = await client.lookup('110003');
      expect(uncredited.work?.title, 'Publisher title');
      expect(uncredited.performers, isEmpty);
      expect(uncredited.unavailableSources, isEmpty);

      contactedHosts.clear();
      final selected = await client.lookup(
        '110001',
        sources: const [ScrapeSourceId.fc2db],
      );
      expect(selected.performers.single.source, ScrapeSourceId.fc2db);
      expect(contactedHosts, {'fc2db.net', 'adult.contents.fc2.com'});
    },
  );

  test(
    'FC2DB age confirmation is actionable and its session stays on that site',
    () async {
      final transport = MockClient((request) async {
        final cookie = request.headers['cookie'];
        if (request.url.host == 'fc2db.net') {
          if (cookie == null) {
            return http.Response('<form action="/__verify_age__"></form>', 200);
          }
          expect(cookie, 'fc2db_age=session-test');
          if (request.url.path == '/actress/') {
            return http.Response(
              '<main><a href="/actress/3/">Confirmed profile</a></main>',
              200,
            );
          }
          if (request.url.path == '/actress/3/') {
            return http.Response(
              '<main><h1>Confirmed profile</h1></main>',
              200,
            );
          }
          return _structuredPage({
            '@type': 'VideoObject',
            'url': 'https://fc2db.net/work/110001/',
            'name': 'Title',
          });
        }
        expect(cookie, isNull);
        return http.Response('', 404);
      });
      addTearDown(transport.close);
      final gated = Fc2CatalogClient(client: transport);
      final verified = Fc2CatalogClient(
        client: transport,
        fc2DbCookieHeader: 'fc2db_age=session-test',
      );
      addTearDown(gated.close);
      addTearDown(verified.close);
      final blocked = await gated.lookup('110001');
      expect(blocked.needsAgeConfirmation, isTrue);
      expect(blocked.unavailableSources, ['FC2DB']);
      final available = await verified.lookup('110001');
      expect(available.needsAgeConfirmation, isFalse);
      expect(available.work?.title, 'Title');
      await expectLater(
        gated.checkConnection(ScrapeSourceId.fc2db),
        throwsA(isA<Fc2DbAgeConfirmationRequired>()),
      );
      await verified.checkConnection(ScrapeSourceId.fc2db);
    },
  );

  test(
    'FC2CMADB opens the denied works page and saves only a session that can read it',
    () async {
      final db = await _database();
      final manager = WebsiteSessionManager.forDatabase(db);
      const site = WebsiteVerificationSite.fc2cmadb;
      final worksUri = Uri.https('fc2cmadb.com', '/actresses/7', {'page': '1'});
      var publiclyReadable = false;
      var deferredReads = 0;
      final transport = MockClient((request) async {
        return switch (request.url.path) {
          '/' => _inertia('Home', {
            'ranking': [
              {'video_id': '110001'},
            ],
          }),
          '/articles/110001'
              when request.headers['x-inertia-partial-data'] != null =>
            _inertia('Articles/Show', {
              'actresses': [
                {'id': 7, 'name': 'A performer'},
              ],
            }),
          '/articles/110001' => _inertia('Articles/Show', {
            'article': {'video_id': '110001'},
          }),
          '/actresses/7' => () {
            expect(request.url, worksUri);
            final cookie = request.headers['cookie'];
            if (cookie == 'access=allowed' ||
                cookie == 'access=header-only' ||
                (cookie == null && publiclyReadable)) {
              if (request.headers['x-inertia'] == 'true') {
                deferredReads++;
                expect(request.headers['x-inertia-version'], 'test-version');
                expect(
                  request.headers['x-inertia-partial-component'],
                  'Actresses/Show',
                );
                expect(request.headers['x-inertia-partial-data'], 'articles');
                if (cookie == 'access=header-only') {
                  return http.Response('', 403);
                }
                return _inertia('Actresses/Show', {
                  'articles': {
                    'current_page': 1,
                    'data': [
                      {'video_id': '5017485'},
                    ],
                  },
                });
              }
              return _inertia('Actresses/Show', {
                'actress': {'id': 7},
              });
            }
            if (cookie == 'access=other-page') return _inertia('Home', {});
            return http.Response('', 403);
          }(),
          _ => http.Response('', 404),
        };
      });
      addTearDown(transport.close);
      final client = Fc2CatalogClient(
        client: transport,
        websiteAccess: manager.forSite,
      );
      addTearDown(client.close);
      var prompts = 0;
      var allow = false;
      manager.handler = (verification) async {
        prompts++;
        expect(verification.site, site);
        expect(verification.uri, worksUri);
        expect(verification.accessDenied, isTrue);
        if (publiclyReadable) return null;
        for (final cookie in [
          'access=denied',
          'access=other-page',
          'access=header-only',
        ]) {
          expect(
            await verification.testSession(
              WebsiteSession(cookieHeader: cookie),
            ),
            isNull,
          );
        }
        return allow
            ? verification.testSession(
                const WebsiteSession(cookieHeader: 'access=allowed'),
              )
            : null;
      };

      final result = await client
          .checkConnection(ScrapeSourceId.fc2cmadb)
          .then<Fc2CommunitySamplesUnavailable>(
            (_) => fail('The performer works request should be denied.'),
            onError: (Object error) => error as Fc2CommunitySamplesUnavailable,
          );
      final denial = result.attempts.single;
      expect(denial.status, 403);
      expect(denial.uri, worksUri);
      expect(prompts, 0);
      await expectLater(
        client.recheckCommunityWorks(denial),
        throwsA(same(denial)),
      );
      expect(await db.getSetting(site.settingKey), isNull);

      publiclyReadable = true;
      expect(await client.recheckCommunityWorks(denial), isTrue);
      expect(await db.getSetting(site.settingKey), isNull);
      publiclyReadable = false;

      allow = true;
      expect(await client.recheckCommunityWorks(denial), isTrue);
      expect(prompts, 3);
      expect(
        WebsiteSession.decode(
          await db.getSetting(site.settingKey),
        )?.cookieHeader,
        'access=allowed',
      );

      final fresh = Fc2CatalogClient(
        client: transport,
        websiteAccess: manager.forSite,
      );
      addTearDown(fresh.close);
      await fresh.checkConnection(ScrapeSourceId.fc2cmadb);
      final profile = await fresh.profile(ScrapeSourceId.fc2cmadb, '7', 1);
      expect(profile.details.single.code, 'FC2-PPV-5017485');
      expect(prompts, 3);
      expect(deferredReads, greaterThanOrEqualTo(4));
    },
  );

  test(
    'FC2CMADB can import the same performer page visible only in WebView',
    () async {
      final db = await _database();
      final manager = WebsiteSessionManager.forDatabase(db);
      const source = ScrapeSourceId.fc2cmadb;
      var status = 403;
      var prompts = 0;
      final requests = <String>[];
      final transport = MockClient((request) async {
        requests.add(request.url.path);
        return request.url.path == '/actresses/7'
            ? http.Response('', status)
            : _inertia('Home', {'ranking': []});
      });
      addTearDown(transport.close);
      final client = Fc2CatalogClient(
        client: transport,
        websiteAccess: manager.forSite,
      );
      addTearDown(client.close);
      manager.handler = (request) async {
        prompts++;
        final firstPage = request.uri.queryParameters['page'] == '1';
        final snapshot = (
          uri: firstPage ? request.uri.replace(query: '') : request.uri,
          data: firstPage
              ? jsonEncode({
                  'component': 'Actresses/Show',
                  'props': {
                    'actress': {'id': 7, 'name': 'Confirmed performer'},
                    'articles': {
                      'current_page': 1,
                      'last_page': 2,
                      'data': [
                        {'video_id': '5017485'},
                      ],
                    },
                  },
                })
              : jsonEncode({
                  'component': 'Error',
                  'url': '/actresses/7?page=2',
                  'props': {'status': 403},
                }),
          heading: 'Confirmed performer',
          emptyWorks: false,
          links: [
            'https://fc2cmadb.com/articles/5017291',
            'https://other.example/articles/9999',
            'https://fc2cmadb.com/actresses/8?page=3',
          ],
        );
        final other = (
          uri: snapshot.uri.replace(path: '/actresses/8'),
          data: snapshot.data,
          heading: snapshot.heading,
          links: snapshot.links,
          emptyWorks: false,
        );
        expect(request.matchesPage!(other), isFalse);
        request.acceptPage!(other);
        expect(request.matchesPage!(snapshot), isTrue);
        request.acceptPage!(snapshot);
        expect(
          await request.testSession(
            const WebsiteSession(cookieHeader: 'access=denied'),
          ),
          isNull,
        );
        return null;
      };

      final sampleFailure = await client
          .checkConnection(source, confirmedCommunityIds: ['7'])
          .then<Fc2CommunitySamplesUnavailable>(
            (_) => fail('Background request should remain denied'),
            onError: (Object e) => e as Fc2CommunitySamplesUnavailable,
          );
      expect(requests.first, '/actresses/7');
      expect(
        await client.recheckCommunityWorks(sampleFailure.attempts.single),
        isFalse,
      );
      final first = await client.profile(source, '7', 1, allowBrowser: true);
      expect(first.name, 'Confirmed performer');
      expect(first.details.single.code, 'FC2-PPV-5017485');
      expect(first.page.nextPage, 2);
      final second = await client.profile(source, '7', 2, allowBrowser: true);
      expect(second.details.single.code, 'FC2-PPV-5017291');
      expect(second.page.nextPage, isNull);
      expect(
        await db.getSetting(WebsiteVerificationSite.fc2cmadb.settingKey),
        isNull,
      );
      for (status in [404, 429]) {
        await expectLater(
          client.profile(source, '7', 1, allowBrowser: true),
          throwsA(
            isA<CatalogSourceException>().having(
              (e) => e.status,
              'HTTP status',
              status,
            ),
          ),
        );
      }
      expect(prompts, 3);
    },
  );

  test(
    'FC2 catalog unions both sites, keeps the legacy work, and retries partial pages',
    () async {
      final db = await _database();
      await db.addActress(name: 'Studio Name', mainType: '有碼');
      final id = (await db.getAllActresses()).single['id'] as int;
      await db.replaceActressAliases(actressId: id, aliases: ['FC2 Alias']);
      expect(await db.findCatalogCardCandidates(['FC2 Alias']), {id});
      await db.confirmCatalogPerformers(
        actressId: id,
        actressName: 'Studio Name',
        performers: [databasePerformer, communityPerformer],
      );
      expect(await db.getActressAliases(id), ['FC2 Alias', 'Other Alias']);
      expect((await db.getActressById(id))?['main_type'], '有碼,FC2');
      final legacyId = await db.upsertActressWork(
        actressId: id,
        work: const Work(code: 'FC2-110002', title: 'Saved legacy work'),
      );
      await db.upsertActressWork(
        actressId: id,
        work: const Work(code: 'ABC-123', title: 'Studio catalog entry'),
      );

      var block = true;
      final transport = MockClient((request) async {
        final url = request.url;
        if (url.host == 'fc2db.net') {
          if (url.path == '/work/110001/') {
            return _structuredPage({
              '@type': 'VideoObject',
              'url': url.toString(),
              'name': 'Database work',
              'duration': '01:02:03',
              'publisher': {'name': 'Database seller'},
              'actor': {
                'name': 'New credited name',
                'url': 'https://fc2db.net/actress/3/',
              },
            });
          }
          if (url.path.startsWith('/work/')) return http.Response('', 404);
          final ids = url.queryParameters['wpage'] == '2'
              ? ['110003']
              : ['110001', '110002'];
          return http.Response('''
          <main><h1>FC2 Alias</h1>
          ${ids.map((id) => '<a href="/work/$id/"><span class="line-clamp-2">Title $id</span></a>').join()}
          ${url.queryParameters['wpage'] == '2' ? '' : '<a class="page-numbers" href="/actress/3/?wpage=2">2</a>'}
          </main>
        ''', 200);
        }
        if (url.host == 'fc2cmadb.com') {
          if (url.path == '/articles/110002') {
            if (request.headers['x-inertia-partial-data'] == 'actresses') {
              return _inertia('Articles/Show', {
                'actresses': [
                  {'id': 7, 'name': 'Community credit'},
                  {'id': 8, 'name': 'Unregistered co-star'},
                ],
              });
            }
            return _inertia('Articles/Show', {
              'article': {
                'video_id': '110002',
                'title': 'Source title 110002',
                'writer': {'name': 'Community seller'},
              },
            });
          }
          if (url.path.startsWith('/articles/') || url.path == '/search') {
            return http.Response('', 404);
          }
          final second = url.queryParameters['page'] == '2';
          if (second && block) return http.Response('', 403);
          return _inertia('Actresses/Show', {
            'actress': {'id': 7, 'name': 'Other Alias'},
            'articles': {
              'last_page': 2,
              'data': [
                for (final id in second ? ['110005'] : ['110002', '110004'])
                  {
                    'video_id': id,
                    'title': 'Community title $id',
                    if (id == '110002') 'duration': 1020,
                  },
              ],
            },
          });
        }
        return http.Response('', 404);
      });
      addTearDown(transport.close);
      Future<WorksScrapeResult> run() async {
        final service = WorksScrapeService(
          db: db,
          sources: {
            for (final performer in [databasePerformer, communityPerformer])
              performer.source: Fc2Source(
                Fc2CatalogClient(client: transport),
                performer.source,
                performer.id,
              ),
          },
          javBusDetailDelay: Duration.zero,
        );
        try {
          return await service.scrape(
            actressId: id,
            actressName: 'Studio Name',
            options: const WorkScrapeOptions(syncDetails: false),
            sourceSettings: const ScrapeSourceSettings(
              worksSources: fc2CatalogSources,
              confirmedPerformers: {
                ScrapeSourceId.fc2db: '3',
                ScrapeSourceId.fc2cmadb: '7',
              },
            ),
          );
        } finally {
          service.close();
        }
      }

      final first = await run();
      expect(first.partialSuccess, isTrue);
      expect(
        first.sourceResults[ScrapeSourceId.fc2cmadb]?.state,
        ScrapeSourceRunState.partial,
      );
      expect(first.saved, 4);
      expect(await db.getWorkCountForActress(id), 5);
      block = false;
      final retry = await run();
      expect(retry.partialSuccess, isFalse);
      final works = await db.getWorksForActress(id);
      expect(
        works.map((work) => work['code']),
        unorderedEquals([
          'ABC-123',
          'FC2-110002',
          'FC2-PPV-110001',
          'FC2-PPV-110003',
          'FC2-PPV-110004',
          'FC2-PPV-110005',
        ]),
      );
      final merged = await db.getWorkById(legacyId);
      expect(merged?['title'], 'Saved legacy work');
      expect(merged?['duration_minutes'], 17);
      expect(merged?['publisher'], 'Community seller');
      final communityCast = (merged?['performers'] as List).cast<Map>();
      expect(communityCast.map((row) => row['name']), [
        'Community credit',
        'Unregistered co-star',
      ]);
      expect(communityCast.first['actress_id'], id);
      expect(communityCast.last['actress_id'], isNull);

      final databaseWorkId =
          works.singleWhere((row) => row['code'] == 'FC2-PPV-110001')['id']
              as int;
      final databaseWork = await db.getWorkById(
        databaseWorkId,
        currentActressId: id,
      );
      expect(databaseWork?['publisher'], 'Database seller');
      expect(databaseWork?['duration_minutes'], 63);
      final databaseCast = (databaseWork?['performers'] as List).cast<Map>();
      expect(databaseCast.single['name'], 'New credited name');
      expect(databaseCast.single['actress_id'], id);
      final provenance = await ScrapeJobRepository(
        db: db,
      ).listWorkProvenance(legacyId);
      expect(
        provenance
            .singleWhere((field) => field.field == 'duration_minutes')
            .source,
        'fc2cmadb',
      );
    },
  );

  test(
    'unidentified works and confirmed profiles survive backup and reassignment',
    () async {
      final source = await _database();
      final target = await _database();
      final id = await source.confirmCatalogPerformers(
        actressName: 'Studio Name',
        performers: [databasePerformer],
      );
      final workId = await source.upsertUnidentifiedFc2Work(
        work: const Work(code: 'FC2-PPV-110001', title: 'Uncredited work'),
      );
      await source.updateWorkStorage(
        workId: workId,
        record: const WorkStorageRecord(
          storageOptions: {WorkStorageOption.original},
        ),
      );
      await source.setSetting('stashdb_api_key', 'private-test-token');
      final exported = await DataTransferService(db: source).buildExport();
      final imported = await DataTransferService(
        db: target,
      ).importArchive(bytes: exported.bytes);
      expect(imported.succeeded, isTrue);
      final actressId = (await target.getAllActresses()).single['id'] as int;
      expect(
        await target.getCatalogPerformerOwner(databasePerformer),
        actressId,
      );
      expect(await target.getSetting('stashdb_api_key'), isNull);
      final unresolved = (await target.getUnidentifiedWorks()).single;
      final assigned = unresolved['id'] as int;
      await target.assignUnidentifiedWork(assigned, actressId);
      expect(await target.getUnidentifiedWorks(), isEmpty);
      final work = (await target.getWorksForActress(actressId)).single;
      expect(work['id'], assigned);
      expect(work['storage_original'], 1);
      await source.assignUnidentifiedWork(workId, id);
      expect(await source.getUnidentifiedWorks(), isEmpty);
    },
  );

  test(
    'catalog and Japanese jobs have independent active queue entries',
    () async {
      final db = await _database();
      await db.addActress(name: 'Studio Name');
      final id = (await db.getAllActresses()).single['id'] as int;
      final repository = ScrapeJobRepository(db: db);
      Future<String> create(ScrapeSourceSettings settings) async {
        final job = await repository.create(
          actressId: id,
          actressName: 'Studio Name',
          optionsSnapshot: '{}',
          sourceSettingsSnapshot: settings.encode(),
          rulesVersionSnapshot: 'test',
          rulesSnapshot: '{}',
        );
        return job.id;
      }

      final japanese = await create(const ScrapeSourceSettings());
      const settings = ScrapeSourceSettings(
        worksSources: [ScrapeSourceId.fc2db],
        confirmedPerformers: {ScrapeSourceId.fc2db: '3'},
      );
      final fc2 = await create(settings);
      expect(fc2, isNot(japanese));
      expect(await create(settings), fc2);
      const discovered = ScrapeSourceSettings(
        worksSources: [ScrapeSourceId.fc2db],
      );
      final discoveredFc2 = await create(discovered);
      expect(discoveredFc2, isNot(japanese));
      expect(await create(discovered), discoveredFc2);
    },
  );
}

Future<AppDatabase> _database() async {
  final folder = await Directory.systemTemp.createTemp('avaca_catalog_');
  final db = AppDatabase.forTesting(
    baseDir: folder.path,
    databaseFactory: databaseFactoryFfi,
  );
  await db.init();
  addTearDown(() async {
    await db.close();
    await folder.delete(recursive: true);
  });
  return db;
}

http.Response _structuredPage(Map<String, Object?> value) =>
    http.Response.bytes(
      utf8.encode(
        '<script type="application/ld+json">${jsonEncode(value)}</script>',
      ),
      200,
      headers: {'Content-Type': 'text/html; charset=utf-8'},
    );

http.Response _inertia(
  String component,
  Map<String, Object?> props,
) => http.Response(
  '<script type="application/json" data-page="app">${jsonEncode({'component': component, 'version': 'test-version', 'props': props})}</script>',
  200,
);
