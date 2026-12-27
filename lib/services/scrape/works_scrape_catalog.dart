part of '../works_scrape_service.dart';

extension _WorksScrapeCatalog on WorksScrapeService {
  Future<_CollectedSource> _collectSource({
    required ScrapeSource source,
    required List<String> queries,
    required WorksScrapeCancellationToken? cancellationToken,
    required bool includeWorks,
    void Function(ScrapeCollectionProgress progress)? onCollectionProgress,
    bool Function(List<ScrapeWorkSummary> pageWorks)? shouldStopAfterPage,
  }) async {
    final diagnostics = source is ScrapeSourceDiagnosticsProvider
        ? source as ScrapeSourceDiagnosticsProvider
        : null;
    diagnostics?.resetRunDiagnostic();
    final pages = <String, ScrapeActressPage>{};
    final matches = <String, ScrapeActressSearchResult>{};
    final completedUris = <String>{};
    final summaries = <ScrapeWorkSummary>[];
    Object? lastError;
    Object? lastSearchError;
    Object? sourceTermination;
    var matched = false;
    var traversed = false;
    for (final query in queries) {
      if (_isCancelled(cancellationToken) || sourceTermination != null) {
        break;
      }
      List<ScrapeActressSearchResult> results;
      try {
        results = await source.searchActresses(query);
      } on JavBusVerificationRequiredException {
        rethrow;
      } on JavBusVerificationCancelledException catch (error) {
        lastSearchError = error;
        sourceTermination = error;
        break;
      } catch (error) {
        // A single name/alias search can legitimately fail while a later
        // alias still finds the exact actress. Do not turn that superseded
        // query failure into a partial source result.
        lastSearchError = error;
        continue;
      }
      if (_isCancelled(cancellationToken)) {
        break;
      }
      final queryKey = _actressNameKey(query);
      for (final actress in results.where(
        (result) => _actressNameKey(result.name) == queryKey,
      )) {
        if (_isCancelled(cancellationToken) || sourceTermination != null) {
          break;
        }
        matched = true;
        final uriKey = actress.uri.toString();
        if (completedUris.contains(uriKey)) {
          continue;
        }
        matches[uriKey] = actress;
        try {
          final page = await source.fetchActressPage(actress);
          if (_isCancelled(cancellationToken)) {
            break;
          }
          pages[uriKey] = page;
          if (!includeWorks) {
            traversed = true;
            completedUris.add(uriKey);
            continue;
          }
          try {
            final sourceWorks = await source.fetchActressWorks(
              actress,
              firstPage: page,
              isCancelled: () => _isCancelled(cancellationToken),
              onProgress: onCollectionProgress,
              shouldStopAfterPage: shouldStopAfterPage,
            );
            if (_isCancelled(cancellationToken)) {
              break;
            }
            summaries.addAll(sourceWorks);
            traversed = true;
            completedUris.add(uriKey);
          } on JavBusVerificationRequiredException {
            rethrow;
          } on JavBusVerificationCancelledException catch (error) {
            lastError = error;
            sourceTermination = error;
            break;
          } catch (error) {
            lastError = error;
          }
        } on JavBusVerificationRequiredException {
          rethrow;
        } on JavBusVerificationCancelledException catch (error) {
          lastError = error;
          sourceTermination = error;
          break;
        } catch (error) {
          lastError = error;
        }
      }
      if (sourceTermination != null) break;
    }
    if (!matched && lastError == null) {
      lastError = lastSearchError;
    }
    final sourceDiagnostic = diagnostics?.lastRunDiagnostic;
    final state =
        _isCancelled(cancellationToken) ||
            sourceTermination is JavBusVerificationCancelledException
        ? ScrapeSourceRunState.cancelled
        : sourceDiagnostic?.state ??
              (traversed
                  ? (summaries.isEmpty
                        ? ScrapeSourceRunState.zeroResults
                        : lastError == null
                        ? ScrapeSourceRunState.success
                        : ScrapeSourceRunState.partial)
                  : matched
                  ? _sourceStateForError(lastError)
                  : lastSearchError == null
                  ? ScrapeSourceRunState.unavailable
                  : _sourceStateForError(lastSearchError));
    return _CollectedSource(
      source: source,
      pages: pages,
      summaries: summaries,
      result: ScrapeSourceRunResult(
        source: source.id,
        state: state,
        discovered: summaries.length,
        error: sourceDiagnostic?.error ?? lastError,
      ),
    );
  }

  Future<_SourceCollectionOutcome> _collectSourceSafely({
    required ScrapeSource source,
    required List<String> queries,
    required WorksScrapeCancellationToken? cancellationToken,
    required bool includeWorks,
    void Function(ScrapeCollectionProgress progress)? onCollectionProgress,
    bool Function(List<ScrapeWorkSummary> pageWorks)? shouldStopAfterPage,
  }) async {
    try {
      final collected = await _collectSource(
        source: source,
        queries: queries,
        cancellationToken: cancellationToken,
        includeWorks: includeWorks,
        onCollectionProgress: onCollectionProgress,
        shouldStopAfterPage: shouldStopAfterPage,
      );
      return _SourceCollectionOutcome(
        collected: collected,
        result: collected.result,
      );
    } catch (error) {
      return _SourceCollectionOutcome(
        result: ScrapeSourceRunResult(
          source: source.id,
          state: _isCancelled(cancellationToken)
              ? ScrapeSourceRunState.cancelled
              : _sourceStateForError(error),
          error: error,
        ),
      );
    }
  }

  ScrapeSourceRunState _sourceStateForError(Object? error) {
    if (error is WebsiteVerificationRequiredException) {
      return ScrapeSourceRunState.verificationRequired;
    }
    if (error is CatalogSourceException) return error.state;
    if (error is JavBusVerificationRequiredException) {
      return ScrapeSourceRunState.verificationRequired;
    }
    if (error is JavBusVerificationCancelledException) {
      return ScrapeSourceRunState.cancelled;
    }
    if (error is JavBusRequestException) {
      return switch (error.kind) {
        JavBusFailureKind.verificationRequired =>
          ScrapeSourceRunState.verificationRequired,
        JavBusFailureKind.blocked => ScrapeSourceRunState.blocked,
        JavBusFailureKind.rateLimited => ScrapeSourceRunState.rateLimited,
        JavBusFailureKind.timeout => ScrapeSourceRunState.timedOut,
        JavBusFailureKind.cancelled => ScrapeSourceRunState.cancelled,
        JavBusFailureKind.notFound ||
        JavBusFailureKind.parserInvalid ||
        JavBusFailureKind.transport ||
        JavBusFailureKind.transientTransport => ScrapeSourceRunState.failed,
      };
    }
    if (error is AvBaseRequestException) {
      return switch (error.kind) {
        AvBaseFailureKind.blocked => ScrapeSourceRunState.blocked,
        AvBaseFailureKind.rateLimited => ScrapeSourceRunState.rateLimited,
        AvBaseFailureKind.timeout => ScrapeSourceRunState.timedOut,
        AvBaseFailureKind.cancelled => ScrapeSourceRunState.cancelled,
        AvBaseFailureKind.notFound ||
        AvBaseFailureKind.parserInvalid ||
        AvBaseFailureKind.transport ||
        AvBaseFailureKind.transientTransport => ScrapeSourceRunState.failed,
      };
    }
    if (error is AvWikiRequestException) {
      return switch (error.kind) {
        AvWikiFailureKind.blocked => ScrapeSourceRunState.blocked,
        AvWikiFailureKind.rateLimited => ScrapeSourceRunState.rateLimited,
        AvWikiFailureKind.timeout => ScrapeSourceRunState.timedOut,
        AvWikiFailureKind.cancelled => ScrapeSourceRunState.cancelled,
        AvWikiFailureKind.notFound ||
        AvWikiFailureKind.parserInvalid ||
        AvWikiFailureKind.transport ||
        AvWikiFailureKind.transientTransport => ScrapeSourceRunState.failed,
      };
    }
    if (error is AvWikiPageLimitException) {
      return ScrapeSourceRunState.failed;
    }
    return ScrapeSourceRunState.failed;
  }

  String _actressNameKey(String value) {
    return value.trim().toLowerCase().replaceAll(RegExp(r'[\s　]+'), '');
  }
}

final class _CollectedSource {
  const _CollectedSource({
    required this.source,
    required this.pages,
    required this.summaries,
    required this.result,
  });

  final ScrapeSource source;
  final Map<String, ScrapeActressPage> pages;
  final List<ScrapeWorkSummary> summaries;
  final ScrapeSourceRunResult result;
}

final class _SourceCollectionOutcome {
  const _SourceCollectionOutcome({this.collected, required this.result});

  final _CollectedSource? collected;
  final ScrapeSourceRunResult result;
}
