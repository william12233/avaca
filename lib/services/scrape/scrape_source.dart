import '../../models/scrape_source_settings.dart';
import 'scrape_models.dart';

final class ScrapeCollectionProgress {
  const ScrapeCollectionProgress({
    required this.currentPage,
    required this.totalPages,
    required this.discovered,
    this.newWorks = const [],
  });

  final int currentPage;
  final int totalPages;
  final int discovered;
  final List<ScrapeWorkSummary> newWorks;
}

abstract interface class ScrapeSource {
  ScrapeSourceId get id;

  Future<List<ScrapeActressSearchResult>> searchActresses(String name);

  Future<ScrapeActressPage> fetchActressPage(ScrapeActressSearchResult actress);

  /// Collects the actress catalog, newest first.
  ///
  /// [shouldStopAfterPage] is the lightweight tracking early stop: it is
  /// consulted after every successfully fetched catalog page (including the
  /// first) with that page's works, and paging ends when it returns true.
  /// It is never consulted for a page that failed to load, so an unknown
  /// page can never be skipped. Sources must return everything collected up
  /// to and including the page that triggered the stop.
  Future<List<ScrapeWorkSummary>> fetchActressWorks(
    ScrapeActressSearchResult actress, {
    required ScrapeActressPage firstPage,
    bool Function()? isCancelled,
    void Function(ScrapeCollectionProgress progress)? onProgress,
    bool Function(List<ScrapeWorkSummary> pageWorks)? shouldStopAfterPage,
  });

  Future<ScrapeWorkDetails> fetchWorkDetails(ScrapeWorkSummary work);

  bool acceptsImageUri(Uri uri);

  void close();
}

/// Optional capability for conditional provenance escalation.  A source that
/// implements this interface can answer one exact canonical work code without
/// collecting the actress catalog again.
abstract interface class ScrapeSourceWorkCodeLookup {
  Future<ScrapeWorkDetails?> fetchWorkDetailsByCode(String canonicalCode);
}

/// Optional source-owned diagnostics for partial pagination or access
/// problems. Sources that do not need this remain compatible with the base
/// interface.
abstract interface class ScrapeSourceDiagnosticsProvider {
  ScrapeSourceRunDiagnostic? get lastRunDiagnostic;

  void resetRunDiagnostic();
}
