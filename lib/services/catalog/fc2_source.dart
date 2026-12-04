import 'dart:convert';

import 'package:html/dom.dart';
import 'package:html/parser.dart' as html;
import 'package:http/http.dart' as http;

import '../../models/catalog_identity.dart';
import '../../models/scrape_source_settings.dart';
import '../../models/work.dart';
import '../http_safety.dart';
import '../safe_image.dart';
import '../scrape/scrape_models.dart';
import '../scrape/work_duration.dart';
import '../website_verification.dart';
import 'confirmed_catalog_source.dart';
import 'catalog_image.dart';

const fc2CatalogSources = [ScrapeSourceId.fc2db, ScrapeSourceId.fc2cmadb];
const fc2CommunityConnectionPerformerKey = 'fc2cmadb_connection_performer';
const _communitySamplePerformer = '12502';
const _communitySampleWork = '5017485';

typedef Fc2ConnectionSample = ({bool singleWork, ImageDimensions? cover});
typedef Fc2CommunityConnection = ({
  String performerId,
  bool backgroundReadable,
});
typedef Fc2Profile = ({
  String? name,
  List<ScrapeWorkDetails> details,
  CatalogWorksPage page,
});
typedef _CommunityArticle = ({
  Uri uri,
  Map<String, dynamic> data,
  Map<String, dynamic> work,
});

final class Fc2Lookup {
  const Fc2Lookup({
    required this.work,
    required this.performers,
    required this.unavailableSources,
    this.needsAgeConfirmation = false,
  });

  final ScrapeWorkDetails? work;
  final List<CatalogPerformer> performers;
  final List<String> unavailableSources;
  final bool needsAgeConfirmation;
}

final class Fc2DbAgeConfirmationRequired extends CatalogSourceException {
  const Fc2DbAgeConfirmationRequired()
    : super(
        ScrapeSourceId.fc2db,
        'FC2DB age confirmation is required.',
        status: 403,
      );
}

final class Fc2CommunityWorksDenied extends CatalogSourceException {
  Fc2CommunityWorksDenied._(
    this._requestUri,
    this.uri,
    this._performerId,
    int code,
  ) : super(
        ScrapeSourceId.fc2cmadb,
        'Performer works HTTP $code ($uri).',
        status: code,
      );

  final Uri _requestUri;
  final Uri uri;
  final String _performerId;

  String get performerId => _performerId;

  bool get canOpenBrowser => status == 401 || status == 403;
}

final class Fc2CommunitySamplesUnavailable extends CatalogSourceException {
  Fc2CommunitySamplesUnavailable(
    List<Fc2CommunityWorksDenied> attempts, {
    this.verificationOffered = false,
  }) : attempts = List.unmodifiable(attempts),
       super(
         ScrapeSourceId.fc2cmadb,
         'Sampled performer pages could not be read.',
       );

  final List<Fc2CommunityWorksDenied> attempts;
  final bool verificationOffered;
}

final class Fc2CatalogClient {
  Fc2CatalogClient({
    http.Client? client,
    String? fc2DbCookieHeader,
    WebsiteAccess Function(WebsiteVerificationSite)? websiteAccess,
  }) : _database = _fetcher(
         WebsiteVerificationSite.fc2db,
         client,
         cookie: fc2DbCookieHeader,
         websiteAccess: websiteAccess,
       ),
       _community = _fetcher(
         WebsiteVerificationSite.fc2cmadb,
         client,
         websiteAccess: websiteAccess,
       ),
       _official = _fetcher(
         WebsiteVerificationSite.fc2,
         client,
         websiteAccess: websiteAccess,
       );

  final SafeHttpFetcher _database;
  final SafeHttpFetcher _community;
  final SafeHttpFetcher _official;
  final _communityPortraitsById = <String, List<Uri>>{};

  static SafeHttpFetcher _fetcher(
    WebsiteVerificationSite site,
    http.Client? client, {
    String? cookie,
    WebsiteAccess Function(WebsiteVerificationSite)? websiteAccess,
  }) => SafeHttpFetcher(
    allowedHosts: site.hosts,
    client: client,
    maxBytes: 3 * 1024 * 1024,
    initialCookieHeader: cookie,
    websiteAccess: websiteAccess?.call(site),
    defaultHeaders: const {'Accept': 'text/html, application/xhtml+xml'},
  );

  static Uri workUri(ScrapeSourceId source, String id) => switch (source) {
    ScrapeSourceId.fc2db => Uri.https('fc2db.net', '/work/$id/'),
    ScrapeSourceId.fc2cmadb => Uri.https('fc2cmadb.com', '/articles/$id'),
    _ => throw ArgumentError.value(source),
  };

  static Uri performerUri(ScrapeSourceId source, String id) => switch (source) {
    ScrapeSourceId.fc2db => Uri.https('fc2db.net', '/actress/$id/'),
    ScrapeSourceId.fc2cmadb => Uri.https('fc2cmadb.com', '/actresses/$id'),
    _ => throw ArgumentError.value(source),
  };

  static (ScrapeSourceId, String)? readPerformerUrl(String input) =>
      readFc2PerformerProfileUrl(input);

  Future<void> checkConnection(
    ScrapeSourceId source, {
    void Function(Fc2ConnectionSample)? onSample,
    Iterable<String> confirmedCommunityIds = const [],
  }) async {
    if (source == ScrapeSourceId.fc2db) {
      final directoryUri = Uri.https('fc2db.net', '/actress/');
      final directory = _databasePage(await _database.get(directoryUri));
      final links = directory.querySelectorAll('main a[href]');
      for (final link in links) {
        final profileUrl = directoryUri.resolve(link.attributes['href']!);
        final performer = readPerformerUrl(profileUrl.toString());
        if (performer?.$1 != source) continue;
        final catalog = await profile(source, performer!.$2, 1);
        if (onSample != null) {
          final code = catalog.details.firstOrNull?.code;
          final id = code == null ? null : fc2ProductId(code);
          await _reportConnectionSample(
            onSample,
            id == null ? null : () async => (await _databaseWork(id))?.$1,
          );
        }
        return;
      }
    } else if (source == ScrapeSourceId.fc2cmadb) {
      await checkCommunityConnection(
        confirmedIds: confirmedCommunityIds,
        openBrowser: false,
        onSample: onSample,
      );
      return;
    } else {
      throw ArgumentError.value(source, 'source');
    }
    throw CatalogSourceException(
      source,
      'Could not verify a performer catalog.',
    );
  }

  Future<Fc2CommunityConnection> checkCommunityConnection({
    String? preferredId,
    Iterable<String> confirmedIds = const [],
    bool openBrowser = true,
    void Function(Fc2ConnectionSample)? onSample,
  }) async {
    const source = ScrapeSourceId.fc2cmadb;
    final sampled = <String>{};
    final failed = <Fc2CommunityWorksDenied>[];

    Future<void> reportWork(String id, {_CommunityArticle? article}) async {
      if (onSample case final report?) {
        onSample = null;
        await _reportConnectionSample(report, () async {
          final work = article ?? await _communityArticle(id);
          return work == null ? null : _communityWork(id, work.work);
        });
      }
    }

    Future<Fc2CommunityConnection?> samplePerformer(String id) async {
      if (!sampled.add(id)) return null;
      try {
        final catalog = await profile(source, id, 1);
        final product = fc2ProductId(catalog.details.firstOrNull?.code ?? '');
        if (product != null) {
          await reportWork(product);
        } else if (openBrowser) {
          await reportWork(_communitySampleWork);
        }
        return (performerId: id, backgroundReadable: true);
      } on Fc2CommunityWorksDenied catch (error) {
        failed.add(error);
      } on CatalogSourceException catch (error) {
        if (error.status == 429) rethrow;
      }
      return null;
    }

    Future<Fc2CommunityConnection> finishUnavailable() async {
      final denial = failed
          .where((attempt) => attempt.canOpenBrowser)
          .firstOrNull;
      if (openBrowser && denial != null) {
        try {
          final backgroundReadable = await recheckCommunityWorks(
            denial,
            finishWhenPageReady: true,
          );
          await reportWork(_communitySampleWork);
          return (
            performerId: denial.performerId,
            backgroundReadable: backgroundReadable,
          );
        } on Fc2CommunityWorksDenied {
          await reportWork(_communitySampleWork);
          throw Fc2CommunitySamplesUnavailable(
            failed,
            verificationOffered: true,
          );
        }
      }
      onSample?.call((singleWork: false, cover: null));
      throw Fc2CommunitySamplesUnavailable(failed);
    }

    final candidates = {
      ?preferredId,
      ...confirmedIds
          .where((id) => CatalogPerformer.validId(source, id))
          .take(3),
      // A fresh install can check the same known page used for manual verification.
      if (openBrowser) _communitySamplePerformer,
    };
    for (final id in candidates.where(
      (id) => CatalogPerformer.validId(source, id),
    )) {
      final result = await samplePerformer(id);
      if (result != null) return result;
    }
    if (openBrowser && failed.any((attempt) => attempt.canOpenBrowser)) {
      return finishUnavailable();
    }

    final Set<String> ids;
    try {
      final home = await _community.get(Uri.https('fc2cmadb.com', '/'));
      final data = _inertia(home, component: 'Home');
      final ranked = catalogRows(catalogMap(data?['props'])['ranking']);
      ids = ranked
          .map((row) => _validId(row['video_id']))
          .whereType<String>()
          .toSet();
    } on Exception {
      if (failed.isNotEmpty) return finishUnavailable();
      onSample?.call((singleWork: false, cover: null));
      rethrow;
    }
    final limit = sampled.length + 3;
    for (final id in ids.take(3)) {
      final List<CatalogPerformer> cast;
      try {
        final article = await _communityArticle(id);
        if (article == null) continue;
        await reportWork(id, article: article);
        cast = await _communityCast(article.uri, article.data);
      } on CatalogSourceException catch (error) {
        if (error.status == 429) rethrow;
        continue;
      }
      for (final person in cast) {
        final result = await samplePerformer(person.id);
        if (result != null) return result;
        if (sampled.length >= limit) return finishUnavailable();
      }
    }
    return finishUnavailable();
  }

  Future<void> _reportConnectionSample(
    void Function(Fc2ConnectionSample) onSample,
    Future<ScrapeWorkDetails?> Function()? load,
  ) async {
    ScrapeWorkDetails? work;
    try {
      work = await load?.call();
    } on Exception {
      // The independent catalog result remains available.
    }
    final cover = work == null ? null : await bestCatalogImage(work.imageUris);
    onSample((singleWork: work != null, cover: cover?.dimensions));
  }

  Future<bool> recheckCommunityWorks(
    Fc2CommunityWorksDenied denial, {
    bool finishWhenPageReady = false,
  }) async {
    if (!denial.canOpenBrowser) throw denial;
    final access = await _openCommunityWorks(
      denial,
      finishWhenPageReady: finishWhenPageReady,
    );
    if (!access.backgroundReadable && access.page == null) throw denial;
    return access.backgroundReadable;
  }

  Future<bool> checkCommunityProfile(String performerId) async {
    try {
      await profile(ScrapeSourceId.fc2cmadb, performerId, 1);
      return true;
    } on Fc2CommunityWorksDenied catch (denial) {
      return recheckCommunityWorks(denial);
    }
  }

  Future<({bool backgroundReadable, WebsitePage? page})> _openCommunityWorks(
    Fc2CommunityWorksDenied denial, {
    bool finishWhenPageReady = false,
  }) {
    final page = _pageNumber(denial._requestUri);
    return _community.openDeniedPage(
      uri: denial._requestUri,
      finishWhenPageReady: finishWhenPageReady,
      isExpectedPage: (get, response) async {
        await _communityPerformerWorks(
          response,
          denial._performerId,
          page,
          get,
        );
        return true;
      },
      matchesPage: (snapshot) =>
          _readCommunityBrowserPage(snapshot, denial._performerId, page) !=
          null,
    );
  }

  Future<String?> resolvePerformer(
    ScrapeSourceId source, {
    required Iterable<String> names,
    required Iterable<String> productIds,
    bool Function()? isCancelled,
  }) async {
    String nameKey(String value) =>
        value.toLowerCase().replaceAll(RegExp(r'\s+'), '');
    final terms = <String, String>{
      for (final name in names)
        if (name.trim().isNotEmpty) nameKey(name): name.trim(),
    };
    if (terms.isEmpty) return null;

    void addMatches(
      Set<String> matches,
      Iterable<CatalogPerformer> candidates,
    ) {
      for (final person in candidates) {
        if (terms.containsKey(nameKey(person.name))) matches.add(person.id);
      }
    }

    String? unique(Set<String> matches) {
      if (matches.length > 1) {
        throw CatalogSourceException(source, 'Multiple matching performers.');
      }
      return matches.firstOrNull;
    }

    final credited = <String>{};
    for (final id in productIds.toSet().take(8)) {
      if (isCancelled?.call() == true) return null;
      try {
        if (source == ScrapeSourceId.fc2db) {
          final work = await _databaseWork(id);
          if (work != null) addMatches(credited, work.$2);
        } else {
          final article = await _communityArticle(id);
          if (article != null && article.data['component'] == 'Articles/Show') {
            addMatches(
              credited,
              await _communityCast(article.uri, article.data),
            );
          }
        }
      } on WebsiteVerificationRequiredException {
        rethrow;
      } on CatalogSourceException catch (error) {
        if (const {401, 403, 429}.contains(error.status)) rethrow;
      } on Exception {
        // A removed or unreadable work can still have a searchable performer.
      }
    }
    if (credited.isNotEmpty) return unique(credited);

    final found = <String>{};
    for (final query in terms.values) {
      if (isCancelled?.call() == true) return null;
      final candidates = source == ScrapeSourceId.fc2db
          ? await _searchDatabasePerformers(query)
          : await _searchCommunityPerformers(query, isCancelled);
      addMatches(found, candidates);
      if (found.length > 1) break;
    }
    return unique(found);
  }

  Future<List<CatalogPerformer>> _searchDatabasePerformers(String name) async {
    const source = ScrapeSourceId.fc2db;
    final uri = Uri.https('fc2db.net', '/', {'s': name});
    final response = await _database.get(uri);
    if (const {404, 410}.contains(response.statusCode)) return const [];
    final doc = _databasePage(response);
    final matches = <CatalogPerformer>[];
    final main = doc.querySelector('main');
    for (final anchor
        in main?.querySelectorAll('a[href]') ?? const <Element>[]) {
      final href = response.finalUri.resolve(anchor.attributes['href']!);
      final profile = readPerformerUrl(href.toString());
      final label =
          catalogText(anchor.querySelector('img[alt]')?.attributes['alt']) ??
          catalogText(anchor.text);
      if (profile?.$1 == source && label != null) {
        matches.add(
          CatalogPerformer(source: source, id: profile!.$2, name: label),
        );
      }
    }
    return matches;
  }

  Future<List<CatalogPerformer>> _searchCommunityPerformers(
    String name,
    bool Function()? isCancelled,
  ) async {
    const source = ScrapeSourceId.fc2cmadb;
    const component = 'Search/Actress';
    final matches = <CatalogPerformer>[];
    var lastPage = 1;
    for (var page = 1; page <= lastPage; page++) {
      if (isCancelled?.call() == true) return const [];
      final uri = Uri.https('fc2cmadb.com', '/search', {
        'keyword': name,
        'stype': 'actress',
        if (page > 1) 'page': '$page',
      });
      final data = _inertia(
        await _community.get(uri),
        component: component,
        allowMissing: true,
      );
      if (data == null) break;
      final rows = catalogMap(catalogMap(data['props'])['actresses']);
      if (rows['data'] is! List) {
        throw const CatalogSourceException(
          source,
          'Performer search results were unavailable.',
        );
      }
      for (final row in catalogRows(rows['data'])) {
        final id = row['id']?.toString() ?? '';
        final label = catalogText(row['name']);
        if (CatalogPerformer.validId(source, id) && label != null) {
          matches.add(CatalogPerformer(source: source, id: id, name: label));
        }
      }
      lastPage = catalogInt(rows['last_page']) ?? 1;
      if (lastPage > 10 || (catalogInt(rows['current_page']) ?? page) != page) {
        throw const CatalogSourceException(
          source,
          'Performer search could not be narrowed to a unique match.',
        );
      }
    }
    return matches;
  }

  Future<Fc2Lookup> lookup(
    String productId, {
    Iterable<ScrapeSourceId> sources = fc2CatalogSources,
    bool includeOtherCovers = false,
  }) async {
    final failed = <String>[];
    var needsAgeConfirmation = false;
    Future<T?> attempt<T>(String label, Future<T?> Function() fetch) async {
      try {
        return await fetch();
      } on Exception catch (error) {
        if (error is Fc2DbAgeConfirmationRequired ||
            (error is WebsiteVerificationRequiredException &&
                error.site == WebsiteVerificationSite.fc2db)) {
          needsAgeConfirmation = true;
        }
        failed.add(label);
        return null;
      }
    }

    final results = await Future.wait([
      if (sources.contains(ScrapeSourceId.fc2db))
        attempt('FC2DB', () => _databaseWork(productId))
      else
        Future.value(null),
      if (sources.contains(ScrapeSourceId.fc2cmadb))
        attempt('FC2CMADB', () async {
          final article = await _communityArticle(
            productId,
            searchOnMissing: true,
          );
          if (article == null) return null;
          final work = _communityWork(
            productId,
            article.work,
          ).copyWith(sourceUri: article.uri);
          final cast = article.data['component'] != 'Articles/Show'
              ? null
              : await attempt(
                  'FC2CMADB',
                  () => _communityCast(article.uri, article.data),
                );
          return (
            work.copyWith(performers: cast?.map(_workPerformer).toList()),
            cast ?? const <CatalogPerformer>[],
          );
        })
      else
        Future.value(null),
      attempt('FC2', () async {
        final work = await officialWork(productId, ScrapeSourceId.fc2db);
        if (work == null) return null;
        return (work, const <CatalogPerformer>[]);
      }),
    ]);
    final db = results[0];
    final cm = results[1];
    final official = results[2]?.$1;
    final base = cm == null ? db?.$1 : mergeFc2WorkMetadata(cm.$1, db?.$1);
    var work = base == null ? official : mergeFc2WorkMetadata(base, official);
    if (work != null && includeOtherCovers) {
      work = work.copyWith(
        imageUris: await _collectCovers(
          work.imageUris,
          productId,
          database: !sources.contains(ScrapeSourceId.fc2db),
          community: !sources.contains(ScrapeSourceId.fc2cmadb),
        ),
      );
    }
    return Fc2Lookup(
      work: work,
      performers: [...?db?.$2, ...?cm?.$2],
      unavailableSources: [
        for (final label in ['FC2DB', 'FC2CMADB', 'FC2'])
          if (failed.contains(label)) label,
      ],
      needsAgeConfirmation: needsAgeConfirmation,
    );
  }

  Future<List<Uri>> _collectCovers(
    List<Uri> existing,
    String productId, {
    bool database = true,
    bool community = true,
  }) async {
    final covers = {...existing};
    if (database) {
      try {
        final result = await _databaseWork(productId);
        covers.addAll(result?.$1.imageUris ?? const []);
      } on Exception {
        // Another source may still have the original.
      }
    }
    if (community) {
      try {
        final article = await _communityArticle(productId);
        if (article != null) {
          covers.addAll(_communityWork(productId, article.work).imageUris);
        }
      } on Exception {
        // Keep the other candidates when this article is unavailable.
      }
    }
    return covers.toList();
  }

  Future<List<Uri>> databasePortraits(String performerId) async {
    const source = ScrapeSourceId.fc2db;
    if (!CatalogPerformer.validId(source, performerId)) return const [];
    final uri = performerUri(source, performerId);
    final response = await _database.get(uri);
    final main = _databasePage(response).querySelector('main');
    if (response.finalUri.path != uri.path ||
        main?.querySelector('h1') == null) {
      return const [];
    }
    final portrait = main?.querySelector(
      'img.w-24.h-24.rounded-full.object-cover',
    );
    if (portrait == null) return const [];
    final links = [
      portrait.attributes['src'],
      for (final item in (portrait.attributes['srcset'] ?? '').split(','))
        item.trim().split(RegExp(r'\s+')).first,
    ];
    return {
      for (final link in links)
        if (link != null && link.isNotEmpty)
          if (uri.resolve(link) case final Uri image)
            if (acceptsFc2Portrait(image)) image,
    }.toList();
  }

  Future<List<Uri>> communityPortraits(String performerId) async {
    const source = ScrapeSourceId.fc2cmadb;
    if (!CatalogPerformer.validId(source, performerId)) return const [];
    final cached = _communityPortraitsById[performerId];
    if (cached != null) return cached;
    final uri = performerUri(source, performerId);
    final response = await _community.get(uri);
    final data = _inertia(response, component: 'Actresses/Show')!;
    final person = catalogMap(catalogMap(data['props'])['actress']);
    if (_pathId(response.finalUri.path, 'actresses') != performerId ||
        person['id']?.toString() != performerId) {
      return const [];
    }
    _rememberCommunityPortrait(performerId, person, response.finalUri);
    return _communityPortraitsById[performerId]!;
  }

  void _rememberCommunityPortrait(
    String performerId,
    Map<String, dynamic> person,
    Uri profileUri,
  ) {
    final value = catalogText(person['image_url']);
    final reference = value == null ? null : Uri.tryParse(value);
    final image = reference == null ? null : profileUri.resolveUri(reference);
    _communityPortraitsById[performerId] = [
      if (image != null && _acceptsCommunityPortrait(image)) image,
    ];
  }

  Future<_CommunityArticle?> _communityArticle(
    String id, {
    bool searchOnMissing = false,
  }) async {
    final response = await _community.get(workUri(ScrapeSourceId.fc2cmadb, id));
    final data = _inertia(
      response,
      component: 'Articles/Show',
      allowMissing: true,
    );
    if (data == null) return searchOnMissing ? _communitySearch(id) : null;
    return _checkedCommunityArticle(response.finalUri, data, id);
  }

  _CommunityArticle _checkedCommunityArticle(
    Uri uri,
    Map<String, dynamic> data,
    String id,
  ) {
    final article = catalogMap(catalogMap(data['props'])['article']);
    if (article['video_id']?.toString() != id) {
      throw const CatalogSourceException(
        ScrapeSourceId.fc2cmadb,
        'The product number did not match.',
      );
    }
    return (uri: uri, data: data, work: article);
  }

  Future<_CommunityArticle?> _communitySearch(String id) async {
    final uri = Uri.https('fc2cmadb.com', '/search', {
      'keyword': id,
      'stype': 'title',
    });
    final response = await _community.get(uri);
    var data = _inertia(response, allowMissing: true);
    if (data == null) return null;
    if (data['component'] == 'Articles/Show') {
      return _checkedCommunityArticle(response.finalUri, data, id);
    }
    if (data['component'] != 'Search/Title') return null;
    if (catalogText(data['version']) case final String version
        when catalogMap(data['props'])['articles'] == null) {
      data = _inertia(
        await _community.get(
          uri,
          headers: {
            'X-Inertia': 'true',
            'X-Inertia-Version': version,
            'X-Inertia-Partial-Component': 'Search/Title',
            'X-Inertia-Partial-Data': 'articles',
          },
        ),
        component: 'Search/Title',
        allowMissing: true,
      );
      if (data == null) return null;
    }
    final articles = catalogMap(catalogMap(data['props'])['articles']);
    for (final row in catalogRows(articles['data'])) {
      if (row['video_id']?.toString() == id) {
        return (uri: uri, data: data, work: row);
      }
    }
    return null;
  }

  Future<(ScrapeWorkDetails, List<CatalogPerformer>)?> _databaseWork(
    String productId,
  ) async {
    const source = ScrapeSourceId.fc2db;
    final uri = workUri(source, productId);
    final response = await _database.get(uri);
    if (response.statusCode == 404 || response.statusCode == 410) return null;
    final doc = _databasePage(response);
    final video = _schema(doc, 'VideoObject');
    final pageUri = Uri.tryParse(catalogText(video['url']) ?? '');
    if (pageUri == null ||
        pageUri.host != uri.host ||
        _pathId(pageUri.path, 'work') != productId) {
      throw const CatalogSourceException(source, 'Invalid product page.');
    }
    final cast = <CatalogPerformer>[];
    final performers = <WorkPerformer>[];
    final actors = video['actor'];
    for (final row in catalogRows(actors is List ? actors : [actors])) {
      final profile = readPerformerUrl(catalogText(row['url']) ?? '');
      final name = catalogText(row['name']);
      if (name == null) continue;
      if (profile?.$1 == source) {
        final person = CatalogPerformer(
          source: source,
          id: profile!.$2,
          name: name,
        );
        cast.add(person);
        performers.add(_workPerformer(person));
      } else {
        performers.add(WorkPerformer(name: name, source: source));
      }
    }
    return (
      ScrapeWorkDetails(
        source: source,
        code: fc2WorkCode(productId),
        title: catalogText(video['name']) ?? fc2WorkCode(productId),
        releaseDate: catalogDate(video['uploadDate']),
        publisher:
            catalogText(catalogMap(video['publisher'])['name']) ??
            _labeledValue(doc, const {'販売者'}, catalogText),
        durationMinutes:
            parseWorkDurationMinutes(video['duration'], numericSeconds: true) ??
            _labeledValue(doc, const {
              '収録時間',
              '再生時間',
            }, parseWorkDurationMinutes),
        performers: performers,
        imageUris: _images(video['thumbnailUrl'], uri),
        sourceUri: uri,
      ),
      cast,
    );
  }

  Future<List<CatalogPerformer>> _communityCast(
    Uri uri,
    Map<String, dynamic> data,
  ) async {
    const source = ScrapeSourceId.fc2cmadb;
    final version = catalogText(data['version']);
    if (version == null) {
      throw const CatalogSourceException(
        source,
        'The cast panel was unavailable.',
      );
    }
    final response = await _community.get(
      uri,
      headers: {
        'X-Inertia': 'true',
        'X-Inertia-Version': version,
        'X-Inertia-Partial-Component': 'Articles/Show',
        'X-Inertia-Partial-Data': 'actresses',
      },
    );
    final partial = _inertia(response, component: 'Articles/Show');
    final people = catalogMap(partial?['props'])['actresses'];
    if (response.finalUri.path != uri.path || people is! List) {
      throw const CatalogSourceException(
        source,
        'The cast panel was unavailable.',
      );
    }
    return [
      for (final person in catalogRows(people))
        if (CatalogPerformer.validId(source, person['id']?.toString() ?? '') &&
            catalogText(person['name']) != null)
          CatalogPerformer(
            source: source,
            id: person['id'].toString(),
            name: catalogText(person['name'])!,
          ),
    ];
  }

  Future<ScrapeWorkDetails?> officialWork(
    String productId,
    ScrapeSourceId source,
  ) async {
    final uri = Uri.https('adult.contents.fc2.com', '/article/$productId/');
    final response = await _official.get(uri);
    if (response.statusCode == 404 || response.statusCode == 410) return null;
    _check(response, source);
    final doc = html.parse(
      utf8.decode(response.bodyBytes, allowMalformed: true),
    );
    final product = _schema(doc, 'Product');
    if (product['sku']?.toString() != productId) return null;
    final date =
        catalogDate(product['releaseDate']) ??
        _labeledValue(doc, const {'販売日', '公開日'}, _japaneseDate) ??
        _japaneseDate(
          RegExp(
            r'販売日\s*[:：]\s*(\d{4}/\d{2}/\d{2})',
          ).firstMatch(doc.body?.text ?? '')?.group(1),
        );
    final duration =
        parseWorkDurationMinutes(product['duration'], numericSeconds: true) ??
        _labeledValue(doc, const {
          '再生時間',
          '収録時間',
          '時間',
        }, parseWorkDurationMinutes) ??
        _clockDuration(doc.querySelector('p.items_article_info')?.text);
    final offer = catalogMap(product['offers']);
    final seller =
        catalogText(catalogMap(offer['seller'])['name']) ??
        _labeledValue(doc, const {'販売者'}, catalogText) ??
        catalogText(catalogMap(product['brand'])['name']);
    return ScrapeWorkDetails(
      source: source,
      code: fc2WorkCode(productId),
      title: catalogText(product['name']) ?? fc2WorkCode(productId),
      publisher: seller,
      releaseDate: date,
      durationMinutes: duration,
      imageUris: _images(product['image'], uri),
      sourceUri: uri,
      fieldSources: {
        for (final field in [
          'title',
          'publisher',
          'release_date',
          'duration_minutes',
        ])
          field: WorkFieldSourceEvidence(source: 'fc2', sourceUri: uri),
      },
    );
  }

  Future<Fc2Profile> profile(
    ScrapeSourceId source,
    String performerId,
    int page, {
    bool allowBrowser = false,
  }) async {
    if (!CatalogPerformer.validId(source, performerId)) {
      throw CatalogSourceException(source, 'Invalid performer ID.');
    }
    final uri = performerUri(source, performerId);
    if (source == ScrapeSourceId.fc2db) {
      final response = await _database.get(
        uri.replace(queryParameters: {if (page > 1) 'wpage': '$page'}),
      );
      final doc = _databasePage(response);
      final main = doc.querySelector('main');
      final name = catalogText(main?.querySelector('h1')?.text);
      if (main == null || name == null || response.finalUri.path != uri.path) {
        throw CatalogSourceException(source, 'Invalid performer page.');
      }
      final details = <ScrapeWorkDetails>[];
      final seen = <String>{};
      for (final link in main.querySelectorAll('a[href]')) {
        final work = uri.resolve(link.attributes['href']!);
        final id = _pathId(work.path, 'work');
        final title =
            catalogText(link.querySelector('.line-clamp-2')?.text) ??
            catalogText(link.querySelector('img')?.attributes['alt']);
        if (work.host != uri.host ||
            id == null ||
            title == null ||
            !seen.add(id)) {
          continue;
        }
        final info = link.querySelector('.justify-between')?.text;
        final date = _japaneseDate(info);
        details.add(
          ScrapeWorkDetails(
            source: source,
            code: fc2WorkCode(id),
            title: title,
            releaseDate: date,
            durationMinutes: _clockDuration(info),
            imageUris: _images(
              link.querySelector('img')?.attributes['src'],
              uri,
            ),
            sourceUri: workUri(source, id),
          ),
        );
      }
      final pageLinks = <int>[];
      for (final link in main.querySelectorAll('a.page-numbers[href]')) {
        final candidate = uri.resolve(link.attributes['href']!);
        if (candidate.host != uri.host || candidate.path != uri.path) continue;
        final number = int.tryParse(candidate.queryParameters['wpage'] ?? '');
        if (number != null && number > page) pageLinks.add(number);
      }
      pageLinks.sort();
      return (
        name: name,
        details: details,
        page: CatalogWorksPage(
          _summaries(details),
          nextPage: pageLinks.firstOrNull,
          lastPage: pageLinks.lastOrNull ?? page,
        ),
      );
    }

    final requestUri = uri.replace(queryParameters: {'page': '$page'});
    final response = await _community.get(requestUri);
    try {
      final (person, paginator) = await _communityPerformerWorks(
        response,
        performerId,
        page,
        (uri, headers) => _community.get(uri, headers: headers),
      );
      return _communityProfile(person, paginator, page);
    } on CatalogSourceException catch (error) {
      final status = error.status;
      if (status == null || !const {401, 403, 404, 410}.contains(status)) {
        rethrow;
      }
      final denial = Fc2CommunityWorksDenied._(
        requestUri,
        response.finalUri,
        performerId,
        status,
      );
      if (allowBrowser && denial.canOpenBrowser) {
        final access = await _openCommunityWorks(denial);
        if (access.page case final snapshot?) {
          final profile = _readCommunityBrowserPage(
            snapshot,
            performerId,
            page,
          );
          if (profile != null) return profile;
        }
        if (access.backgroundReadable) {
          return profile(source, performerId, page);
        }
      }
      throw denial;
    }
  }

  static Fc2Profile _communityProfile(
    Map<String, dynamic> person,
    Map<String, dynamic> paginator,
    int page,
  ) {
    final details = [
      for (final row in catalogRows(paginator['data']))
        if (_validId(row['video_id']) case final String id)
          _communityWork(id, row),
    ];
    final last = catalogInt(paginator['last_page']) ?? page;
    return (
      name: catalogText(person['name']),
      details: details,
      page: CatalogWorksPage(
        _summaries(details),
        nextPage: page < last ? page + 1 : null,
        lastPage: last,
      ),
    );
  }

  Future<(Map<String, dynamic>, Map<String, dynamic>)> _communityPerformerWorks(
    SafeHttpResponse response,
    String performerId,
    int page,
    WebsitePageRequest get,
  ) async {
    final data = _inertia(response, component: 'Actresses/Show')!;
    final props = catalogMap(data['props']);
    final person = catalogMap(props['actress']);
    if (_pathId(response.finalUri.path, 'actresses') != performerId ||
        _pageNumber(response.finalUri) != page ||
        person['id']?.toString() != performerId) {
      throw const CatalogSourceException(
        ScrapeSourceId.fc2cmadb,
        'Invalid performer page.',
      );
    }
    var paginator = catalogMap(props['articles']);
    _rememberCommunityPortrait(performerId, person, response.finalUri);
    final version = catalogText(data['version']);
    if (paginator['data'] is! List && version != null) {
      final deferred = await get(response.finalUri, {
        'X-Requested-With': 'XMLHttpRequest',
        'X-Inertia': 'true',
        'X-Inertia-Version': version,
        'X-Inertia-Partial-Component': 'Actresses/Show',
        'X-Inertia-Partial-Data': 'articles',
      });
      final partial = _inertia(deferred, component: 'Actresses/Show')!;
      final articleProps = catalogMap(partial['props']);
      final partialPerson = catalogMap(articleProps['actress']);
      if (_pathId(deferred.finalUri.path, 'actresses') != performerId ||
          _pageNumber(deferred.finalUri) != page ||
          (partialPerson.isNotEmpty &&
              partialPerson['id']?.toString() != performerId)) {
        throw const CatalogSourceException(
          ScrapeSourceId.fc2cmadb,
          'The deferred list did not match the performer page.',
        );
      }
      paginator = catalogMap(articleProps['articles']);
    }
    if ((catalogInt(paginator['current_page']) ?? page) != page ||
        paginator['data'] is! List) {
      throw const CatalogSourceException(
        ScrapeSourceId.fc2cmadb,
        'The performer works list was unavailable.',
      );
    }
    return (person, paginator);
  }

  Fc2Profile? _readCommunityBrowserPage(
    WebsitePage snapshot,
    String performerId,
    int page,
  ) {
    final uri = snapshot.uri;
    if (!WebsiteVerificationSite.fc2cmadb.allows(uri) ||
        _pathId(uri.path, 'actresses') != performerId ||
        _pageNumber(uri) != page) {
      return null;
    }
    Map<String, dynamic> person = const {};
    if (snapshot.data case final raw? when raw.length <= 3 * 1024 * 1024) {
      try {
        final data = catalogMap(jsonDecode(raw));
        final bootstrapUri = uri.resolve(catalogText(data['url']) ?? '');
        if (data['component'] == 'Actresses/Show' &&
            WebsiteVerificationSite.fc2cmadb.allows(bootstrapUri) &&
            _pathId(bootstrapUri.path, 'actresses') == performerId &&
            _pageNumber(bootstrapUri) == page) {
          final props = catalogMap(data['props']);
          final actress = catalogMap(props['actress']);
          final paginator = catalogMap(props['articles']);
          if (actress['id']?.toString() == performerId) {
            person = actress;
            _rememberCommunityPortrait(performerId, actress, uri);
            if (paginator['data'] is List &&
                (catalogInt(paginator['current_page']) ?? page) == page) {
              return _communityProfile(person, paginator, page);
            }
          }
        }
      } on FormatException {
        // The boot payload may be stale after a client-side navigation.
      }
    }
    final name = catalogText(person['name']) ?? catalogText(snapshot.heading);
    if (name == null) return null;
    final ids = <String>{};
    final pages = <int>{};
    for (final link in snapshot.links) {
      final target = Uri.tryParse(link);
      if (target == null || !WebsiteVerificationSite.fc2cmadb.allows(target)) {
        continue;
      }
      if (_pathId(target.path, 'articles') case final id?) ids.add(id);
      if (_pathId(target.path, 'actresses') == performerId) {
        final next = _pageNumber(target);
        if (next > page) pages.add(next);
      }
    }
    if (ids.isEmpty && !snapshot.emptyWorks) return null;
    final details = [for (final id in ids) _communityWork(id, const {})];
    final nextPages = pages.toList()..sort();
    return (
      name: name,
      details: details,
      page: CatalogWorksPage(
        _summaries(details),
        nextPage: nextPages.firstOrNull,
      ),
    );
  }

  static int _pageNumber(Uri uri) {
    final pages = uri.queryParametersAll['page'];
    if (pages == null) return 1;
    return pages.length == 1 ? int.tryParse(pages.single) ?? 0 : 0;
  }

  void close() {
    _database.close();
    _community.close();
    _official.close();
  }

  static Document _databasePage(SafeHttpResponse response) {
    _check(response, ScrapeSourceId.fc2db);
    final doc = html.parse(
      utf8.decode(response.bodyBytes, allowMalformed: true),
    );
    if (doc.querySelector('form[action="/__verify_age__"]') != null) {
      throw const Fc2DbAgeConfirmationRequired();
    }
    return doc;
  }

  static void _check(SafeHttpResponse response, ScrapeSourceId source) {
    if (response.statusCode != 200) {
      throw CatalogSourceException(
        source,
        'HTTP ${response.statusCode}.',
        status: response.statusCode,
      );
    }
  }

  static Map<String, dynamic>? _inertia(
    SafeHttpResponse response, {
    String? component,
    bool allowMissing = false,
  }) {
    const source = ScrapeSourceId.fc2cmadb;
    if (allowMissing && [404, 410].contains(response.statusCode)) return null;
    _check(response, source);
    final body = utf8.decode(response.bodyBytes, allowMalformed: true);
    final doc = body.trimLeft().startsWith('{') ? null : html.parse(body);
    final raw =
        doc?.querySelector('script[data-page="app"]')?.text ??
        doc?.querySelector('[data-page]')?.attributes['data-page'] ??
        body;
    try {
      final data = catalogMap(jsonDecode(raw));
      final status = catalogInt(catalogMap(data['props'])['status']);
      if (allowMissing && (status == 404 || status == 410)) return null;
      if ((component == null || data['component'] == component) &&
          data['props'] is Map) {
        return data;
      }
    } on FormatException {
      // Changed site pages and access gates are reported as unavailable.
    }
    throw const CatalogSourceException(source, 'Unexpected page response.');
  }
}

final class Fc2Source extends ConfirmedCatalogSource {
  Fc2Source(this.client, ScrapeSourceId source, String performerId)
    : _confirmedId = performerId,
      _discover = null,
      super(source, Fc2CatalogClient.performerUri(source, performerId));

  Fc2Source.discover(this.client, ScrapeSourceId source, this._discover)
    : _confirmedId = null,
      super(source);

  final Fc2CatalogClient client;
  final String? _confirmedId;
  final Future<String?> Function()? _discover;
  Future<String?>? _resolution;
  final _details = <Uri, ScrapeWorkDetails>{};

  Future<String?> _resolveId() =>
      _resolution ??= _discover?.call() ?? Future.value(_confirmedId);

  @override
  Future<List<ScrapeActressSearchResult>> searchActresses(String name) async {
    final performerId = await _resolveId();
    if (performerId == null) return const [];
    return [
      ScrapeActressSearchResult(
        source: id,
        name: name,
        uri: Fc2CatalogClient.performerUri(id, performerId),
      ),
    ];
  }

  @override
  Future<List<Uri>> fetchPortraits() async {
    final performerId = await _resolveId();
    if (performerId == null) return const [];
    return id == ScrapeSourceId.fc2cmadb
        ? client.communityPortraits(performerId)
        : client.databasePortraits(performerId);
  }

  @override
  Future<CatalogWorksPage> readWorksPage(int page) async {
    final performerId = await _resolveId();
    if (performerId == null) {
      throw CatalogSourceException(id, 'Performer was not found.');
    }
    final result = await client.profile(
      id,
      performerId,
      page,
      allowBrowser: true,
    );
    for (final work in result.details) {
      _details[work.sourceUri!] = work;
    }
    return result.page;
  }

  @override
  Future<ScrapeWorkDetails> fetchWorkDetails(ScrapeWorkSummary work) async {
    final details = _details[work.detailUri];
    final productId = fc2ProductId(work.code ?? '');
    if (details == null || productId == null) {
      throw CatalogSourceException(id, 'Missing catalog work details.');
    }
    var enriched = details;
    try {
      if (id == ScrapeSourceId.fc2db) {
        final result = await client._databaseWork(productId);
        enriched = mergeFc2WorkMetadata(enriched, result?.$1);
      } else {
        final article = await client._communityArticle(
          productId,
          searchOnMissing: true,
        );
        if (article != null) {
          final articleDetails = _communityWork(
            productId,
            article.work,
          ).copyWith(sourceUri: article.uri);
          enriched = mergeFc2WorkMetadata(enriched, articleDetails);
          if (article.data['component'] == 'Articles/Show') {
            final cast = await client._communityCast(article.uri, article.data);
            enriched = enriched.copyWith(
              performers: cast.map(_workPerformer).toList(),
            );
          }
        }
      }
    } on Exception {
      // Keep the metadata already read from the performer page or article.
    }
    try {
      enriched = mergeFc2WorkMetadata(
        enriched,
        await client.officialWork(productId, id),
      );
    } on Exception {
      // Catalog data stays useful when the publisher removes or blocks a page.
    }
    return enriched.copyWith(
      imageUris: await client._collectCovers(
        enriched.imageUris,
        productId,
        database: id != ScrapeSourceId.fc2db,
        community: id != ScrapeSourceId.fc2cmadb,
      ),
    );
  }

  @override
  bool acceptsImageUri(Uri uri) => acceptsFc2Cover(uri);

  @override
  bool acceptsPortraitUri(Uri uri) => id == ScrapeSourceId.fc2cmadb
      ? _acceptsCommunityPortrait(uri)
      : acceptsFc2Portrait(uri);

  @override
  void close() => client.close();
}

bool acceptsFc2Portrait(Uri uri) =>
    _acceptsPortraitLocation(uri) && uri.host == 'img.fc2db.net';

bool _acceptsCommunityPortrait(Uri uri) =>
    _acceptsPortraitLocation(uri) &&
    (uri.host == 'fc2cmadb.com' ||
        uri.host.endsWith('.fc2cmadb.com') ||
        acceptsFc2Cover(uri));

bool _acceptsPortraitLocation(Uri uri) =>
    uri.scheme == 'https' &&
    uri.userInfo.isEmpty &&
    uri.port == 443 &&
    uri.path.isNotEmpty &&
    !RegExp(
      r'placeholder|no[-_]?(?:image|photo|avatar)|default(?:[-_]?(?:image|photo|avatar))?\.',
      caseSensitive: false,
    ).hasMatch(uri.path);

bool acceptsFc2Cover(Uri uri) =>
    uri.scheme == 'https' &&
    uri.userInfo.isEmpty &&
    (!uri.hasPort || uri.port == 443) &&
    (uri.host == 'img.fc2db.net' ||
        _fc2StorageHost.hasMatch(uri.host) ||
        _fc2ThumbnailOriginal(uri) != null);

final _fc2StorageHost = RegExp(r'^storage\d+\.contents\.fc2\.com$');

Uri? _fc2ThumbnailOriginal(Uri uri) {
  if (uri.scheme != 'https' ||
      uri.userInfo.isNotEmpty ||
      uri.port != 443 ||
      uri.host != 'contents-thumbnail2.fc2.com') {
    return null;
  }
  final segments = uri.pathSegments;
  if (segments.length < 3 ||
      segments.first != 'w276' ||
      !_fc2StorageHost.hasMatch(segments[1])) {
    return null;
  }
  final filePath = segments.skip(2);
  if (filePath.any(
    (part) =>
        part == '.' ||
        part == '..' ||
        part.contains('/') ||
        part.contains('\\'),
  )) {
    return null;
  }
  return Uri(scheme: 'https', host: segments[1], pathSegments: filePath);
}

String? _validId(Object? value) =>
    fc2ProductId(value?.toString() ?? '', allowBare: true);

String? _pathId(String path, String section) {
  final match = RegExp('^/$section/([0-9]+)/*\$').firstMatch(path);
  return _validId(match?.group(1));
}

Map<String, dynamic> _schema(Document doc, String type) {
  for (final script in doc.querySelectorAll(
    'script[type="application/ld+json"]',
  )) {
    try {
      final value = catalogMap(jsonDecode(script.text));
      if (value['@type'] == type) return value;
    } on FormatException {
      continue;
    }
  }
  return const {};
}

List<Uri> _images(Object? source, Uri base) => [
  for (final value in source is List ? source : [source])
    if (catalogText(value) ?? catalogText(catalogMap(value)['url'])
        case final String path)
      if (Uri.tryParse(path) case final Uri relative)
        if (base.resolveUri(relative) case final Uri uri)
          if (acceptsFc2Cover(uri)) ...[?_fc2ThumbnailOriginal(uri), uri],
];

String? _japaneseDate(Object? value) {
  final text = catalogText(value);
  if (text == null) return null;
  final match = RegExp(
    r'(\d{4})[年/.-]\s*(\d{1,2})[月/.-]\s*(\d{1,2})',
  ).firstMatch(text);
  if (match == null) return catalogDate(text);
  return '${match[1]}-${match[2]!.padLeft(2, '0')}-${match[3]!.padLeft(2, '0')}';
}

int? _clockDuration(String? text) => parseWorkDurationMinutes(
  RegExp(r'\b(?:\d{1,2}:)?\d{1,2}:\d{2}\b').firstMatch(text ?? '')?.group(0),
);

T? _labeledValue<T>(
  Document doc,
  Set<String> labels,
  T? Function(Object? value) parse,
) {
  for (final label in doc.querySelectorAll('dt, th')) {
    if (!labels.contains(label.text.trim())) continue;
    final next = label.nextElementSibling?.text;
    final value = parse(next);
    if (value != null) return value;
  }
  return null;
}

ScrapeWorkDetails _communityWork(String id, Map<String, dynamic> row) {
  const source = ScrapeSourceId.fc2cmadb;
  final uri = Fc2CatalogClient.workUri(source, id);
  return ScrapeWorkDetails(
    source: source,
    code: fc2WorkCode(id),
    title: catalogText(row['title']) ?? fc2WorkCode(id),
    releaseDate: catalogDate(row['release_date']),
    publisher: catalogText(catalogMap(row['writer'])['name']),
    durationMinutes: parseWorkDurationMinutes(
      row['duration'],
      numericSeconds: true,
    ),
    imageUris: _images(row['image_url'], uri),
    sourceUri: uri,
  );
}

WorkPerformer _workPerformer(CatalogPerformer person) => WorkPerformer(
  name: person.name,
  source: person.source,
  sourceUri: Fc2CatalogClient.performerUri(person.source, person.id),
);

List<ScrapeWorkSummary> _summaries(List<ScrapeWorkDetails> details) => [
  for (final work in details)
    ScrapeWorkSummary(
      source: work.source,
      code: work.code,
      title: work.title,
      detailUri: work.sourceUri!,
      releaseDate: work.releaseDate,
    ),
];

ScrapeWorkDetails mergeFc2WorkMetadata(
  ScrapeWorkDetails base,
  ScrapeWorkDetails? preferred,
) {
  if (preferred == null) return base;
  final hasPreferredTitle =
      preferred.title.trim().isNotEmpty && preferred.title != preferred.code;
  ScrapeWorkDetails owner(String field, Object? oldValue, Object? newValue) {
    if (newValue == null) return base;
    if (oldValue == null) return preferred;
    return _metadataPriority(base, field) > _metadataPriority(preferred, field)
        ? base
        : preferred;
  }

  final durationOwner = owner(
    'duration_minutes',
    base.durationMinutes,
    preferred.durationMinutes,
  );
  final sellerOwner = owner('publisher', base.publisher, preferred.publisher);
  final fieldOwners = {
    'title': hasPreferredTitle ? preferred : base,
    'release_date': preferred.releaseDate == null ? base : preferred,
    'duration_minutes': durationOwner,
    'studio': preferred.studio == null ? base : preferred,
    'publisher': sellerOwner,
    'series': preferred.series == null ? base : preferred,
  };
  return ScrapeWorkDetails(
    source: preferred.source,
    code: base.code,
    rawCode: preferred.rawCode ?? base.rawCode,
    title: hasPreferredTitle ? preferred.title : base.title,
    releaseDate: preferred.releaseDate ?? base.releaseDate,
    durationMinutes: durationOwner.durationMinutes,
    studio: preferred.studio ?? base.studio,
    publisher: sellerOwner.publisher,
    series: preferred.series ?? base.series,
    performerCount: preferred.performerCount ?? base.performerCount,
    performers: [...?preferred.performers, ...?base.performers],
    description: preferred.description ?? base.description,
    imageUris: {...preferred.imageUris, ...base.imageUris}.toList(),
    sourceUri: base.sourceUri,
    externalIdentity: preferred.externalIdentity ?? base.externalIdentity,
    catalogEvidence: {
      ...preferred.catalogEvidence,
      ...base.catalogEvidence,
    }.toList(),
    fieldSources: {
      for (final entry in fieldOwners.entries)
        entry.key:
            entry.value.fieldSources[entry.key] ??
            WorkFieldSourceEvidence(
              source: entry.value.source.storageValue,
              sourceUri: entry.value.sourceUri,
            ),
    },
  );
}

int _metadataPriority(ScrapeWorkDetails details, String field) =>
    switch (details.fieldSources[field]?.source ??
    details.source.storageValue) {
      'fc2' => 3,
      'fc2db' => 2,
      'fc2cmadb' => 1,
      _ => 0,
    };
