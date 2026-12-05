import 'dart:convert';
import 'dart:io';

import 'package:avaca/core/database.dart';
import 'package:avaca/models/scrape_source_settings.dart';
import 'package:avaca/models/work_scrape_options.dart';
import 'package:avaca/services/catalog/catalog_image.dart';
import 'package:avaca/services/catalog/fc2_source.dart';
import 'package:avaca/services/catalog/public_western_catalog.dart';
import 'package:avaca/services/works_scrape_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as image;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

http.Response _json(Object data) => http.Response(jsonEncode(data), 200);

http.Response _png(int width, int height) => http.Response.bytes(
  image.encodePng(image.Image(width: width, height: height)),
  200,
);

void main() {
  sqfliteFfiInit();

  test(
    'FC2 single work offers an exact original and a larger alternate source',
    () async {
      const thumb =
          'https://contents-thumbnail2.fc2.com/w276/storage202000.contents.fc2.com/cover.png';
      const original = 'https://storage202000.contents.fc2.com/cover.png';
      const alternate = 'https://img.fc2db.net/cover.png';
      http.Response respond(http.Request request) => switch (request.url.host) {
        'fc2cmadb.com' => _json({
          'component': 'Articles/Show',
          'version': 'test',
          'props': {
            'article': {
              'video_id': '1001',
              'title': 'Work',
              'image_url': thumb,
            },
            'actresses': [],
          },
        }),
        'fc2db.net' => http.Response('''<script type="application/ld+json">
        {"@type":"VideoObject","url":"https://fc2db.net/work/1001/","thumbnailUrl":"$alternate"}
        </script>''', 200),
        'contents-thumbnail2.fc2.com' => _png(28, 28),
        'img.fc2db.net' => _png(180, 120),
        _ => http.Response('', 404),
      };
      await http.runWithClient(() async {
        final client = Fc2CatalogClient();
        addTearDown(client.close);
        final lookup = await client.lookup(
          '1001',
          sources: [ScrapeSourceId.fc2cmadb],
          includeOtherCovers: true,
        );
        expect(lookup.work?.imageUris.map((uri) => uri.toString()), [
          original,
          thumb,
          alternate,
        ]);
        final image = await bestCatalogImage(lookup.work!.imageUris);
        expect(image?.dimensions, (width: 180, height: 120));
      }, () => MockClient((request) async => respond(request)));
    },
  );

  test(
    'FC2CMADB portrait wins over larger FC2DB portrait and falls back when unavailable',
    () async {
      final folder = await Directory.systemTemp.createTemp(
        'avaca_fc2_portrait_',
      );
      final db = AppDatabase.forTesting(
        baseDir: folder.path,
        databaseFactory: databaseFactoryFfi,
      );
      await db.init();
      addTearDown(() async {
        await db.close();
        await folder.delete(recursive: true);
      });
      const database = ScrapeSourceId.fc2db;
      const community = ScrapeSourceId.fc2cmadb;
      const settings = ScrapeSourceSettings(
        worksSources: [database, community],
        confirmedPerformers: {database: '3', community: '7'},
      );
      for (final scenario in ['valid', 'placeholder', 'blocked', 'bad-image']) {
        final actressName = 'Portrait $scenario';
        await db.addActress(name: actressName, mainType: 'FC2');
        final actress = (await db.getAllActresses()).singleWhere(
          (row) => row['name'] == actressName,
        );
        final actressId = actress['id'] as int;
        http.Response respond(http.Request request) {
          final uri = request.url;
          if (uri.host == 'fc2db.net' && uri.path == '/actress/3/') {
            return http.Response('''
              <main><h1>$actressName</h1>
                <img class="w-24 h-24 rounded-full object-cover" src="https://img.fc2db.net/photo.png">
                <a href="/work/110001/"><span class="line-clamp-2">Work</span></a>
              </main>
            ''', 200);
          }
          if (uri.host == 'fc2cmadb.com' && uri.path == '/actresses/7') {
            if (scenario == 'blocked') return http.Response('', 403);
            return _json({
              'component': 'Actresses/Show',
              'props': {
                'actress': {
                  'id': 7,
                  'name': actressName,
                  'image_url': scenario == 'placeholder'
                      ? '/images/no-image.png'
                      : '/storage/portrait.png',
                },
                'articles': {'data': [], 'last_page': 1},
              },
            });
          }
          if (uri.host == 'img.fc2db.net') return _png(80, 82);
          if (uri.path == '/storage/portrait.png') {
            return scenario == 'bad-image'
                ? http.Response('not an image', 200)
                : _png(22, 25);
          }
          return http.Response('', 404);
        }

        await http.runWithClient(() async {
          final service = WorksScrapeService(
            db: db,
            sources: {
              database: Fc2Source(Fc2CatalogClient(), database, '3'),
              community: Fc2Source(Fc2CatalogClient(), community, '7'),
            },
          );
          try {
            final result = await service.scrape(
              actressId: actressId,
              actressName: actressName,
              options: const WorkScrapeOptions(syncDetails: false),
              sourceSettings: settings,
            );
            expect(
              result.actressImageDimensions,
              scenario == 'valid'
                  ? (width: 22, height: 25)
                  : (width: 80, height: 82),
              reason: scenario,
            );
          } finally {
            service.close();
          }
        }, () => MockClient((request) async => respond(request)));
      }
    },
  );

  test(
    'keyless works and confirmed portraits import native images without replacing larger files',
    () async {
      final folder = await Directory.systemTemp.createTemp(
        'avaca_catalog_images_',
      );
      final db = AppDatabase.forTesting(
        baseDir: folder.path,
        databaseFactory: databaseFactoryFfi,
      );
      await db.init();
      addTearDown(() async {
        await db.close();
        await folder.delete(recursive: true);
      });
      await db.addActress(name: 'Example Performer', mainType: 'Western');
      final actressId = (await db.getAllActresses()).single['id'] as int;
      const cover = 'https://tube.perverzija.com/cover.png';
      const portrait = 'https://db.perverzija.com/small.png';
      const bigPortrait = 'https://cdn.theporndb.net/portrait.png';
      var largerImagesAvailable = true;
      var coverRequests = 0;
      final fetchedPages = <String?>[];
      http.Response respond(http.Request request) {
        expect(request.headers['apikey'], isNull);
        expect(request.headers['authorization'], isNull);
        final uri = request.url;
        switch (uri.path) {
          case '/v1/performers':
            return _json({
              'data': [
                {'slug': 'example', 'name': 'Example Performer'},
              ],
            });
          case '/api/v1/performers':
            return _json({
              'results': [
                {'slug': 'confirmed-example', 'name': 'Example Performer'},
              ],
            });
          case '/v1/performers/example':
            return _json({
              'data': {'slug': 'example', 'image': portrait},
            });
          case '/api/v1/performers/confirmed-example':
            return _json({'slug': 'confirmed-example', 'image': bigPortrait});
          case '/v1/performers/example/scenes':
            final page = uri.queryParameters['page'];
            fetchedPages.add(page);
            return _json({
              'meta': {'page': int.parse(page!), 'pages': 2},
              'data': [
                {
                  'id': page == '1' ? 41 : 42,
                  'title': 'Example work $page',
                  'cover': page == '1' ? cover : null,
                  'urls': {
                    'page': 'https://db.perverzija.com/scene/test-$page',
                  },
                },
              ],
            });
          case '/small.png':
            return _png(32, 48);
          case '/portrait.png':
            return largerImagesAvailable
                ? _png(96, 128)
                : http.Response('', 429);
          case '/cover.png':
            coverRequests++;
            return largerImagesAvailable ? _png(192, 108) : _png(28, 16);
          default:
            return http.Response('', 404);
        }
      }

      await http.runWithClient(() async {
        final pvCheck = PublicWesternCatalogClient(perverzijaSource);
        final aeCheck = PublicWesternCatalogClient(adultEmbedSource);
        try {
          final sample = await pvCheck.checkConnection();
          expect(sample.portrait.dimensions, (width: 32, height: 48));
          expect(sample.cover?.dimensions, (width: 192, height: 108));
          final alternative = await aeCheck.checkConnection();
          expect(alternative.portrait.dimensions, (width: 96, height: 128));
          expect(alternative.cover, isNull);
          fetchedPages.clear();
          coverRequests = 0;
        } finally {
          pvCheck.close();
          aeCheck.close();
        }

        Future<WorksScrapeResult> run({bool replacePortrait = false}) async {
          final api = PublicWesternCatalogClient(perverzijaSource);
          final people = await api.search('Example');
          expect(people.single.id, 'example');
          final service = WorksScrapeService(
            db: db,
            sources: {perverzijaSource: PerverzijaSource(api, 'example')},
          );
          try {
            return await service.scrape(
              actressId: actressId,
              actressName: 'Example Performer',
              options: WorkScrapeOptions(
                syncDetails: false,
                replaceActressImage: replacePortrait,
                fillMissingOnly: false,
              ),
              sourceSettings: const ScrapeSourceSettings(
                worksSources: [perverzijaSource],
                confirmedPerformers: {
                  perverzijaSource: 'example',
                  adultEmbedSource: 'confirmed-example',
                },
              ),
            );
          } finally {
            service.close();
          }
        }

        final first = await run();
        expect(first.saved, 2);
        expect(first.actressImageDimensions, (width: 96, height: 128));
        expect(first.imageFailures.single.code, 'PVDB-42');
        expect(first.imageFailures.single.missingFromSource, isTrue);
        expect(fetchedPages, ['1', '2']);
        expect(coverRequests, 1);
        final avatarPath =
            (await db.getActressById(actressId))!['img_path'] as String;
        expect(await localCatalogImageDimensions(avatarPath), (
          width: 96,
          height: 128,
        ));
        final works = await db.getWorksForActress(actressId);
        final work = works.singleWhere((row) => row['code'] == 'PVDB-41');
        final cardPath = work['card_image_path'] as String;
        expect(await localCatalogImageDimensions(cardPath), (
          width: 192,
          height: 108,
        ));

        largerImagesAvailable = false;
        final second = await run();
        expect(second.actressImageStatus, ActressImageSyncStatus.notRequested);
        expect(second.actressImageDimensions, isNull);
        final third = await run(replacePortrait: true);
        expect(third.actressImageStatus, ActressImageSyncStatus.kept);
        expect(third.actressImageDimensions, isNull);
        expect((await db.getActressById(actressId))!['img_path'], avatarPath);
        expect(await localCatalogImageDimensions(cardPath), (
          width: 192,
          height: 108,
        ));
      }, () => MockClient((request) async => respond(request)));
    },
  );
}
