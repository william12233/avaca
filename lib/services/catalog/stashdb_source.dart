import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../models/catalog_identity.dart';
import '../../models/scrape_source_settings.dart';
import '../../models/work.dart';
import '../http_safety.dart';
import '../scrape/scrape_models.dart';
import 'confirmed_catalog_source.dart';

final class StashDbClient {
  StashDbClient(String apiKey, {http.Client? client})
    : _fetcher = SafeHttpFetcher(
        client: client,
        allowedHosts: const {'stashdb.org'},
        maxRedirects: 0,
        defaultHeaders: {'ApiKey': apiKey, 'Accept': 'application/json'},
      );

  static const source = ScrapeSourceId.stashdb;
  static final _endpoint = Uri.https('stashdb.org', '/graphql');
  final SafeHttpFetcher _fetcher;

  Future<void> checkConnection() async {
    final data = await _query('query ConnectionCheck { me { id } }', const {});
    if (catalogText(catalogMap(data['me'])['id']) == null) {
      throw const CatalogSourceException(
        source,
        'Check your API key.',
        status: 401,
      );
    }
  }

  Future<List<CatalogPerformer>> search(String name) async {
    final query = name.trim();
    if (query.isEmpty) return const [];
    final data = await _query(
      r'''
      query Performers($term: String!) {
        searchPerformers(term: $term, per_page: 25) {
          performers { id name aliases disambiguation }
        }
      }
    ''',
      {'term': query},
    );
    return [
      for (final row in catalogRows(
        catalogMap(data['searchPerformers'])['performers'],
      ))
        if (catalogUuid.hasMatch(row['id']?.toString() ?? '') &&
            catalogText(row['name']) != null)
          CatalogPerformer(
            source: source,
            id: row['id'] as String,
            name: catalogText(row['name'])!,
            description: catalogText(row['disambiguation']),
            aliases: [
              for (final alias in row['aliases'] as List? ?? const [])
                if (catalogText(alias) case final String aliasName) aliasName,
            ],
          ),
    ];
  }

  Future<Map<String, dynamic>> works(String performerId, int page) async {
    final data = await _query(
      r'''
      query Works($performer: ID!, $page: Int!) {
        queryScenes(input: {
          performers: {value: [$performer], modifier: INCLUDES},
          page: $page, per_page: 50
        }) {
          count
          scenes {
            id title release_date duration studio { name }
            images { url }
            performers { performer { id name } }
          }
        }
      }
    ''',
      {'performer': performerId, 'page': page},
    );
    final results = catalogMap(data['queryScenes']);
    if (results['scenes'] is! List || results['count'] is! int) {
      throw const CatalogSourceException(source, 'Invalid catalog response.');
    }
    return results;
  }

  Future<Map<String, dynamic>> _query(
    String query,
    Map<String, Object?> variables,
  ) async {
    final response = await _fetcher.postJson(_endpoint, {
      'query': query,
      'variables': variables,
    });
    if (response.statusCode != 200) {
      throw CatalogSourceException(
        source,
        'HTTP ${response.statusCode}.',
        status: response.statusCode,
      );
    }
    final result = catalogMap(jsonDecode(utf8.decode(response.bodyBytes)));
    final errors = catalogRows(result['errors']);
    if (errors.isNotEmpty) {
      // Keep server messages and request headers out of persisted job diagnostics.
      final denied = errors.any(
        (error) => (catalogText(error['message']) ?? '').toLowerCase().contains(
          'authoriz',
        ),
      );
      throw CatalogSourceException(
        source,
        denied ? 'Check your API key.' : 'GraphQL request failed.',
        status: denied ? 401 : null,
      );
    }
    if (result['data'] is! Map) {
      throw const CatalogSourceException(source, 'Invalid GraphQL response.');
    }
    return catalogMap(result['data']);
  }

  void close() => _fetcher.close();
}

final class StashDbSource extends ConfirmedCatalogSource {
  StashDbSource(this.client, this.performerId)
    : super(StashDbClient.source, _profileUri(performerId));

  final StashDbClient client;
  final String performerId;
  final _details = <Uri, ScrapeWorkDetails>{};

  static Uri _profileUri(String id) =>
      Uri.https('stashdb.org', '/performers/$id');

  @override
  Future<CatalogWorksPage> readWorksPage(int page) async {
    final data = await client.works(performerId, page);
    final works = <ScrapeWorkSummary>[];
    final total = ((data['count'] as int) / 50).ceil();
    for (final row in catalogRows(data['scenes'])) {
      final id = catalogText(row['id']);
      if (id == null || !catalogUuid.hasMatch(id)) continue;
      final code = 'STASHDB-${id.toUpperCase()}';
      final uri = Uri.https('stashdb.org', '/scenes/$id');
      final title = catalogText(row['title']) ?? code;
      final date = catalogDate(row['release_date']);
      final cast = <WorkPerformer>[];
      for (final credit in catalogRows(row['performers'])) {
        final performer = catalogMap(credit['performer']);
        final name = catalogText(performer['name']);
        final id = catalogText(performer['id']);
        if (name == null) continue;
        cast.add(
          WorkPerformer(
            name: name,
            sourceUri: id != null && catalogUuid.hasMatch(id)
                ? _profileUri(id)
                : null,
          ),
        );
      }
      _details[uri] = ScrapeWorkDetails(
        source: this.id,
        code: code,
        title: title,
        releaseDate: date,
        durationMinutes: catalogMinutes(catalogInt(row['duration'])),
        studio: catalogText(catalogMap(row['studio'])['name']),
        performers: cast,
        imageUris: [
          for (final image in catalogRows(row['images']))
            if (Uri.tryParse(catalogText(image['url']) ?? '')
                case final Uri uri)
              if (acceptsImageUri(uri)) uri,
        ],
        sourceUri: uri,
      );
      works.add(
        ScrapeWorkSummary(
          source: this.id,
          code: code,
          title: title,
          detailUri: uri,
          releaseDate: date,
        ),
      );
    }
    if (works.isEmpty && total >= page) {
      throw CatalogSourceException(id, 'The scene page was incomplete.');
    }
    return CatalogWorksPage(
      works,
      nextPage: page < total ? page + 1 : null,
      lastPage: total == 0 ? 1 : total,
    );
  }

  @override
  Future<ScrapeWorkDetails> fetchWorkDetails(ScrapeWorkSummary work) async =>
      _details[work.detailUri] ??
      (throw CatalogSourceException(id, 'Scene details are missing.'));

  @override
  bool acceptsImageUri(Uri uri) =>
      uri.scheme == 'https' &&
      (uri.host == 'stashdb.org' || uri.host.endsWith('.stashdb.org'));

  @override
  void close() => client.close();
}
