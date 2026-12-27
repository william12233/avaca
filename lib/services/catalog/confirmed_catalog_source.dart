import '../../models/scrape_source_settings.dart';
import '../../models/scraped_actress_details.dart';
import '../scrape/scrape_models.dart';
import '../scrape/scrape_source.dart';

class CatalogSourceException implements Exception {
  const CatalogSourceException(this.source, this.message, {this.status});

  final ScrapeSourceId source;
  final String message;
  final int? status;

  ScrapeSourceRunState get state => switch (status) {
    401 || 403 => ScrapeSourceRunState.blocked,
    429 => ScrapeSourceRunState.rateLimited,
    _ => ScrapeSourceRunState.failed,
  };

  @override
  String toString() => '${source.catalogLabel}: $message';
}

final class CatalogWorksPage {
  const CatalogWorksPage(this.works, {this.nextPage, this.lastPage});

  final List<ScrapeWorkSummary> works;
  final int? nextPage;
  final int? lastPage;
}

/// Adapts a user-confirmed profile to the existing background scrape pipeline.
abstract class ConfirmedCatalogSource
    implements ScrapeSource, ScrapeSourceDiagnosticsProvider {
  ConfirmedCatalogSource(this.id, [this.performerUri]);

  @override
  final ScrapeSourceId id;
  final Uri? performerUri;

  @override
  ScrapeSourceRunDiagnostic? lastRunDiagnostic;

  @override
  void resetRunDiagnostic() => lastRunDiagnostic = null;

  @override
  Future<List<ScrapeActressSearchResult>> searchActresses(String name) async =>
      [
        if (performerUri case final Uri uri)
          ScrapeActressSearchResult(source: id, name: name, uri: uri),
      ];

  @override
  Future<ScrapeActressPage> fetchActressPage(
    ScrapeActressSearchResult actress,
  ) async => ScrapeActressPage(
    source: id,
    details: ScrapedActressDetails(name: actress.name),
  );

  Future<CatalogWorksPage> readWorksPage(int page);

  Future<List<Uri>> fetchPortraits() async => const [];

  bool acceptsPortraitUri(Uri uri) => acceptsImageUri(uri);

  @override
  Future<List<ScrapeWorkSummary>> fetchActressWorks(
    ScrapeActressSearchResult actress, {
    required ScrapeActressPage firstPage,
    bool Function()? isCancelled,
    void Function(ScrapeCollectionProgress progress)? onProgress,
    bool Function(List<ScrapeWorkSummary> pageWorks)? shouldStopAfterPage,
  }) async {
    final works = <String, ScrapeWorkSummary>{};
    int? page = 1;
    try {
      while (page != null && isCancelled?.call() != true) {
        final result = await readWorksPage(page);
        final previousCount = works.length;
        for (final work in result.works) {
          works.putIfAbsent(work.detailUri.toString(), () => work);
        }
        final next = result.nextPage;
        if ((next != null && next <= page) ||
            (page > 1 && works.length == previousCount)) {
          throw CatalogSourceException(
            id,
            'Catalog pagination stopped advancing.',
          );
        }
        onProgress?.call(
          ScrapeCollectionProgress(
            currentPage: page,
            totalPages: result.lastPage ?? next ?? page,
            discovered: works.length,
            newWorks: result.works,
          ),
        );
        // Tracking early stop: this catalog pages newest-first, so a page
        // whose codes are all already known means older pages hold nothing
        // new for the check.
        if (shouldStopAfterPage?.call(result.works) ?? false) break;
        page = next;
      }
    } on Object catch (error) {
      if (works.isEmpty) rethrow;
      lastRunDiagnostic = ScrapeSourceRunDiagnostic(
        state: ScrapeSourceRunState.partial,
        error: error,
      );
    }
    return works.values.toList(growable: false);
  }
}

String? catalogText(Object? value) {
  final trimmed = value is String ? value.trim() : null;
  return trimmed == null || trimmed.isEmpty ? null : trimmed;
}

Map<String, dynamic> catalogMap(Object? value) =>
    value is Map<String, dynamic> ? value : const {};

List<Map<String, dynamic>> catalogRows(Object? value) =>
    value is List ? value.whereType<Map<String, dynamic>>().toList() : const [];

int? catalogInt(Object? value) =>
    value is int ? value : int.tryParse(value?.toString() ?? '');

String? catalogDate(Object? value) {
  final text = catalogText(value);
  final match = text == null
      ? null
      : RegExp(r'^\d{4}-\d{2}-\d{2}').firstMatch(text)?.group(0);
  return match;
}

int? catalogMinutes(int? seconds) =>
    seconds != null && seconds > 0 ? (seconds / 60).ceil() : null;
