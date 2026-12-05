import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../models/catalog_identity.dart';
import '../../models/scrape_source_settings.dart';
import '../../models/work.dart';
import '../http_safety.dart';
import '../safe_image.dart';
import '../scrape/scrape_models.dart';
import 'catalog_image.dart';
import 'confirmed_catalog_source.dart';

const perverzijaSource = ScrapeSourceId.perverzija;
const adultEmbedSource = ScrapeSourceId.adultEmbed;
final perverzijaAttributionUri = Uri.https('db.perverzija.com');

typedef WesternImageCheck = ({bool failed, ImageDimensions? dimensions});
typedef WesternConnectionSample = ({
  WesternImageCheck portrait,
  WesternImageCheck? cover,
});

bool acceptsWesternCatalogImage(Uri uri) =>
    uri.scheme == 'https' &&
    uri.userInfo.isEmpty &&
    uri.port == 443 &&
    const {
      'db.perverzija.com',
      'tube.perverzija.com',
      'cdn.theporndb.net',
    }.contains(uri.host);

final class PublicWesternCatalogClient {
  PublicWesternCatalogClient(this.source, {http.Client? client})
    : _host = switch (source) {
        perverzijaSource => 'api.perverzija.com',
        adultEmbedSource => 'adultembed.com',
        _ => throw ArgumentError.value(source, 'source'),
      } {
    _fetcher = SafeHttpFetcher(
      client: client,
      allowedHosts: {_host},
      defaultHeaders: const {'Accept': 'application/json'},
    );
  }

  final ScrapeSourceId source;
  final String _host;
  late final SafeHttpFetcher _fetcher;

  Future<WesternConnectionSample> checkConnection() async {
    final data = await _get('/performers', {'per_page': '3'});
    final rows = data[source == perverzijaSource ? 'data' : 'results'];
    final slugs = _requireList(rows)
        .map((row) => catalogText(row['slug']))
        .whereType<String>()
        .where((slug) => CatalogPerformer.validId(source, slug))
        .take(3);
    const missing = (failed: false, dimensions: null);
    WesternImageCheck portraitCheck = missing;
    WesternImageCheck? coverCheck = source == perverzijaSource ? missing : null;
    for (final slug in slugs) {
      final checks = await Future.wait<WesternImageCheck?>([
        if (portraitCheck.dimensions == null)
          _checkImages(() async => [?(await portrait(slug))])
        else
          Future.value(portraitCheck),
        if (coverCheck?.dimensions == null && coverCheck != null)
          _checkImages(() async {
            final page = await works(slug, 1, perPage: 3);
            return page.rows.map((row) => _imageUri(row['cover'])).nonNulls;
          })
        else
          Future.value(coverCheck),
      ]);
      if (checks[0] case final check?
          when check.dimensions != null || !portraitCheck.failed) {
        portraitCheck = check;
      }
      if (checks[1] case final check?
          when check.dimensions != null || coverCheck?.failed != true) {
        coverCheck = check;
      }
      if (portraitCheck.dimensions != null &&
          (coverCheck == null || coverCheck.dimensions != null)) {
        break;
      }
    }
    return (portrait: portraitCheck, cover: coverCheck);
  }

  static Future<WesternImageCheck> _checkImages(
    Future<Iterable<Uri>> Function() load,
  ) async {
    try {
      final urls = (await load()).toList();
      final image = await bestCatalogImage(urls);
      return (
        failed: image == null && urls.isNotEmpty,
        dimensions: image?.dimensions,
      );
    } on Exception {
      return (failed: true, dimensions: null);
    }
  }

  Future<List<CatalogPerformer>> search(String name) async {
    final query = name.trim();
    if (query.length < 2) return const [];
    final List<Map<String, dynamic>> rows;
    if (source == perverzijaSource) {
      final response = await _get('/performers', {
        'q': query,
        'per_page': '25',
      });
      rows = _requireList(response['data']);
    } else {
      final response = await _get('/suggest', {'q': query, 'limit': '10'});
      rows = _requireList(response['performers']);
    }
    return [
      for (final row in rows)
        if (catalogText(row['slug']) case final String slug)
          if (CatalogPerformer.validId(source, slug))
            if (catalogText(row['name']) case final String name)
              CatalogPerformer(
                source: source,
                id: slug,
                name: name,
                aliases: [
                  if (row['aliases'] case final List aliases)
                    for (final alias in aliases)
                      if (catalogText(alias) case final String name) name,
                ],
                description: [
                  catalogText(row['nationality']),
                  catalogText(row['first_scene']),
                ].whereType<String>().join(' · '),
              ),
    ];
  }

  Future<Uri?> portrait(String slug) async {
    _validateSlug(slug);
    final response = await _get('/performers/$slug');
    final performer = source == perverzijaSource
        ? catalogMap(response['data'])
        : response;
    if (performer['slug'] != slug) {
      throw CatalogSourceException(source, 'The performer did not match.');
    }
    return _imageUri(performer['image']);
  }

  Future<({List<Map<String, dynamic>> rows, int pages})> works(
    String slug,
    int page, {
    int perPage = 50,
  }) async {
    _validateSlug(slug);
    final response = await _get('/performers/$slug/scenes', {
      'page': '$page',
      'per_page': '$perPage',
    });
    final meta = catalogMap(response['meta']);
    final pages = catalogInt(meta['pages']);
    if (pages == null || pages < 0 || catalogInt(meta['page']) != page) {
      throw CatalogSourceException(source, 'Invalid catalog pagination.');
    }
    return (rows: _requireList(response['data']), pages: pages);
  }

  List<Map<String, dynamic>> _requireList(Object? value) {
    if (value is! List) {
      throw CatalogSourceException(source, 'Invalid catalog response.');
    }
    return catalogRows(value);
  }

  void _validateSlug(String slug) {
    if (!CatalogPerformer.validId(source, slug)) {
      throw CatalogSourceException(source, 'Invalid performer ID.');
    }
  }

  Future<Map<String, dynamic>> _get(
    String path, [
    Map<String, String>? query,
  ]) async {
    final prefix = source == perverzijaSource ? '/v1' : '/api/v1';
    final response = await _fetcher.get(
      Uri.https(_host, '$prefix$path', query),
    );
    if (response.statusCode != 200) {
      throw CatalogSourceException(
        source,
        'HTTP ${response.statusCode}.',
        status: response.statusCode,
      );
    }
    final data = jsonDecode(utf8.decode(response.bodyBytes));
    if (data is! Map<String, dynamic>) {
      throw CatalogSourceException(source, 'Invalid catalog response.');
    }
    return data;
  }

  void close() => _fetcher.close();
}

Uri? _imageUri(Object? value) {
  final uri = Uri.tryParse(catalogText(value) ?? '');
  return uri != null && acceptsWesternCatalogImage(uri) ? uri : null;
}

Uri _performerUri(String slug) =>
    Uri.https('db.perverzija.com', '/performer/$slug');

final class PerverzijaSource extends ConfirmedCatalogSource {
  PerverzijaSource(this.client, this.slug)
    : super(perverzijaSource, _performerUri(slug));

  final PublicWesternCatalogClient client;
  final String slug;
  final _details = <Uri, ScrapeWorkDetails>{};

  @override
  Future<List<Uri>> fetchPortraits() async => [?(await client.portrait(slug))];

  @override
  Future<CatalogWorksPage> readWorksPage(int page) async {
    final data = await client.works(slug, page);
    final works = <ScrapeWorkSummary>[];
    for (final row in data.rows) {
      final scene = catalogInt(row['id']);
      if (scene == null || scene <= 0) continue;
      final code = 'PVDB-$scene';
      final title =
          catalogText(row['title']) ?? catalogText(row['scene_title']) ?? code;
      final date = catalogDate(row['release_date']);
      final uri = Uri.https('api.perverzija.com', '/v1/scenes/$scene');
      final reference = Uri.tryParse(
        catalogText(catalogMap(row['urls'])['page']) ?? '',
      );
      _details[uri] = ScrapeWorkDetails(
        source: id,
        code: code,
        title: title,
        releaseDate: date,
        durationMinutes: catalogMinutes(catalogInt(row['duration'])),
        studio: catalogText(catalogMap(row['studio'])['name']),
        performers: [
          for (final performer in catalogRows(row['performers']))
            if (catalogText(performer['name']) case final String name)
              WorkPerformer(
                name: name,
                sourceUri:
                    CatalogPerformer.validId(
                      id,
                      performer['slug']?.toString() ?? '',
                    )
                    ? _performerUri(performer['slug'] as String)
                    : null,
              ),
        ],
        imageUris: [?_imageUri(row['cover'])],
        sourceUri:
            reference?.scheme == 'https' &&
                reference?.host == 'db.perverzija.com' &&
                reference?.userInfo == '' &&
                reference?.port == 443
            ? reference
            : perverzijaAttributionUri,
      );
      works.add(
        ScrapeWorkSummary(
          source: id,
          code: code,
          title: title,
          detailUri: uri,
          releaseDate: date,
        ),
      );
    }
    if (works.isEmpty && data.rows.isNotEmpty) {
      throw CatalogSourceException(id, 'The scene page was incomplete.');
    }
    return CatalogWorksPage(
      works,
      nextPage: page < data.pages ? page + 1 : null,
      lastPage: data.pages,
    );
  }

  @override
  Future<ScrapeWorkDetails> fetchWorkDetails(ScrapeWorkSummary work) async =>
      _details[work.detailUri] ??
      (throw CatalogSourceException(id, 'Scene details are missing.'));

  @override
  bool acceptsImageUri(Uri uri) => acceptsWesternCatalogImage(uri);

  @override
  void close() => client.close();
}
