import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:path/path.dart' as path;

import '../core/database.dart';
import '../core/resource_policy.dart';
import '../models/scrape_source_settings.dart';
import '../models/scrape_exclusion_policy.dart';
import '../models/scrape_work_category.dart';
import '../models/scraped_actress_details.dart';
import '../models/work.dart';
import '../models/work_scrape_options.dart';
import 'avbase/avbase_models.dart';
import 'avwiki/avwiki_models.dart';
import 'catalog/confirmed_catalog_source.dart';
import 'catalog/catalog_image.dart';
import 'catalog/fc2_source.dart';
import 'catalog/public_western_catalog.dart';
import 'javbus/javbus_client.dart';
import 'javbus/javbus_scrape_source.dart';
import 'javbus/javbus_verification.dart';
import 'javbus/prefix_route_repository.dart';
import 'javbus/work_image_downloader.dart';
import 'javbus/work_image_policy.dart';
import 'safe_image.dart';
import 'scrape/scrape_category_classifier.dart';
import 'scrape/scrape_classification_context.dart';
import 'scrape/scrape_image_downloader.dart';
import 'scrape/scrape_models.dart';
import 'scrape_run_observer.dart';
import 'scrape/scrape_source.dart';
import 'scrape/scrape_source_registry.dart';
import 'scrape/work_identity.dart';
import 'website_verification.dart';

abstract interface class ActressImageDownloader {
  Future<String> download(Uri uri, String targetPath);
}

class HttpActressImageDownloader implements ActressImageDownloader {
  HttpActressImageDownloader({
    BinaryTransport? transport,
    JavBusBinarySession? authenticatedTransport,
  }) : assert(transport == null || authenticatedTransport == null),
       _authenticatedTransport = authenticatedTransport,
       _transport = authenticatedTransport == null
           ? transport ??
                 HttpBinaryTransport(
                   allowedHosts: const {'www.javbus.com'},
                   maxBytes: 5 * 1024 * 1024,
                 )
           : null;

  final BinaryTransport? _transport;
  final JavBusBinarySession? _authenticatedTransport;

  @override
  Future<String> download(Uri uri, String targetPath) async {
    final response =
        await (_authenticatedTransport?.getBinary(uri) ?? _transport!.get(uri));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw WorksScrapeException('Actress image request failed: $uri');
    }
    final bytes = response.bytes;
    if (!isSafeDecodableImage(bytes)) {
      throw WorksScrapeException('Actress image is invalid: $uri');
    }
    final file = File(targetPath);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  void close() {
    final transport = _transport;
    if (transport is HttpBinaryTransport) {
      transport.close();
    }
  }
}

enum ActressImageSyncStatus {
  notRequested,
  replaced,
  kept,
  unavailable,
  downloadFailed,
  databaseFailed,
}

class WorksScrapeCancellationToken {
  bool _cancelled = false;
  bool _paused = false;

  /// A pause is a cooperative stop for the current run; it is not a
  /// terminal cancellation. The coordinator will create a fresh token when
  /// the paused job is resumed.
  bool get isPauseRequested => _paused;
  bool get isCancelRequested => _cancelled;
  bool get isCancelled => isCancelRequested;
  bool get isPaused => isPauseRequested;
  bool get shouldStop => isCancelRequested || isPauseRequested;

  void cancel() {
    _cancelled = true;
    _paused = false;
  }

  void pause() {
    if (!_cancelled) _paused = true;
  }

  void resume() {
    if (!_cancelled) _paused = false;
  }
}

enum WorksScrapePhase {
  collectingSources,
  syncingActress,
  fetchingDetails,
  resolvingWorks,
  savingWorks,
  downloadingImages,
  completed,
}

enum WorksScrapeFailureStage { fetchingDetails, resolvingWorks, savingWorks }

enum WorksScrapeFailureReason {
  detailsUnavailable,
  detailCodeMismatch,
  invalidCode,
  databaseSaveFailed,
}

final class WorksScrapeFailure {
  const WorksScrapeFailure({
    required this.code,
    required this.stage,
    required this.reason,
    this.source,
    this.error,
  });

  final String code;
  final WorksScrapeFailureStage stage;
  final WorksScrapeFailureReason reason;
  final ScrapeSourceId? source;
  final Object? error;
}

final class WorksScrapeImageFailure {
  const WorksScrapeImageFailure({
    required this.code,
    required this.variants,
    this.missingFromSource = false,
  });

  final String code;
  final List<WorkImageVariant> variants;
  final bool missingFromSource;
}

final class WorksScrapeSourceProgress {
  const WorksScrapeSourceProgress({
    required this.phase,
    required this.current,
    required this.total,
    this.totalKnown = false,
    this.workCode,
    this.discovered = 0,
  });

  final WorksScrapePhase phase;
  final int current;
  final int total;
  final bool totalKnown;
  final String? workCode;
  final int discovered;

  bool get hasKnownTotal => totalKnown;
}

class WorksScrapeProgress {
  const WorksScrapeProgress({
    required this.current,
    required this.total,
    required this.saved,
    required this.excluded,
    required this.failed,
    this.totalKnown = false,
    this.phase = WorksScrapePhase.savingWorks,
    this.source,
    this.workCode,
    this.sourceProgress = const {},
    this.detailsSource,
    this.worksSources = const [],
    this.rawDiscovered = 0,
    this.duplicateCount = 0,
    this.detailCompleted = 0,
    this.detailTotal = 0,
    this.supplementalEvidenceCompleted = 0,
    this.supplementalEvidenceTotal = 0,
    this.review = 0,
  });

  final WorksScrapePhase phase;
  final int current;
  final int total;
  final int saved;
  final int excluded;
  final int failed;
  final bool totalKnown;
  final ScrapeSourceId? source;
  final String? workCode;
  final Map<ScrapeSourceId, WorksScrapeSourceProgress> sourceProgress;

  bool get hasKnownTotal => totalKnown;

  /// The source currently responsible for actress profile synchronization.
  ///
  /// This is presentation metadata. It keeps a details-only source from being
  /// rendered as a work source when the same source run result has no works.
  final ScrapeSourceId? detailsSource;

  /// Sources that participate in the aggregate work pipeline.
  ///
  /// The list is intentionally source-oriented so adding another works source
  /// only adds another row to the dialog.
  final List<ScrapeSourceId> worksSources;
  final int rawDiscovered;
  final int duplicateCount;
  final int detailCompleted;
  final int detailTotal;
  final int supplementalEvidenceCompleted;
  final int supplementalEvidenceTotal;
  final int review;

  int get confidentKeep => saved > review ? saved - review : 0;
}

class WorksScrapeResult {
  const WorksScrapeResult({
    required this.saved,
    required this.excluded,
    required this.failed,
    required this.cancelled,
    this.review = 0,
    this.actressImageStatus = ActressImageSyncStatus.notRequested,
    this.actressImageDimensions,
    this.partialSuccess = false,
    this.sourceResults = const {},
    this.failedWorks = const [],
    this.imageFailures = const [],
    this.detailsSource,
    this.worksSources = const [],
  });

  final int saved;
  final int excluded;
  final int failed;
  final bool cancelled;
  final int review;
  final ActressImageSyncStatus actressImageStatus;
  final ImageDimensions? actressImageDimensions;
  final bool partialSuccess;
  final Map<ScrapeSourceId, ScrapeSourceRunResult> sourceResults;
  final List<WorksScrapeFailure> failedWorks;
  final List<WorksScrapeImageFailure> imageFailures;

  /// The source that supplied actress details, separate from work sources.
  final ScrapeSourceId? detailsSource;

  /// Work sources whose results were merged into the aggregate counters.
  final List<ScrapeSourceId> worksSources;

  int get confidentKeep => saved > review ? saved - review : 0;
}

class WorksScrapeException implements Exception {
  const WorksScrapeException(this.message);

  final String message;

  @override
  String toString() => message;
}

class WorksScrapeService {
  WorksScrapeService({
    required this.db,
    JavBusClient? client,
    Map<ScrapeSourceId, ScrapeSource>? sources,
    WorkImageDownloader? workImageDownloader,
    ActressImageDownloader? actressImageDownloader,
    this.imageUriDownloader,
    String? imageDirectory,
    this.javBusDetailDelay = const Duration(milliseconds: 600),
    List<ScrapeSourceId> categoryEvidenceSources = const [],
  }) : sources = sources ?? _singleJavBusSource(client),
       workImageDownloader =
           workImageDownloader ??
           WorkImageDownloader(
             routeRepository: PrefixRouteRepository.forDatabase(db),
           ),
       actressImageDownloader =
           actressImageDownloader ?? HttpActressImageDownloader(),
       imageDirectory = imageDirectory ?? path.join(db.imgDir, 'scraped'),
       categoryEvidenceSources = List.unmodifiable(categoryEvidenceSources);

  final AppDatabase db;
  final Map<ScrapeSourceId, ScrapeSource> sources;
  final WorkImageDownloader workImageDownloader;
  final ActressImageDownloader actressImageDownloader;
  final ScrapeImageUriDownloader? imageUriDownloader;
  final String imageDirectory;
  final Duration javBusDetailDelay;
  final List<ScrapeSourceId> categoryEvidenceSources;
  final _AsyncSemaphore _imageSemaphore = _AsyncSemaphore(
    ResourcePolicy.maxConcurrentImageDownloads,
  );
  ScrapeRunObserver? _observer;
  final Map<ScrapeSourceId, WorksScrapeSourceProgress> _sourceProgress = {};
  ScrapeSourceId? _detailsSource;
  List<ScrapeSourceId> _worksSources = const [];
  int _rawDiscovered = 0;
  int _duplicateCount = 0;
  int _detailCompleted = 0;
  int _detailTotal = 0;
  int _uniqueTotal = 0;
  int _supplementalEvidenceCompleted = 0;
  int _supplementalEvidenceTotal = 0;
  int _skippedExistingCount = 0;

  static Map<ScrapeSourceId, ScrapeSource> _singleJavBusSource(
    JavBusClient? client,
  ) {
    if (client == null) {
      throw ArgumentError('Either client or sources must be supplied.');
    }
    return {ScrapeSourceId.javbus: JavBusScrapeSource(client)};
  }

  void close() {
    final closed = <ScrapeSource>{};
    for (final source in sources.values) {
      if (closed.add(source)) {
        source.close();
      }
    }
    workImageDownloader.close();
    final imageDownloader = imageUriDownloader;
    imageDownloader?.close();
    final downloader = actressImageDownloader;
    if (downloader is HttpActressImageDownloader) {
      downloader.close();
    }
  }

  Future<WorksScrapeResult> scrape({
    required int actressId,
    required String actressName,
    List<String> aliases = const [],
    required WorkScrapeOptions options,
    ScrapeSourceSettings? sourceSettings,
    WorksScrapeCancellationToken? cancellationToken,
    void Function(WorksScrapeProgress progress)? onProgress,
    ScrapeRunObserver? observer,
    ScrapePolicySnapshot? policySnapshot,
  }) async {
    _observer = observer;
    _sourceProgress.clear();
    _detailsSource = null;
    _worksSources = const [];
    _rawDiscovered = 0;
    _duplicateCount = 0;
    _detailCompleted = 0;
    _detailTotal = 0;
    _uniqueTotal = 0;
    _supplementalEvidenceCompleted = 0;
    _supplementalEvidenceTotal = 0;
    _skippedExistingCount = 0;
    final name = actressName.trim();
    if (name.isEmpty) {
      throw const WorksScrapeException('Actress name is empty.');
    }
    _notify(
      onProgress,
      0,
      0,
      0,
      0,
      0,
      phase: WorksScrapePhase.collectingSources,
    );
    final settings = sourceSettings ?? const ScrapeSourceSettings();
    final queries = _queries(name, aliases);
    final classificationContext = ScrapeClassificationContext(
      targetActressName: name,
      targetAliases: aliases,
    );
    final existingWorkStates = options.fillMissingOnly
        ? _indexExistingWorks(await db.getWorksForActress(actressId))
        : const <String, _ExistingWorkState>{};
    final existingActress = await db.getActressById(actressId);
    final requestedWorkIds = ScrapeSourceRegistry.resolveWorksSources(
      settings.worksSources,
    );
    final usesJapaneseSources = requestedWorkIds.any(
      ScrapeWorksGroup.japanese.sources.contains,
    );
    final hasActressImage =
        existingActress != null && _hasActressImage(existingActress);
    final groupedPortraits = options.replaceActressImageByGroup != null;
    final replaceJapanesePortrait =
        usesJapaneseSources &&
        options.replacesActressImageFor(ScrapeWorksGroup.japanese);
    final replaceWesternPortrait =
        requestedWorkIds.contains(perverzijaSource) &&
        options.replacesActressImageFor(ScrapeWorksGroup.western);
    final usesFc2Sources = requestedWorkIds.any((source) => source.isFc2);
    final catalogReplacementSources = {
      if (usesFc2Sources &&
          options.replacesActressImageFor(ScrapeWorksGroup.fc2))
        ...ScrapeWorksGroup.fc2.sources,
      if (replaceWesternPortrait) perverzijaSource,
    };
    final replaceCatalogPortrait =
        catalogReplacementSources.isNotEmpty &&
        (!usesJapaneseSources || (groupedPortraits && hasActressImage));
    final useCatalogPortraits =
        existingActress != null &&
        (replaceCatalogPortrait ||
            (!usesJapaneseSources &&
                !hasActressImage &&
                (sources.containsKey(perverzijaSource) || usesFc2Sources)));
    final detailsOptions = options.copyWith(
      syncDetails: usesJapaneseSources && options.syncDetails,
      replaceActressImage: replaceJapanesePortrait,
    );
    final fetchActressDetails = _shouldFetchActressDetails(
      detailsOptions,
      existingActress,
    );
    final fallbackId = settings.fallbackActressDetailsSource;
    final aliasSourceId = options.scrapeAliases ? settings.aliasSource : null;
    _detailsSource = settings.actressDetailsSource;
    _worksSources = List.unmodifiable(requestedWorkIds);
    final sourceResults = <ScrapeSourceId, ScrapeSourceRunResult>{};
    final collectedById = <ScrapeSourceId, _CollectedSource>{};
    final collectionFutures =
        <ScrapeSourceId, Future<_SourceCollectionOutcome>>{};
    final auxiliaryCollectionFutures =
        <ScrapeSourceId, Future<_SourceCollectionOutcome>>{};

    void recordCollectionOutcome(
      ScrapeSourceId sourceId,
      _SourceCollectionOutcome outcome,
    ) {
      final collected = outcome.collected;
      if (collected != null) {
        collectedById[sourceId] = collected;
      }
      if (requestedWorkIds.contains(sourceId) ||
          sourceId == settings.actressDetailsSource ||
          sourceId == fallbackId ||
          sourceId == aliasSourceId) {
        sourceResults[sourceId] = outcome.result;
        _observer?.onSourceResult(outcome.result);
      }
    }

    Future<_SourceCollectionOutcome> startCollection(
      ScrapeSourceId sourceId, {
      required bool includeWorks,
    }) {
      _notify(
        onProgress,
        0,
        0,
        0,
        0,
        0,
        phase: WorksScrapePhase.collectingSources,
        source: sourceId,
      );
      final source = sources[sourceId];
      return source == null
          ? Future.value(
              _SourceCollectionOutcome(
                result: ScrapeSourceRunResult(
                  source: sourceId,
                  state: ScrapeSourceRunState.unavailable,
                  error: 'Source is not configured.',
                ),
              ),
            )
          : _collectSourceSafely(
              source: source,
              queries: queries,
              cancellationToken: cancellationToken,
              includeWorks: includeWorks,
              onCollectionProgress: (progress) {
                _notify(
                  onProgress,
                  progress.currentPage,
                  progress.totalPages,
                  0,
                  0,
                  0,
                  phase: WorksScrapePhase.collectingSources,
                  source: sourceId,
                  totalKnown: true,
                  sourceCurrent: progress.currentPage,
                  sourceTotal: progress.totalPages,
                  sourceTotalKnown: true,
                  sourceDiscovered: progress.discovered,
                );
              },
            );
    }

    Future<_SourceCollectionOutcome> ensureCollection(
      ScrapeSourceId sourceId,
    ) async {
      final future = collectionFutures[sourceId] ??= startCollection(
        sourceId,
        includeWorks: true,
      );
      final outcome = await future;
      recordCollectionOutcome(sourceId, outcome);
      return outcome;
    }

    // Start every enabled works catalog before identity resolution. This
    // makes coverage the union of all configured catalogs; source priority is
    // used later for canonical/primary selection and evidence order only.
    for (final sourceId in requestedWorkIds) {
      collectionFutures[sourceId] = startCollection(
        sourceId,
        includeWorks: true,
      );
    }
    final auxiliarySourceIds = <ScrapeSourceId>{
      if (fetchActressDetails) settings.actressDetailsSource,
      ?aliasSourceId,
    };
    for (final sourceId in auxiliarySourceIds) {
      if (collectionFutures.containsKey(sourceId)) continue;
      auxiliaryCollectionFutures[sourceId] = startCollection(
        sourceId,
        includeWorks: false,
      );
    }

    final sourcePipelines = _runConditionalWorkPipelines(
      requestedWorkIds: requestedWorkIds,
      collectedById: collectedById,
      retryWorkCodes: options.retryWorkCodes,
      selectedCategories: options.selectedCategories,
      classificationContext: classificationContext,
      existingWorkStates: existingWorkStates,
      ensureCollection: ensureCollection,
      cancellationToken: cancellationToken,
      onProgress: onProgress,
    );

    final detailsSourceId = settings.actressDetailsSource;
    final detailsSource = sources[detailsSourceId];
    final detailsCollectionFuture =
        collectionFutures[detailsSourceId] ??
        auxiliaryCollectionFutures[detailsSourceId];
    final detailsOutcome = detailsCollectionFuture == null
        ? null
        : await detailsCollectionFuture;
    if (detailsOutcome != null) {
      recordCollectionOutcome(detailsSourceId, detailsOutcome);
    }
    Future<ScrapedActressDetails> loadFallbackDetails() async {
      if (fallbackId == null || _isCancelled(cancellationToken)) {
        return const ScrapedActressDetails();
      }
      final source = sources[fallbackId];
      if (source == null) return const ScrapedActressDetails();
      final fallbackFuture =
          collectionFutures[fallbackId] ??
          auxiliaryCollectionFutures.putIfAbsent(
            fallbackId,
            () => startCollection(fallbackId, includeWorks: false),
          );
      final fallback = await fallbackFuture;
      recordCollectionOutcome(fallbackId, fallback);
      return _mergeActressPages(
        fallback.collected?.pages.values ?? const [],
        source: source,
      );
    }

    ActressImageSyncStatus actressImageStatus =
        replaceJapanesePortrait ||
            useCatalogPortraits ||
            (!groupedPortraits && options.replaceActressImage)
        ? ActressImageSyncStatus.unavailable
        : ActressImageSyncStatus.notRequested;
    ImageDimensions? actressImageDimensions;
    if (fetchActressDetails && !_isCancelled(cancellationToken)) {
      _notify(
        onProgress,
        0,
        0,
        0,
        0,
        0,
        phase: WorksScrapePhase.syncingActress,
        source: detailsSourceId,
      );
      final details = detailsSource == null
          ? const ScrapedActressDetails()
          : _mergeActressPages(
              detailsOutcome?.collected?.pages.values ?? const [],
              source: detailsSource,
            );
      actressImageStatus = await _syncActress(
        actressId: actressId,
        details: details,
        loadFallback: loadFallbackDetails,
        options: detailsOptions,
        cancellationToken: cancellationToken,
      );
      if (_isCancelled(cancellationToken)) {
        return WorksScrapeResult(
          saved: 0,
          excluded: 0,
          failed: 0,
          cancelled: true,
          actressImageStatus: actressImageStatus,
          sourceResults: Map.unmodifiable(sourceResults),
          detailsSource: _detailsSource,
          worksSources: _worksSources,
        );
      }
    }
    if (useCatalogPortraits &&
        actressImageStatus != ActressImageSyncStatus.replaced &&
        actressImageStatus != ActressImageSyncStatus.databaseFailed &&
        !_isCancelled(cancellationToken)) {
      final allowedSources = groupedPortraits && hasActressImage
          ? catalogReplacementSources
          : null;
      // A verified FC2CMADB catalog page can also supply the profile photo.
      if (allowedSources == null ||
          allowedSources.contains(ScrapeSourceId.fc2cmadb)) {
        await collectionFutures[ScrapeSourceId.fc2cmadb];
      }
      (actressImageStatus, actressImageDimensions) = await _syncCatalogPortrait(
        actressId,
        allowedSources == null || replaceWesternPortrait
            ? settings.confirmedPerformers[adultEmbedSource]
            : null,
        cancellationToken,
        replaceExisting:
            replaceCatalogPortrait && (!groupedPortraits || hasActressImage),
        allowedSources: allowedSources,
      );
    }

    ScrapeSourceRunResult? aliasSyncResult;
    final aliasOutcome = aliasSourceId == null
        ? null
        : aliasSourceId == detailsSourceId
        ? detailsOutcome
        : await (collectionFutures[aliasSourceId] ??
              auxiliaryCollectionFutures[aliasSourceId]);
    final aliasId = aliasSourceId;
    if (aliasOutcome != null && aliasId != null && aliasId != detailsSourceId) {
      recordCollectionOutcome(aliasId, aliasOutcome);
    }
    final aliasPages = aliasOutcome?.collected?.pages.values.toList(
      growable: false,
    );
    if (aliasPages != null &&
        aliasPages.isNotEmpty &&
        !_isCancelled(cancellationToken)) {
      try {
        await _syncActressAliases(actressId: actressId, pages: aliasPages);
      } on Object catch (error) {
        if (aliasId != null) {
          final failedAliasResult = ScrapeSourceRunResult(
            source: aliasId,
            state: ScrapeSourceRunState.failed,
            error: error,
          );
          aliasSyncResult = failedAliasResult;
          sourceResults[aliasId] = failedAliasResult;
          _observer?.onSourceResult(failedAliasResult);
        }
      }
    }

    final pipelineResults = await sourcePipelines;
    for (final pipeline in pipelineResults) {
      if (pipeline.optionalCategoryEvidence) continue;
      recordCollectionOutcome(
        pipeline.sourceId,
        _SourceCollectionOutcome(
          collected: pipeline.collected,
          result: pipeline.result,
        ),
      );
    }
    if (aliasSyncResult != null) {
      sourceResults[aliasSyncResult.source] = aliasSyncResult;
    }

    if (_isCancelled(cancellationToken)) {
      return WorksScrapeResult(
        saved: 0,
        excluded: 0,
        failed: 0,
        cancelled: true,
        actressImageStatus: actressImageStatus,
        sourceResults: Map.unmodifiable(sourceResults),
        detailsSource: _detailsSource,
        worksSources: _worksSources,
      );
    }

    final successfulWorkSources = pipelineResults
        .where(
          (pipeline) =>
              requestedWorkIds.contains(pipeline.sourceId) &&
              pipeline.collected?.result.succeeded == true,
        )
        .toList(growable: false);
    if (successfulWorkSources.isEmpty) {
      final lastError = sourceResults.values
          .map((result) => result.error)
          .whereType<Object>()
          .lastOrNull;
      throw WorksScrapeException(
        _hasExactMatch(sourceResults.values)
            ? 'Actress works could not be fetched: $name'
                  '${lastError == null ? '' : ' ($lastError)'}'
            : 'Exact actress was not found: $name',
      );
    }

    final fetched = pipelineResults
        .expand((pipeline) => pipeline.fetched)
        .toList(growable: false);
    final failedCandidates = pipelineResults
        .expand((pipeline) => pipeline.failedCandidates)
        .toList(growable: false);
    final unavailableCategoryEvidence = {
      for (final pipeline in pipelineResults)
        ...pipeline.unavailableCategoryEvidence,
    };
    final categoryAttempts = <String, Set<ScrapeSourceId>>{};
    for (final pipeline in pipelineResults) {
      for (final identity in pipeline.categoryAttempts) {
        (categoryAttempts[identity] ??= {}).add(pipeline.sourceId);
      }
    }
    final resolvedGroups = _resolveAcrossSources(fetched, failedCandidates);
    if (_isCancelled(cancellationToken)) {
      return WorksScrapeResult(
        saved: 0,
        excluded: 0,
        failed: 0,
        cancelled: true,
        actressImageStatus: actressImageStatus,
        partialSuccess: true,
        sourceResults: Map.unmodifiable(sourceResults),
        detailsSource: _detailsSource,
        worksSources: _worksSources,
      );
    }

    _notify(
      onProgress,
      0,
      resolvedGroups.length,
      0,
      0,
      0,
      phase: WorksScrapePhase.resolvingWorks,
      totalKnown: true,
    );
    for (final group in resolvedGroups) {
      if (_isCancelled(cancellationToken)) {
        break;
      }
      _notify(
        onProgress,
        0,
        resolvedGroups.length,
        0,
        0,
        0,
        phase: WorksScrapePhase.resolvingWorks,
        source: group.sourceId,
        totalKnown: true,
        updateSourceProgress: false,
      );
    }
    final outcomes = <String, _CanonicalWorkOutcome>{};
    final durationSchedulers = {
      for (final source in requestedWorkIds)
        if (ScrapeWorksGroup.japanese.sources.contains(source) &&
            sources[source] is ScrapeSourceWorkCodeLookup)
          source: _SourceDetailScheduler(
            delay: source == ScrapeSourceId.avwiki
                ? Duration.zero
                : javBusDetailDelay,
          ),
    };

    void recordOutcome({
      required String identityKey,
      required String code,
      required _CanonicalWorkStatus status,
      WorksScrapeFailure? failure,
      Set<WorkImageVariant> imageFailures = const <WorkImageVariant>{},
      bool imageMissingFromSource = false,
      String? reason,
      bool review = false,
      Map<String, Object?> metadata = const <String, Object?>{},
    }) {
      final existing = outcomes[identityKey];
      if (existing == null) {
        outcomes[identityKey] = _CanonicalWorkOutcome(
          code: code,
          status: status,
          failure: failure,
          imageFailures: imageFailures,
          imageMissingFromSource: imageMissingFromSource,
          reason: reason,
          review: review,
          metadata: metadata,
        );
        return;
      }
      existing.imageFailures.addAll(imageFailures);
      existing.imageMissingFromSource |= imageMissingFromSource;
      if (status == _CanonicalWorkStatus.saved ||
          existing.status == _CanonicalWorkStatus.excluded) {
        existing.status = status;
        existing.failure = failure;
        existing.reason = reason;
        existing.review = review;
        existing.metadata = metadata;
      }
    }

    int savedCount() =>
        _skippedExistingCount +
        outcomes.values
            .where((outcome) => outcome.status == _CanonicalWorkStatus.saved)
            .length;

    int reviewCount() => outcomes.values
        .where(
          (outcome) =>
              outcome.status == _CanonicalWorkStatus.saved && outcome.review,
        )
        .length;

    int excludedCount() => outcomes.values
        .where((outcome) => outcome.status == _CanonicalWorkStatus.excluded)
        .length;

    int failedCount() => outcomes.values
        .where((outcome) => outcome.status == _CanonicalWorkStatus.failed)
        .length;

    _notify(
      onProgress,
      0,
      resolvedGroups.length,
      savedCount(),
      excludedCount(),
      failedCount(),
      review: reviewCount(),
      phase: WorksScrapePhase.savingWorks,
      totalKnown: true,
    );
    final sourceTotals = <ScrapeSourceId, int>{};
    for (final resolved in resolvedGroups) {
      sourceTotals.update(
        resolved.sourceId,
        (total) => total + 1,
        ifAbsent: () => 1,
      );
    }
    int sourceTotalFor(ScrapeSourceId sourceId) {
      final existing = _sourceProgress[sourceId];
      if (existing != null && existing.hasKnownTotal) {
        return existing.total;
      }
      return sourceTotals[sourceId] ?? 0;
    }

    final sourceCurrents = <ScrapeSourceId, int>{};
    var savingCurrent = 0;
    for (final resolved in resolvedGroups) {
      if (_isCancelled(cancellationToken)) {
        break;
      }
      final currentForSource = sourceCurrents[resolved.sourceId] ?? 0;
      final totalForSource = sourceTotalFor(resolved.sourceId);
      _notify(
        onProgress,
        savingCurrent,
        resolvedGroups.length,
        savedCount(),
        excludedCount(),
        failedCount(),
        review: reviewCount(),
        phase: WorksScrapePhase.savingWorks,
        source: resolved.sourceId,
        totalKnown: true,
        sourceCurrent: currentForSource,
        sourceTotal: totalForSource,
        sourceTotalKnown: true,
      );
      final code = scrapeWorkCanonicalStorageCode(resolved.code);
      if (code == null) {
        final failureCode = resolved.code.isEmpty ? '未知番號：來源候選' : resolved.code;
        recordOutcome(
          identityKey: resolved.identityKey,
          code: failureCode,
          status: _CanonicalWorkStatus.failed,
          failure: WorksScrapeFailure(
            code: failureCode,
            stage: WorksScrapeFailureStage.resolvingWorks,
            reason: WorksScrapeFailureReason.invalidCode,
            source: resolved.sourceId,
          ),
        );
      } else if (resolved.details.isEmpty) {
        recordOutcome(
          identityKey: resolved.identityKey,
          code: code,
          status: _CanonicalWorkStatus.failed,
          failure: WorksScrapeFailure(
            code: code,
            stage: WorksScrapeFailureStage.fetchingDetails,
            reason:
                resolved.failureReason ??
                WorksScrapeFailureReason.detailsUnavailable,
            source: resolved.sourceId,
            error: resolved.failureError,
          ),
        );
      } else {
        final fc2Details = resolved.details.where(
          (detail) => detail.source.isFc2,
        );
        final selectedDetails = fc2Details.isEmpty
            ? resolved.details.first
            : fc2Details.reduce(
                (preferred, alternate) => mergeFc2WorkMetadata(
                  alternate,
                  preferred,
                ).copyWith(sourceUri: preferred.sourceUri),
              );
        final decision = _categoryDecision(
          selectedCategories: selectedDetails.source.usesConfirmedPerformer
              ? const []
              : options.selectedCategories,
          details: resolved.details,
          context: classificationContext,
          evidenceUnavailable: unavailableCategoryEvidence.contains(
            resolved.identityKey,
          ),
        );
        final decisionMetadata = <String, Object?>{
          'canonicalCode': code,
          'finalAction': decision.finalAction.name,
          'reviewRequired': decision.reviewRequired,
          'reasonCodes': decision.reasonCodes,
          ...decision.toMetadata(),
          'evidenceSources': {
            ...resolved.details.map((item) => item.source.storageValue),
            ...resolved.details
                .expand((item) => item.catalogEvidence)
                .map((item) => item.source.storageValue),
            ...?categoryAttempts[resolved.identityKey]?.map(
              (source) => source.storageValue,
            ),
          }.toList(),
          'primarySource': selectedDetails.source.storageValue,
          'secondaryEscalated': resolved.details.length > 1,
          if (resolved.details.length > 1)
            'escalationReason': selectedDetails.source.isFc2
                ? 'cross_source_metadata'
                : 'primary_uncertain',
        };
        if (decision.finalAction == ScrapeFinalAction.exclude) {
          recordOutcome(
            identityKey: resolved.identityKey,
            code: code,
            status: _CanonicalWorkStatus.excluded,
            reason: decision.reason,
            metadata: decisionMetadata,
          );
        } else {
          try {
            final detailsToSave =
                ScrapeWorksGroup.japanese.sources.contains(
                  selectedDetails.source,
                )
                ? await _enrichJapaneseMetadata(
                    resolved,
                    selectedDetails,
                    durationSchedulers,
                    cancellationToken,
                    lookupDuration:
                        existingWorkStates[_workCodeKey(code)]?.hasDuration !=
                        true,
                  )
                : selectedDetails;
            final savedWork = await _saveWork(
              actressId: actressId,
              details: detailsToSave,
              missingOnly: options.fillMissingOnly,
              cancellationToken: cancellationToken,
              onImageDownload: (imageCode, _) {
                _notify(
                  onProgress,
                  savingCurrent,
                  resolvedGroups.length,
                  savedCount(),
                  excludedCount(),
                  failedCount(),
                  review: reviewCount(),
                  phase: WorksScrapePhase.downloadingImages,
                  source: resolved.sourceId,
                  workCode: imageCode,
                  totalKnown: true,
                  updateSourceProgress: false,
                );
              },
            );
            recordOutcome(
              identityKey: resolved.identityKey,
              code: code,
              status: _CanonicalWorkStatus.saved,
              imageFailures: savedWork.failedVariants,
              imageMissingFromSource: savedWork.missingFromSource,
              reason: decision.reason,
              review: decision.reviewRequired,
              metadata: decisionMetadata,
            );
          } on _ScrapeCancelled {
            break;
          } catch (_) {
            recordOutcome(
              identityKey: resolved.identityKey,
              code: code,
              status: _CanonicalWorkStatus.failed,
              failure: WorksScrapeFailure(
                code: code,
                stage: WorksScrapeFailureStage.savingWorks,
                reason: WorksScrapeFailureReason.databaseSaveFailed,
                source: resolved.sourceId,
              ),
            );
          }
        }
      }
      final nextSourceCurrent = currentForSource + 1;
      sourceCurrents[resolved.sourceId] = nextSourceCurrent;
      savingCurrent++;
      final recordedOutcome = outcomes[resolved.identityKey];
      if (recordedOutcome != null) {
        _notifyWorkOutcome(
          code: recordedOutcome.code,
          source: resolved.sourceId,
          status: recordedOutcome.status,
          failure: recordedOutcome.failure,
          reason: recordedOutcome.reason,
          imageFailures: recordedOutcome.imageFailures,
          review: recordedOutcome.review,
          metadata: recordedOutcome.metadata,
        );
      }
      _notify(
        onProgress,
        savingCurrent,
        resolvedGroups.length,
        savedCount(),
        excludedCount(),
        failedCount(),
        review: reviewCount(),
        phase: WorksScrapePhase.savingWorks,
        source: resolved.sourceId,
        totalKnown: true,
        sourceCurrent: nextSourceCurrent,
        sourceTotal: totalForSource,
        sourceTotalKnown: true,
      );
    }

    final saved = savedCount();
    final review = reviewCount();
    final excluded = excludedCount();
    final failed = failedCount();
    final failedWorks = outcomes.values
        .where((outcome) => outcome.status == _CanonicalWorkStatus.failed)
        .map((outcome) => outcome.failure)
        .whereType<WorksScrapeFailure>()
        .toList(growable: false);
    final imageFailures = outcomes.values
        .where((outcome) => outcome.imageFailures.isNotEmpty)
        .map(
          (outcome) => WorksScrapeImageFailure(
            code: outcome.code,
            variants: List.unmodifiable(outcome.imageFailures),
            missingFromSource: outcome.imageMissingFromSource,
          ),
        )
        .toList(growable: false);
    final cancelled = _isCancelled(cancellationToken);
    final partial =
        sourceResults.values.any(
          (result) =>
              !result.succeeded ||
              (result.source.usesConfirmedPerformer &&
                  result.state == ScrapeSourceRunState.partial),
        ) ||
        failed > 0 ||
        imageFailures.isNotEmpty ||
        (useCatalogPortraits &&
            (replaceCatalogPortrait || sources.containsKey(perverzijaSource)) &&
            (actressImageStatus == ActressImageSyncStatus.unavailable ||
                actressImageStatus == ActressImageSyncStatus.downloadFailed ||
                actressImageStatus == ActressImageSyncStatus.databaseFailed)) ||
        resolvedGroups.any((group) => group.hadSourceFailure);
    if (!cancelled) {
      _notify(
        onProgress,
        savingCurrent,
        resolvedGroups.length,
        saved,
        excluded,
        failed,
        review: review,
        phase: WorksScrapePhase.completed,
        totalKnown: true,
      );
    }
    return WorksScrapeResult(
      saved: saved,
      excluded: excluded,
      failed: failed,
      cancelled: cancelled,
      review: review,
      actressImageStatus: actressImageStatus,
      actressImageDimensions: actressImageDimensions,
      partialSuccess: partial,
      sourceResults: Map.unmodifiable(sourceResults),
      failedWorks: List.unmodifiable(failedWorks),
      imageFailures: List.unmodifiable(imageFailures),
      detailsSource: _detailsSource,
      worksSources: _worksSources,
    );
  }

  List<String> _queries(String name, List<String> aliases) {
    final queries = <String>[name];
    final seen = <String>{name.toLowerCase()};
    for (final alias in aliases) {
      final normalized = alias.trim();
      if (normalized.isNotEmpty && seen.add(normalized.toLowerCase())) {
        queries.add(normalized);
      }
    }
    return queries;
  }

  /// Rechecks collection eligibility without fetching a catalog or saving works.
  Future<Map<String, ScrapeCategoryDecision>> recheckCategories({
    required Iterable<String> codes,
    required List<ScrapeWorkCategory> selectedCategories,
    required ScrapeClassificationContext context,
  }) async {
    final sourceIds = categoryEvidenceSources
        .where((id) => sources[id] is ScrapeSourceWorkCodeLookup)
        .toList();
    final firstSource = sourceIds.isEmpty ? null : sources[sourceIds.first];
    final groups = <_GlobalWorkGroup>[];
    final seenIdentities = <String>{};
    final identityByCode = <String, String>{};
    for (final code in codes.toSet()) {
      final identity = parseScrapeWorkCodeIdentity(code);
      if (identity == null || firstSource == null) continue;
      final key = 'code:${identity.key}';
      identityByCode[code] = key;
      if (!seenIdentities.add(key)) continue;
      groups.add(
        _GlobalWorkGroup(
          identityKey: key,
          identityCodeKey: identity.key,
          storageCode: code,
          catalogEvidence: const [],
          candidates: [
            _WorkCandidate(
              source: firstSource,
              summary: ScrapeWorkSummary(
                source: firstSource.id,
                code: code,
                title: '',
                detailUri: Uri(path: '/works/$code'),
              ),
            ),
          ],
          ordinal: groups.length,
        ),
      );
    }

    final details = <String, List<ScrapeWorkDetails>>{};
    final unavailable = <String>{};
    ScrapeCategoryDecision decide(String? identity) => _categoryDecision(
      selectedCategories: selectedCategories,
      details: details[identity] ?? const [],
      context: context,
      evidenceUnavailable:
          firstSource == null || unavailable.contains(identity),
    );
    await _runCategoryEvidence(
      sourceIds: sourceIds,
      unresolved: groups,
      record: (result) {
        for (final work in result.fetched) {
          (details[work.identityKey] ??= []).add(work.details);
        }
        unavailable.addAll(result.unavailableCategoryEvidence);
      },
      remainingGroups: (groups) => groups
          .where((group) => decide(group.identityKey).reviewRequired)
          .toList(),
    );
    return {for (final code in codes) code: decide(identityByCode[code])};
  }

  Future<_CollectedSource> _collectSource({
    required ScrapeSource source,
    required List<String> queries,
    required WorksScrapeCancellationToken? cancellationToken,
    required bool includeWorks,
    void Function(ScrapeCollectionProgress progress)? onCollectionProgress,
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
  }) async {
    try {
      final collected = await _collectSource(
        source: source,
        queries: queries,
        cancellationToken: cancellationToken,
        includeWorks: includeWorks,
        onCollectionProgress: onCollectionProgress,
      );
      return _SourceCollectionOutcome(
        collected: collected,
        result: collected.result,
      );
    } on JavBusVerificationRequiredException {
      rethrow;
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

  _GlobalCandidateSelection _selectGlobalWorkCandidates({
    required List<ScrapeSourceId> requestedWorkIds,
    required Map<ScrapeSourceId, _CollectedSource> collectedById,
    required List<String> retryWorkCodes,
  }) {
    final grouped = <String, List<_WorkCandidate>>{};
    var rawDiscovered = 0;
    for (final sourceId in requestedWorkIds) {
      final collected = collectedById[sourceId];
      if (collected == null || !collected.result.succeeded) continue;
      for (final summary in collected.summaries) {
        rawDiscovered++;
        final rawCode = summary.rawCode ?? summary.code;
        final identity = parseScrapeWorkCodeIdentity(
          rawCode,
          evidence: scrapeWorkIdentityEvidenceForSummary(summary),
        );
        final key =
            scrapeWorkIdentityKeyForSummary(summary) ??
            (identity == null
                ? 'uri:${sourceId.storageValue}:${summary.detailUri}'
                : 'code:${identity.key}');
        final candidates = grouped.putIfAbsent(key, () => <_WorkCandidate>[]);
        if (candidates.every(
          (candidate) =>
              candidate.source.id != sourceId ||
              candidate.summary.detailUri != summary.detailUri,
        )) {
          candidates.add(
            _WorkCandidate(source: collected.source, summary: summary),
          );
        }
      }
    }

    final retryKeys = retryWorkCodes
        .map(
          (code) => scrapeWorkCodeIdentityKey(
            code,
            evidence: const ScrapeWorkIdentityEvidence(manufacturer: 'SOD'),
          ),
        )
        .whereType<String>()
        .map((key) => 'code:$key')
        .toSet();
    final groups = <_GlobalWorkGroup>[];
    var ordinal = 0;
    for (final entry in grouped.entries) {
      final allCandidates = entry.value;
      final ordinary = allCandidates
          .where(
            (candidate) => !scrapeWorkCodeIsSpecialEdition(
              candidate.summary.rawCode ?? candidate.summary.code,
              evidence: scrapeWorkIdentityEvidenceForSummary(candidate.summary),
            ),
          )
          .toList(growable: false);
      final retained = ordinary.isEmpty ? allCandidates : ordinary;
      retained.sort((left, right) {
        final sourceComparison = requestedWorkIds
            .indexOf(left.source.id)
            .compareTo(requestedWorkIds.indexOf(right.source.id));
        if (sourceComparison != 0) return sourceComparison;
        return left.summary.detailUri.toString().compareTo(
          right.summary.detailUri.toString(),
        );
      });
      final first = retained.first;
      final rawCode = first.summary.rawCode ?? first.summary.code;
      final identity = parseScrapeWorkCodeIdentity(
        rawCode,
        evidence: scrapeWorkIdentityEvidenceForSummary(first.summary),
      );
      final declaredCanonical = retained
          .map((candidate) => candidate.summary.externalIdentity?.canonicalCode)
          .whereType<String>()
          .map((value) => value.trim())
          .firstWhere((value) => value.isNotEmpty, orElse: () => '');
      final declaredIdentity = retained
          .map((candidate) => candidate.summary.externalIdentity)
          .whereType<ScrapeExternalWorkIdentity>()
          .firstOrNull;
      final storageCode =
          scrapeWorkCanonicalStorageCode(
            declaredCanonical.isEmpty ? rawCode : declaredCanonical,
            externalIdentity:
                declaredIdentity ?? first.summary.externalIdentity,
            identityEvidence: scrapeWorkIdentityEvidenceForSummary(
              first.summary,
            ),
          ) ??
          '';
      final identityCodeKey = entry.key.startsWith('code:')
          ? entry.key.substring('code:'.length)
          : identity?.key;
      if (retryKeys.isNotEmpty && !retryKeys.contains(entry.key)) {
        continue;
      }
      if (storageCode.isNotEmpty) {
        _observer?.onWorkDiscovered(
          canonicalCode: storageCode,
          rawCode: rawCode,
          source: first.source.id,
        );
      }
      groups.add(
        _GlobalWorkGroup(
          identityKey: entry.key,
          identityCodeKey: identityCodeKey,
          storageCode: storageCode,
          candidates: List.unmodifiable(retained),
          catalogEvidence: _catalogEvidenceForCandidates(retained),
          ordinal: ordinal++,
        ),
      );
    }
    groups.sort((left, right) {
      final sourceComparison = requestedWorkIds
          .indexOf(left.candidates.first.source.id)
          .compareTo(
            requestedWorkIds.indexOf(right.candidates.first.source.id),
          );
      if (sourceComparison != 0) return sourceComparison;
      return left.ordinal.compareTo(right.ordinal);
    });
    final uniqueCount = groups.length;
    return _GlobalCandidateSelection(
      groups: List.unmodifiable(groups),
      rawDiscovered: rawDiscovered,
      uniqueCount: uniqueCount,
      duplicateCount: rawDiscovered > uniqueCount
          ? rawDiscovered - uniqueCount
          : 0,
    );
  }

  Future<List<_SourcePipelineOutcome>> _runConditionalWorkPipelines({
    required List<ScrapeSourceId> requestedWorkIds,
    required Map<ScrapeSourceId, _CollectedSource> collectedById,
    required List<String> retryWorkCodes,
    required List<ScrapeWorkCategory> selectedCategories,
    required ScrapeClassificationContext classificationContext,
    required Map<String, _ExistingWorkState> existingWorkStates,
    required Future<_SourceCollectionOutcome> Function(ScrapeSourceId)
    ensureCollection,
    required WorksScrapeCancellationToken? cancellationToken,
    void Function(WorksScrapeProgress progress)? onProgress,
  }) async {
    if (requestedWorkIds.isEmpty) return const [];

    final attemptedSourceIds = <ScrapeSourceId>[];
    final resultsBySource = <ScrapeSourceId, ScrapeSourceRunResult>{};
    // All catalog futures have already been started by the caller. Await the
    // complete enabled union before selecting identities, so a later source
    // can add missing works even when the first source is healthy.
    for (final sourceId in requestedWorkIds) {
      if (_isCancelled(cancellationToken)) break;
      final outcome = await ensureCollection(sourceId);
      attemptedSourceIds.add(sourceId);
      resultsBySource[sourceId] = outcome.result;
      final collected = outcome.collected;
      if (collected != null) collectedById[sourceId] = collected;
    }

    final selection = _selectGlobalWorkCandidates(
      requestedWorkIds: requestedWorkIds,
      collectedById: collectedById,
      retryWorkCodes: retryWorkCodes,
    );
    if (selection.groups.isEmpty) {
      return [
        for (final sourceId in attemptedSourceIds)
          _SourcePipelineOutcome(
            sourceId: sourceId,
            collected: collectedById[sourceId],
            result:
                resultsBySource[sourceId] ??
                ScrapeSourceRunResult(
                  source: sourceId,
                  state: ScrapeSourceRunState.unavailable,
                ),
          ),
      ];
    }

    final selected = selection;
    _rawDiscovered = selected.rawDiscovered;
    _duplicateCount = selected.duplicateCount;
    final retryCodeKeys = retryWorkCodes.map(_workCodeKey).toSet();
    final activeGroups = <_GlobalWorkGroup>[];
    for (final group in selected.groups) {
      final codeKey = _workGroupCodeKey(group);
      final existing = codeKey == null ? null : existingWorkStates[codeKey];
      if (existing != null &&
          !existing.needsScrape &&
          !retryCodeKeys.contains(codeKey)) {
        _skippedExistingCount++;
        continue;
      }
      activeGroups.add(group);
    }
    _detailTotal = activeGroups.length;
    _uniqueTotal = selected.uniqueCount;

    final detailsByIdentity = <String, List<ScrapeWorkDetails>>{};
    final pipelineResults = <_SourcePipelineOutcome>[];
    final optionalSources = categoryEvidenceSources
        .where((id) => !requestedWorkIds.contains(id))
        .toList();
    var unresolved = activeGroups;

    bool hasFc2Candidate(_GlobalWorkGroup group) =>
        group.candidates.any((candidate) => candidate.source.id.isFc2);

    bool needsSecondaryEvidence(
      _GlobalWorkGroup group,
      List<ScrapeWorkDetails> groupDetails,
    ) {
      if (groupDetails.isEmpty) return true;
      if (hasFc2Candidate(group)) {
        final collectedSources = groupDetails
            .map((detail) => detail.source)
            .toSet();
        return group.candidates.any(
          (candidate) =>
              candidate.source.id.isFc2 &&
              !collectedSources.contains(candidate.source.id),
        );
      }
      if (selectedCategories.isEmpty ||
          groupDetails.first.source.usesConfirmedPerformer) {
        return false;
      }
      final decision = _categoryDecision(
        selectedCategories: selectedCategories,
        catalogEvidence: group.catalogEvidence,
        details: groupDetails,
        context: classificationContext,
      );
      return decision.reviewRequired;
    }

    void addPipelineResult(_SourcePipelineOutcome result) {
      pipelineResults.add(result);
      for (final item in result.fetched) {
        (detailsByIdentity[item.identityKey] ??= []).add(item.details);
      }
    }

    List<_GlobalWorkGroup> remainingGroups(Iterable<_GlobalWorkGroup> groups) =>
        [
          for (final group in groups)
            if (needsSecondaryEvidence(
              group,
              detailsByIdentity[group.identityKey] ?? const [],
            ))
              group,
        ];

    final selectedSourceIndex = unresolved.isEmpty
        ? 0
        : requestedWorkIds.indexOf(unresolved.first.candidates.first.source.id);
    final firstStageIndex = selectedSourceIndex < 0 ? 0 : selectedSourceIndex;
    for (
      var sourceIndex = firstStageIndex;
      sourceIndex < requestedWorkIds.length && unresolved.isNotEmpty;
      sourceIndex++
    ) {
      if (_isCancelled(cancellationToken)) break;
      final sourceId = requestedWorkIds[sourceIndex];
      var stageGroups = unresolved;

      // At the first detail stage only ask the highest-priority source that
      // actually owns each group. Groups discovered solely by a lower
      // priority catalog are carried forward to that source's stage.
      if (sourceIndex == firstStageIndex) {
        stageGroups = unresolved
            .where((group) => group.candidates.first.source.id == sourceId)
            .map(
              (group) => _GlobalWorkGroup(
                identityKey: group.identityKey,
                identityCodeKey: group.identityCodeKey,
                storageCode: group.storageCode,
                candidates: List.unmodifiable(
                  group.candidates.where(
                    (candidate) => candidate.source.id == sourceId,
                  ),
                ),
                catalogEvidence: group.catalogEvidence,
                ordinal: group.ordinal,
              ),
            )
            .toList(growable: false);
        if (stageGroups.isEmpty) continue;
      }

      if (sourceIndex > firstStageIndex) {
        final remainingSources = requestedWorkIds.skip(sourceIndex);
        final evidenceSources = {...remainingSources, ...optionalSources};
        final canOverlapCatalogs =
            evidenceSources.containsAll(
              ScrapeCategoryClassifier.catalogSources,
            ) &&
            ScrapeCategoryClassifier.catalogSources.every(
              (id) => sources[id] is ScrapeSourceWorkCodeLookup,
            );
        if (selectedCategories.isNotEmpty &&
            canOverlapCatalogs &&
            unresolved.every(
              (group) =>
                  !hasFc2Candidate(group) &&
                  detailsByIdentity.containsKey(group.identityKey),
            ) &&
            remainingSources.every(
              (id) =>
                  ScrapeWorksGroup.japanese.sources.contains(id) &&
                  sources[id] is ScrapeSourceWorkCodeLookup,
            )) {
          await _runCategoryEvidence(
            sourceIds: evidenceSources,
            unresolved: unresolved,
            record: addPipelineResult,
            remainingGroups: remainingGroups,
            cancellationToken: cancellationToken,
            onProgress: onProgress,
          );
          unresolved = const [];
          break;
        }
        final source = sources[sourceId];
        final directLookup = source is ScrapeSourceWorkCodeLookup
            ? source as ScrapeSourceWorkCodeLookup
            : null;
        if (source != null && directLookup != null) {
          final directGroups = unresolved
              .where((group) => !hasFc2Candidate(group))
              .toList();
          if (directGroups.isEmpty) continue;
          _supplementalEvidenceTotal += directGroups.length;
          final directStage = await _runDirectSecondaryEvidence(
            source: source,
            lookup: directLookup,
            groups: directGroups,
            evidenceOnly: detailsByIdentity.keys.toSet(),
            cancellationToken: cancellationToken,
            onProgress: onProgress,
          );
          addPipelineResult(directStage);
          unresolved = remainingGroups(unresolved);
          continue;
        }
        final outcome = await ensureCollection(sourceId);
        if (!attemptedSourceIds.contains(sourceId)) {
          attemptedSourceIds.add(sourceId);
        }
        resultsBySource[sourceId] = outcome.result;
        final collected = outcome.collected;
        if (collected != null) collectedById[sourceId] = collected;
        if (!outcome.result.succeeded || collected == null) continue;

        final candidatesByIdentity = <String, List<_WorkCandidate>>{};
        for (final summary in collected.summaries) {
          final key = _summaryIdentityKey(sourceId, summary);
          candidatesByIdentity
              .putIfAbsent(key, () => <_WorkCandidate>[])
              .add(_WorkCandidate(source: collected.source, summary: summary));
        }
        final stagedGroups = <_GlobalWorkGroup>[];
        for (final group in unresolved) {
          final candidates = candidatesByIdentity[group.identityKey];
          if (candidates == null || candidates.isEmpty) continue;
          stagedGroups.add(
            _GlobalWorkGroup(
              identityKey: group.identityKey,
              identityCodeKey: group.identityCodeKey,
              storageCode: group.storageCode,
              candidates: List.unmodifiable(candidates),
              catalogEvidence: group.catalogEvidence,
              ordinal: group.ordinal,
            ),
          );
        }
        if (stagedGroups.isEmpty) continue;
        stageGroups = stagedGroups;
      }

      if (sourceIndex > firstStageIndex) {
        _supplementalEvidenceTotal += stageGroups.length;
      }

      final stageResult = await _runGlobalDetailPipelines(
        requestedWorkIds: [sourceId],
        collectedById: {
          if (collectedById[sourceId] != null)
            sourceId: collectedById[sourceId]!,
        },
        groups: stageGroups,
        cancellationToken: cancellationToken,
        supplementalEvidence: sourceIndex > firstStageIndex,
        onProgress: onProgress,
      );
      for (final pipeline in stageResult) {
        addPipelineResult(pipeline);
      }
      unresolved = remainingGroups(unresolved);
    }

    // Category filtering can request evidence sources that are not part of
    // the user's catalog union. Query those sources by exact work code only;
    // never collect another actress catalog just to classify one work.
    if (selectedCategories.isNotEmpty && unresolved.isNotEmpty) {
      await _runCategoryEvidence(
        sourceIds: optionalSources,
        unresolved: unresolved
            .where(
              (group) => group.candidates.every(
                (candidate) => ScrapeWorksGroup.japanese.sources.contains(
                  candidate.source.id,
                ),
              ),
            )
            .toList(),
        record: addPipelineResult,
        remainingGroups: remainingGroups,
        cancellationToken: cancellationToken,
        onProgress: onProgress,
      );
    }

    // A source may have been used for coverage but not for detail fetching
    // (for example when cancellation arrived between stages). Keep its
    // collection result visible without inventing a failure.
    final known = pipelineResults.map((item) => item.sourceId).toSet();
    for (final sourceId in attemptedSourceIds) {
      if (known.contains(sourceId)) continue;
      pipelineResults.add(
        _SourcePipelineOutcome(
          sourceId: sourceId,
          collected: collectedById[sourceId],
          result:
              resultsBySource[sourceId] ??
              ScrapeSourceRunResult(
                source: sourceId,
                state: ScrapeSourceRunState.unavailable,
              ),
        ),
      );
    }
    return List.unmodifiable(pipelineResults);
  }

  ScrapeCategoryDecision _categoryDecision({
    required List<ScrapeWorkCategory> selectedCategories,
    required List<ScrapeWorkDetails> details,
    required ScrapeClassificationContext context,
    Iterable<ScrapeCatalogWorkEvidence> catalogEvidence = const [],
    bool evidenceUnavailable = false,
  }) => ScrapeCategoryClassifier.decide(
    selectedCategories: selectedCategories,
    classification: selectedCategories.isEmpty
        ? ScrapeCategoryClassification(
            categories: {},
            observedTokens: [],
            sources: {},
          )
        : ScrapeCategoryClassifier.classify(
            catalogEvidence: catalogEvidence,
            details: details,
            context: context,
          ),
    evidenceUnavailable: evidenceUnavailable,
  );

  Future<void> _runCategoryEvidence({
    required Iterable<ScrapeSourceId> sourceIds,
    required List<_GlobalWorkGroup> unresolved,
    required void Function(_SourcePipelineOutcome) record,
    required List<_GlobalWorkGroup> Function(List<_GlobalWorkGroup>)
    remainingGroups,
    WorksScrapeCancellationToken? cancellationToken,
    void Function(WorksScrapeProgress progress)? onProgress,
  }) async {
    final lookupSources = sourceIds
        .toSet()
        .where((id) => sources[id] is ScrapeSourceWorkCodeLookup)
        .map((id) => sources[id]!)
        .toList();
    Future<_SourcePipelineOutcome> run(
      ScrapeSource source,
      List<_GlobalWorkGroup> groups,
    ) {
      _supplementalEvidenceTotal += groups.length;
      return _runDirectSecondaryEvidence(
        source: source,
        lookup: source as ScrapeSourceWorkCodeLookup,
        groups: groups,
        cancellationToken: cancellationToken,
        onProgress: onProgress,
        optional: true,
      );
    }

    if (_isCancelled(cancellationToken) || unresolved.isEmpty) return;
    final catalogResults = await Future.wait([
      for (final source in lookupSources)
        if (source.id != ScrapeSourceId.javbus) run(source, unresolved),
    ]);
    for (final result in catalogResults) {
      record(result);
    }
    final remaining = remainingGroups(unresolved);
    if (_isCancelled(cancellationToken) || remaining.isEmpty) return;
    for (final source in lookupSources) {
      if (source.id == ScrapeSourceId.javbus) {
        record(await run(source, remaining));
      }
    }
  }

  Future<_SourcePipelineOutcome> _runDirectSecondaryEvidence({
    required ScrapeSource source,
    required ScrapeSourceWorkCodeLookup lookup,
    required List<_GlobalWorkGroup> groups,
    required WorksScrapeCancellationToken? cancellationToken,
    void Function(WorksScrapeProgress progress)? onProgress,
    bool optional = false,
    Set<String> evidenceOnly = const {},
  }) async {
    final scheduler = _SourceDetailScheduler(
      delay:
          source.id == ScrapeSourceId.javbus ||
              source.id == ScrapeSourceId.avbase
          ? javBusDetailDelay
          : Duration.zero,
    );
    final fetched = <_FetchedWorkDetail>[];
    final unavailable = <String>{};
    final attempted = <String>{};
    final sourceCurrent = <ScrapeSourceId, int>{};
    Object? sourceError;
    Object? sourceStop;
    var verificationUnavailable = false;

    Future<void> lookupGroup(_GlobalWorkGroup group) async {
      if (_isCancelled(cancellationToken)) return;
      final optionalLookup =
          optional || evidenceOnly.contains(group.identityKey);
      final primaryCandidate = group.candidates.first;
      final sourceCandidate = group.candidates.firstWhere(
        (candidate) => candidate.source.id == source.id,
        orElse: () => primaryCandidate,
      );
      final candidateCode =
          sourceCandidate.summary.rawCode ?? sourceCandidate.summary.code;
      final code = candidateCode == null || candidateCode.trim().isEmpty
          ? group.storageCode
          : candidateCode.trim();
      if (code.isEmpty) return;
      try {
        if (sourceStop != null || (optionalLookup && verificationUnavailable)) {
          unavailable.add(group.identityKey);
          return;
        }
        attempted.add(group.identityKey);
        _observer?.onWorkAttemptStarted(code: code, source: source.id);
        final details = await scheduler.add(() {
          if (_isCancelled(cancellationToken)) {
            return Future<ScrapeWorkDetails?>.value();
          }
          if (optionalLookup && source is JavBusScrapeSource) {
            return source.fetchWorkDetailsByCode(
              code,
              allowVerification: false,
            );
          }
          if (sourceCandidate.source.id == source.id &&
              sourceCandidate.summary.detailUri.scheme == 'https') {
            return source.fetchWorkDetails(sourceCandidate.summary);
          }
          return lookup.fetchWorkDetailsByCode(code);
        });
        if (details == null) return;
        if (!_detailsMatchGroup(group, details)) {
          _observer?.onError(
            stage: WorksScrapePhase.fetchingDetails.name,
            code: code,
            error: 'Supplemental detail code does not match the selected work.',
          );
          return;
        }
        final summary = sourceCandidate.source.id == source.id
            ? sourceCandidate.summary
            : ScrapeWorkSummary(
                source: source.id,
                code: code,
                rawCode: code,
                title: primaryCandidate.summary.title,
                detailUri: details.sourceUri ?? Uri(path: '/works/$code'),
                releaseDate: primaryCandidate.summary.releaseDate,
              );
        final evidenced = details.copyWith(
          sourceUri: summary.detailUri,
          catalogEvidence: _mergeCatalogEvidence(details, group),
        );
        fetched.add(
          _FetchedWorkDetail(
            candidate: _WorkCandidate(source: source, summary: summary),
            identityKey: group.identityKey,
            sourceId: source.id,
            details: _withScrapeCode(
              evidenced,
              group.storageCode.isEmpty ? code : group.storageCode,
              fallbackTitle: primaryCandidate.summary.title,
              fallbackReleaseDate: primaryCandidate.summary.releaseDate,
            ),
          ),
        );
        _observer?.onWorkCompleted(
          code: group.storageCode.isEmpty ? code : group.storageCode,
          source: source.id,
          state: 'details_ready',
        );
      } on Object catch (error) {
        if (error is JavBusVerificationRequiredException) {
          if (!optionalLookup) rethrow;
          verificationUnavailable = true;
        }
        unavailable.add(group.identityKey);
        final state = _sourceStateForError(error);
        if (state == ScrapeSourceRunState.blocked ||
            state == ScrapeSourceRunState.rateLimited ||
            error is JavBusVerificationCancelledException) {
          sourceStop = error;
        }
        if (sourceError == null || identical(sourceStop, error)) {
          sourceError = error;
          _observer?.onError(
            stage: WorksScrapePhase.fetchingDetails.name,
            code: code,
            error: error,
          );
        }
      } finally {
        if (!_isCancelled(cancellationToken)) {
          _supplementalEvidenceCompleted++;
          final current = sourceCurrent.update(
            source.id,
            (value) => value + 1,
            ifAbsent: () => 1,
          );
          _notify(
            onProgress,
            _detailCompleted,
            _detailTotal,
            0,
            0,
            0,
            phase: WorksScrapePhase.fetchingDetails,
            source: source.id,
            workCode: code,
            totalKnown: true,
            sourceCurrent: current,
            sourceTotal: groups.length,
            sourceTotalKnown: true,
          );
        }
      }
    }

    for (final group in groups) {
      if (_isCancelled(cancellationToken)) break;
      await lookupGroup(group);
    }
    return _SourcePipelineOutcome(
      sourceId: source.id,
      result: ScrapeSourceRunResult(
        source: source.id,
        state: sourceError == null
            ? ScrapeSourceRunState.success
            : _isCancelled(cancellationToken)
            ? ScrapeSourceRunState.cancelled
            : _sourceStateForError(sourceError),
        discovered: groups.length,
        error: sourceError,
      ),
      fetched: List.unmodifiable(fetched),
      unavailableCategoryEvidence: unavailable,
      categoryAttempts: attempted,
      optionalCategoryEvidence: optional,
    );
  }

  String _summaryIdentityKey(
    ScrapeSourceId sourceId,
    ScrapeWorkSummary summary,
  ) {
    return scrapeWorkIdentityKeyForSummary(summary) ??
        'uri:${sourceId.storageValue}:${summary.detailUri}';
  }

  List<ScrapeCatalogWorkEvidence> _catalogEvidenceForCandidates(
    Iterable<_WorkCandidate> candidates,
  ) {
    final result = <ScrapeCatalogWorkEvidence>[];
    final seen = <String>{};
    void add(ScrapeCatalogWorkEvidence evidence) {
      if (evidence.isEmpty) return;
      final key = [
        evidence.source.storageValue,
        evidence.rawCode ?? evidence.code ?? '',
        evidence.manufacturer ?? '',
        evidence.label ?? '',
        evidence.series ?? '',
        evidence.tags.join('|'),
        evidence.provenanceHints.join('|'),
        evidence.parentCodes.join('|'),
        evidence.includedCodes.join('|'),
        evidence.description ?? '',
      ].join('\u0000');
      if (seen.add(key)) result.add(evidence);
    }

    for (final candidate in candidates) {
      final summary = candidate.summary;
      for (final evidence in summary.catalogEvidence) {
        add(evidence);
      }
      final identity = summary.externalIdentity;
      if (identity != null && !identity.isEmpty) {
        add(
          ScrapeCatalogWorkEvidence.fromIdentity(
            source: summary.source,
            code: summary.rawCode ?? summary.code,
            title: summary.title,
            identity: identity,
          ),
        );
      }
    }
    return List.unmodifiable(result);
  }

  List<ScrapeCatalogWorkEvidence> _mergeCatalogEvidence(
    ScrapeWorkDetails details,
    _GlobalWorkGroup group,
  ) {
    final candidates = <_WorkCandidate>[
      _WorkCandidate(
        source: sources[details.source] ?? group.candidates.first.source,
        summary: ScrapeWorkSummary(
          source: details.source,
          code: details.code,
          rawCode: details.rawCode ?? details.code,
          title: details.title,
          detailUri: details.sourceUri ?? Uri(path: '/works/${details.code}'),
          catalogEvidence: details.catalogEvidence,
          externalIdentity: details.externalIdentity,
        ),
      ),
      // The first detail stage narrows group.candidates to the source being
      // queried. Keep the complete catalog union as a separate synthetic
      // summary so lower-priority source evidence is not lost at that point.
      _WorkCandidate(
        source:
            sources[group.catalogEvidence.firstOrNull?.source ??
                details.source] ??
            group.candidates.first.source,
        summary: ScrapeWorkSummary(
          source: details.source,
          code: details.code,
          rawCode: details.rawCode ?? details.code,
          title: details.title,
          detailUri: details.sourceUri ?? Uri(path: '/works/${details.code}'),
          catalogEvidence: group.catalogEvidence,
        ),
      ),
      ...group.candidates,
    ];
    return _catalogEvidenceForCandidates(candidates);
  }

  bool _detailsMatchGroup(_GlobalWorkGroup group, ScrapeWorkDetails details) {
    if (group.identityCodeKey == null) return true;
    final resolved = scrapeWorkIdentityKeyForDetails(details);
    if (resolved == group.identityKey) return true;
    final identity = parseScrapeWorkCodeIdentity(
      details.code,
      evidence: scrapeWorkIdentityEvidenceForDetails(details),
    );
    if (identity?.key == group.identityCodeKey) return true;

    // A catalog source may declare the bridge while its detail adapter only
    // returns the maker/platform surface. Reuse the typed identity from the
    // selected catalog candidate, never a global prefix normalizer, to test
    // that alternate detail surface against the same group.
    return group.candidates.any((candidate) {
      final declared = candidate.summary.externalIdentity;
      if (declared == null) return false;
      return scrapeWorkResolvedIdentityKey(
            rawCode: details.rawCode ?? details.code,
            externalIdentity: declared,
            fallback: 'detail:${details.source.storageValue}:${details.code}',
          ) ==
          group.identityKey;
    });
  }

  Future<List<_SourcePipelineOutcome>> _runGlobalDetailPipelines({
    required List<ScrapeSourceId> requestedWorkIds,
    required Map<ScrapeSourceId, _CollectedSource> collectedById,
    required List<_GlobalWorkGroup> groups,
    required WorksScrapeCancellationToken? cancellationToken,
    bool supplementalEvidence = false,
    void Function(WorksScrapeProgress progress)? onProgress,
  }) async {
    final schedulers = <ScrapeSourceId, _SourceDetailScheduler>{
      for (final sourceId in requestedWorkIds)
        sourceId: _SourceDetailScheduler(
          delay:
              sourceId == ScrapeSourceId.javbus ||
                  sourceId == ScrapeSourceId.avbase ||
                  sourceId.isFc2
              ? javBusDetailDelay
              : Duration.zero,
        ),
    };
    final fetchedBySource = <ScrapeSourceId, List<_FetchedWorkDetail>>{};
    final failedBySource = <ScrapeSourceId, List<_FailedWorkCandidate>>{};
    final sourceErrors = <ScrapeSourceId, Object>{};
    final sourceCompleted = <ScrapeSourceId, int>{};
    final sourceTotals = <ScrapeSourceId, int>{};
    for (final group in groups) {
      final sourceId = group.candidates.first.source.id;
      sourceTotals.update(sourceId, (value) => value + 1, ifAbsent: () => 1);
    }
    _notify(
      onProgress,
      0,
      _detailTotal > 0 ? _detailTotal : groups.length,
      0,
      0,
      0,
      phase: WorksScrapePhase.fetchingDetails,
      totalKnown: true,
    );

    Future<void> fetchGroup(_GlobalWorkGroup group) async {
      _FailedWorkCandidate? lastFailure;
      _FetchedWorkDetail? fetched;
      for (final candidate in group.candidates) {
        if (_isCancelled(cancellationToken)) break;
        final sourceId = candidate.source.id;
        if (sourceErrors.containsKey(sourceId)) continue;
        final attemptCode = group.storageCode.isEmpty
            ? candidate.summary.title
            : group.storageCode;
        _observer?.onWorkAttemptStarted(code: attemptCode, source: sourceId);
        try {
          final details = await schedulers[sourceId]!.add(
            () => candidate.source.fetchWorkDetails(candidate.summary),
          );
          if (!_detailsMatchGroup(group, details)) {
            lastFailure = _FailedWorkCandidate(
              candidate: candidate,
              identityKey: group.identityKey,
              reason: WorksScrapeFailureReason.detailCodeMismatch,
            );
            failedBySource.putIfAbsent(sourceId, () => []).add(lastFailure);
            _observer?.onError(
              stage: WorksScrapePhase.fetchingDetails.name,
              code: attemptCode,
              error: 'Detail code does not match the selected work.',
            );
            continue;
          }
          final storageCode = group.storageCode.isNotEmpty
              ? group.storageCode
              : scrapeWorkCanonicalStorageCode(
                      details.rawCode ?? details.code,
                      externalIdentity: details.externalIdentity,
                    ) ??
                    '';
          if (storageCode.isEmpty) {
            lastFailure = _FailedWorkCandidate(
              candidate: candidate,
              identityKey: group.identityKey,
              reason: WorksScrapeFailureReason.invalidCode,
            );
            failedBySource.putIfAbsent(sourceId, () => []).add(lastFailure);
            _observer?.onError(
              stage: WorksScrapePhase.fetchingDetails.name,
              code: attemptCode,
              error: 'Detail page did not provide a valid work code.',
            );
            continue;
          }
          final evidenced = details.copyWith(
            sourceUri: candidate.summary.detailUri,
            catalogEvidence: _mergeCatalogEvidence(details, group),
          );
          fetched = _FetchedWorkDetail(
            candidate: candidate,
            identityKey: group.identityKey,
            sourceId: sourceId,
            details: _withScrapeCode(
              evidenced,
              storageCode,
              fallbackTitle: candidate.summary.title,
              fallbackReleaseDate: candidate.summary.releaseDate,
            ),
          );
          _observer?.onWorkCompleted(
            code: storageCode,
            source: sourceId,
            state: 'details_ready',
          );
          break;
        } on JavBusVerificationRequiredException {
          rethrow;
        } on JavBusVerificationCancelledException catch (error) {
          sourceErrors[sourceId] = error;
          lastFailure = _FailedWorkCandidate(
            candidate: candidate,
            identityKey: group.identityKey,
            reason: WorksScrapeFailureReason.detailsUnavailable,
            error: error,
          );
          failedBySource.putIfAbsent(sourceId, () => []).add(lastFailure);
          _observer?.onError(
            stage: WorksScrapePhase.fetchingDetails.name,
            code: attemptCode,
            error: error,
          );
        } on Object catch (error) {
          lastFailure = _FailedWorkCandidate(
            candidate: candidate,
            identityKey: group.identityKey,
            reason: WorksScrapeFailureReason.detailsUnavailable,
            error: error,
          );
          failedBySource.putIfAbsent(sourceId, () => []).add(lastFailure);
          _observer?.onError(
            stage: WorksScrapePhase.fetchingDetails.name,
            code: attemptCode,
            error: error,
          );
        }
      }
      final outcomeSource =
          fetched?.sourceId ??
          lastFailure?.candidate.source.id ??
          group.candidates.first.source.id;
      if (fetched != null) {
        fetchedBySource.putIfAbsent(outcomeSource, () => []).add(fetched);
      }
      if (supplementalEvidence) {
        _supplementalEvidenceCompleted++;
      } else {
        _detailCompleted++;
      }
      final sourceCurrent = sourceCompleted.update(
        group.candidates.first.source.id,
        (value) => value + 1,
        ifAbsent: () => 1,
      );
      _notify(
        onProgress,
        _detailCompleted,
        _detailTotal > 0 ? _detailTotal : groups.length,
        0,
        0,
        0,
        phase: WorksScrapePhase.fetchingDetails,
        source: group.candidates.first.source.id,
        workCode: fetched?.details.code ?? group.storageCode,
        totalKnown: true,
        sourceCurrent: sourceCurrent,
        sourceTotal: sourceTotals[group.candidates.first.source.id] ?? 0,
        sourceTotalKnown: true,
      );
    }

    var nextIndex = 0;
    Future<void> worker() async {
      while (true) {
        final index = nextIndex++;
        if (index >= groups.length) return;
        await fetchGroup(groups[index]);
      }
    }

    final workerCount = groups.length < 4 ? groups.length : 4;
    await Future.wait(List.generate(workerCount, (_) => worker()));
    return [
      for (var index = 0; index < requestedWorkIds.length; index++)
        () {
          final sourceId = requestedWorkIds[index];
          final sourceError = sourceErrors[sourceId];
          final collectedResult = collectedById[sourceId]?.result;
          return _SourcePipelineOutcome(
            sourceId: sourceId,
            collected: collectedById[sourceId],
            result: sourceError == null
                ? collectedResult ??
                      ScrapeSourceRunResult(
                        source: sourceId,
                        state: ScrapeSourceRunState.unavailable,
                      )
                : ScrapeSourceRunResult(
                    source: sourceId,
                    state: ScrapeSourceRunState.cancelled,
                    discovered: collectedResult?.discovered ?? 0,
                    error: sourceError,
                  ),
            fetched: List.unmodifiable(fetchedBySource[sourceId] ?? const []),
            failedCandidates: List.unmodifiable(
              failedBySource[sourceId] ?? const [],
            ),
          );
        }(),
    ];
  }

  List<_ResolvedWorkGroup> _resolveAcrossSources(
    List<_FetchedWorkDetail> fetched,
    List<_FailedWorkCandidate> failedCandidates,
  ) {
    final groups = <String, _ResolvedWorkGroup>{};

    int sourcePriority(ScrapeSourceId source) {
      final priority = _worksSources.indexOf(source);
      return priority < 0 ? _worksSources.length : priority;
    }

    String canonicalCode(ScrapeWorkDetails details) {
      final declared = details.externalIdentity?.canonicalCode?.trim();
      return scrapeWorkCanonicalStorageCode(
            declared == null || declared.isEmpty ? details.code : declared,
            externalIdentity: details.externalIdentity,
            identityEvidence: scrapeWorkIdentityEvidenceForDetails(details),
          )?.trim() ??
          '';
    }

    int compareSourceAndCode(
      ScrapeSourceId leftSource,
      String leftCode,
      Uri leftUri,
      ScrapeSourceId rightSource,
      String rightCode,
      Uri rightUri,
    ) {
      final sourceComparison = sourcePriority(
        leftSource,
      ).compareTo(sourcePriority(rightSource));
      if (sourceComparison != 0) {
        return sourceComparison;
      }
      final codeComparison = leftCode.toLowerCase().compareTo(
        rightCode.toLowerCase(),
      );
      if (codeComparison != 0) {
        return codeComparison;
      }
      return leftUri.toString().compareTo(rightUri.toString());
    }

    final sortedFetched = [...fetched]
      ..sort(
        (left, right) => compareSourceAndCode(
          left.sourceId,
          canonicalCode(left.details),
          left.candidate.summary.detailUri,
          right.sourceId,
          canonicalCode(right.details),
          right.candidate.summary.detailUri,
        ),
      );
    for (final detail in sortedFetched) {
      final code = canonicalCode(detail.details);
      final sourceUri = detail.candidate.summary.detailUri.toString();
      // The catalog union already resolved this detail to a family. Keep
      // that key while merging detail evidence so a lower source's raw alias
      // cannot reopen an already-resolved family into a second DB row.
      final identityKey = detail.identityKey.isNotEmpty
          ? detail.identityKey
          : 'resolved:${detail.sourceId.storageValue}:$sourceUri';
      final group = groups.putIfAbsent(
        identityKey,
        () => _ResolvedWorkGroup(
          code: code,
          details: <ScrapeWorkDetails>[],
          identityKey: identityKey,
          hadSourceFailure: false,
          sourceId: detail.sourceId,
        ),
      );
      group.details.add(detail.details);
      if (sourcePriority(detail.sourceId) < sourcePriority(group.sourceId)) {
        group.sourceId = detail.sourceId;
      }
    }

    final sortedFailures = [...failedCandidates]
      ..sort(
        (left, right) => compareSourceAndCode(
          left.candidate.source.id,
          scrapeWorkCanonicalStorageCode(
                left.candidate.summary.rawCode ?? left.candidate.summary.code,
                externalIdentity: left.candidate.summary.externalIdentity,
                identityEvidence: scrapeWorkIdentityEvidenceForSummary(
                  left.candidate.summary,
                ),
              ) ??
              '',
          left.candidate.summary.detailUri,
          right.candidate.source.id,
          scrapeWorkCanonicalStorageCode(
                right.candidate.summary.rawCode ?? right.candidate.summary.code,
                externalIdentity: right.candidate.summary.externalIdentity,
                identityEvidence: scrapeWorkIdentityEvidenceForSummary(
                  right.candidate.summary,
                ),
              ) ??
              '',
          right.candidate.summary.detailUri,
        ),
      );
    for (final failed in sortedFailures) {
      final rawCode =
          failed.candidate.summary.rawCode ??
          failed.candidate.summary.code?.trim() ??
          '';
      final declared = failed.candidate.summary.externalIdentity?.canonicalCode;
      final code =
          scrapeWorkCanonicalStorageCode(
            declared == null || declared.trim().isEmpty ? rawCode : declared,
            externalIdentity: failed.candidate.summary.externalIdentity,
            identityEvidence: scrapeWorkIdentityEvidenceForSummary(
              failed.candidate.summary,
            ),
          )?.trim() ??
          '';
      final identityKey = failed.identityKey.isNotEmpty
          ? failed.identityKey
          : 'failed:${failed.candidate.source.id.storageValue}:${failed.candidate.summary.detailUri}';
      final group = groups.putIfAbsent(
        identityKey,
        () => _ResolvedWorkGroup(
          code: code,
          details: <ScrapeWorkDetails>[],
          identityKey: identityKey,
          hadSourceFailure: true,
          sourceId: failed.candidate.source.id,
          failureReason: failed.reason,
          failureError: failed.error,
        ),
      );
      group.hadSourceFailure = true;
      if (group.details.isEmpty &&
          sourcePriority(failed.candidate.source.id) <
              sourcePriority(group.sourceId)) {
        group.sourceId = failed.candidate.source.id;
        group.failureReason = failed.reason;
        group.failureError = failed.error;
      } else if (group.failureReason == null) {
        group.failureReason = failed.reason;
        group.failureError = failed.error;
      }
    }

    for (final group in groups.values) {
      group.details.sort((left, right) {
        final leftSpecial = scrapeWorkCodeIsSpecialEdition(
          left.rawCode ?? left.code,
          evidence: scrapeWorkIdentityEvidenceForDetails(left),
        );
        final rightSpecial = scrapeWorkCodeIsSpecialEdition(
          right.rawCode ?? right.code,
          evidence: scrapeWorkIdentityEvidenceForDetails(right),
        );
        if (leftSpecial != rightSpecial) {
          return leftSpecial ? 1 : -1;
        }
        final sourceComparison = sourcePriority(
          left.source,
        ).compareTo(sourcePriority(right.source));
        if (sourceComparison != 0) {
          return sourceComparison;
        }
        return (left.rawCode ?? left.code).compareTo(
          right.rawCode ?? right.code,
        );
      });
    }
    final resolved = groups.values.toList()
      ..sort((left, right) {
        final sourceComparison = sourcePriority(
          left.sourceId,
        ).compareTo(sourcePriority(right.sourceId));
        if (sourceComparison != 0) {
          return sourceComparison;
        }
        return left.identityKey.compareTo(right.identityKey);
      });
    return List.unmodifiable(resolved);
  }

  ScrapedActressDetails _mergeActressPages(
    Iterable<ScrapeActressPage> pages, {
    required ScrapeSource source,
  }) {
    String? firstValue(String? Function(ScrapedActressDetails) select) {
      for (final page in pages) {
        final value = select(page.details)?.trim();
        if (value != null && value.isNotEmpty) {
          return value;
        }
      }
      return null;
    }

    Uri? avatarUrl;
    for (final page in pages) {
      final candidate = page.details.avatarUrl;
      if (candidate != null && source.acceptsImageUri(candidate)) {
        avatarUrl = candidate;
        break;
      }
    }
    return ScrapedActressDetails(
      name: firstValue((details) => details.name),
      avatarUrl: avatarUrl,
      birthDate: firstValue((details) => details.birthDate),
      height: firstValue((details) => details.height),
      cup: firstValue((details) => details.cup),
      bust: firstValue((details) => details.bust),
      waist: firstValue((details) => details.waist),
      hip: firstValue((details) => details.hip),
    );
  }

  Future<void> _syncActressAliases({
    required int actressId,
    required List<ScrapeActressPage> pages,
  }) async {
    final existing = await db.getActressAliases(actressId);
    final scraped = pages.expand((page) => page.aliases);
    await db.replaceActressAliases(
      actressId: actressId,
      aliases: [...existing, ...scraped],
    );
  }

  Future<(ActressImageSyncStatus, ImageDimensions?)> _syncCatalogPortrait(
    int actressId,
    String? adultEmbedSlug,
    WorksScrapeCancellationToken? cancellationToken, {
    required bool replaceExisting,
    Set<ScrapeSourceId>? allowedSources,
  }) async {
    final candidates = <Uri>[];
    final communityPortraits = <Uri>[];
    final perverzijaPortraits = <Uri>{};
    var lookupFailed = false;
    for (final source in sources.values.whereType<ConfirmedCatalogSource>()) {
      if (_isCancelled(cancellationToken)) break;
      if (allowedSources != null && !allowedSources.contains(source.id)) {
        continue;
      }
      try {
        final urls = (await source.fetchPortraits()).where(
          source.acceptsPortraitUri,
        );
        if (source.id == ScrapeSourceId.fc2cmadb) {
          communityPortraits.addAll(urls);
        } else {
          candidates.addAll(urls);
        }
        if (source.id == perverzijaSource) perverzijaPortraits.addAll(urls);
      } on Exception {
        lookupFailed = true;
      }
    }
    if (adultEmbedSlug != null && !_isCancelled(cancellationToken)) {
      final client = PublicWesternCatalogClient(adultEmbedSource);
      try {
        final portrait = await client.portrait(adultEmbedSlug);
        if (portrait != null) candidates.add(portrait);
      } on Exception {
        lookupFailed = true;
      } finally {
        client.close();
      }
    }
    if (_isCancelled(cancellationToken)) {
      return (ActressImageSyncStatus.unavailable, null);
    }
    if (candidates.isEmpty && communityPortraits.isEmpty) {
      return (
        lookupFailed
            ? ActressImageSyncStatus.downloadFailed
            : ActressImageSyncStatus.unavailable,
        null,
      );
    }
    final best = await _imageSemaphore.withPermit(
      () async =>
          await bestCatalogImage(
            communityPortraits,
            isCancelled: () => _isCancelled(cancellationToken),
          ) ??
          await bestCatalogImage(
            candidates,
            isCancelled: () => _isCancelled(cancellationToken),
          ),
    );
    if (best == null) return (ActressImageSyncStatus.downloadFailed, null);
    return db.runManagedImageLifecycle(() async {
      final current = await db.getActressById(actressId);
      final previous = current?['img_path']?.toString() ?? '';
      final dimensions = await localCatalogImageDimensions(previous);
      if (_isCancelled(cancellationToken) || current == null) {
        return (ActressImageSyncStatus.unavailable, null);
      }
      if (((!replaceExisting || dimensions == null) &&
              File(previous).existsSync()) ||
          (dimensions != null &&
              dimensions.width * dimensions.height >= best.pixels)) {
        return (ActressImageSyncStatus.kept, null);
      }
      final prefix = perverzijaPortraits.contains(best.sourceUri)
          ? 'actress_perverzija'
          : 'actress';
      final newPath = path.join(
        imageDirectory,
        'actresses',
        '${prefix}_${actressId}_${DateTime.now().microsecondsSinceEpoch}.jpg',
      );
      try {
        await best.save(newPath);
      } on FileSystemException {
        return (ActressImageSyncStatus.downloadFailed, null);
      }
      var committed = false;
      try {
        if (!_isCancelled(cancellationToken)) {
          committed = await db.syncActressDetails(
            actressId: actressId,
            details: ScrapedActressDetails(imagePath: newPath),
            replaceImage: true,
          );
        }
      } finally {
        if (!committed) await _deleteManagedActressImage(newPath);
      }
      if (!committed) return (ActressImageSyncStatus.databaseFailed, null);
      await _deletePreviousManagedAvatar(previous, newPath);
      return (ActressImageSyncStatus.replaced, best.dimensions);
    });
  }

  Future<ActressImageSyncStatus> _syncActress({
    required int actressId,
    required ScrapedActressDetails details,
    required Future<ScrapedActressDetails> Function() loadFallback,
    required WorkScrapeOptions options,
    required WorksScrapeCancellationToken? cancellationToken,
  }) async {
    return db.runManagedImageLifecycle(
      () => _syncActressUnlocked(
        actressId: actressId,
        details: details,
        loadFallback: loadFallback,
        options: options,
        cancellationToken: cancellationToken,
      ),
    );
  }

  Future<ActressImageSyncStatus> _syncActressUnlocked({
    required int actressId,
    required ScrapedActressDetails details,
    required Future<ScrapedActressDetails> Function() loadFallback,
    required WorkScrapeOptions options,
    required WorksScrapeCancellationToken? cancellationToken,
  }) async {
    final current = await db.getActressById(actressId);
    final shouldSavePortrait =
        options.replaceActressImage ||
        (options.syncDetails && current != null && !_hasActressImage(current));
    final previousImagePath = current?['img_path']?.toString();
    String? imagePath;
    var imageStatus = shouldSavePortrait
        ? ActressImageSyncStatus.unavailable
        : ActressImageSyncStatus.notRequested;

    Future<ScrapedActressDetails>? fallbackFuture;
    Future<ScrapedActressDetails> fallback() =>
        fallbackFuture ??= loadFallback();

    final attempted = <Uri>{};
    Future<void> download(Uri? uri) async {
      if (uri == null ||
          !attempted.add(uri) ||
          _isCancelled(cancellationToken)) {
        return;
      }
      try {
        final version = DateTime.now().microsecondsSinceEpoch;
        imagePath = await _imageSemaphore.withPermit(
          () => actressImageDownloader.download(
            uri,
            path.join(
              imageDirectory,
              'actresses',
              'actress_${actressId}_$version.jpg',
            ),
          ),
        );
        imageStatus = ActressImageSyncStatus.replaced;
      } on Object {
        imageStatus = ActressImageSyncStatus.downloadFailed;
      }
    }

    if (shouldSavePortrait) {
      await download(details.avatarUrl);
      if (imagePath == null && !_isCancelled(cancellationToken)) {
        await download((await fallback()).avatarUrl);
      }
    }

    if (_isCancelled(cancellationToken)) {
      if (imagePath != null) {
        await _deleteManagedActressImage(imagePath!);
      }
      return imageStatus;
    }

    if (!options.syncDetails && imagePath == null) {
      return imageStatus;
    }

    final missingBirthDate = !_hasStoredValue(current?['birth_date']);
    final missingHeight = !_hasStoredValue(current?['height']);
    final missingCup = !_hasStoredValue(current?['cup']);
    final missingMeasurements = !_hasStoredValue(current?['bwh']);
    final needsFallbackDetails =
        options.syncDetails &&
        ((details.birthDate == null && missingBirthDate) ||
            (details.height == null && missingHeight) ||
            (details.cup == null && missingCup) ||
            (missingMeasurements &&
                (details.bust == null ||
                    details.waist == null ||
                    details.hip == null)));
    final backup = needsFallbackDetails && !_isCancelled(cancellationToken)
        ? await fallback()
        : const ScrapedActressDetails();
    String? value(String? primary, String? alternate, bool missingLocally) =>
        options.syncDetails
        ? primary ?? (missingLocally ? alternate : null)
        : null;
    final syncDetails = ScrapedActressDetails(
      imagePath: imagePath,
      birthDate: value(details.birthDate, backup.birthDate, missingBirthDate),
      height: value(details.height, backup.height, missingHeight),
      cup: value(details.cup, backup.cup, missingCup),
      bust: value(details.bust, backup.bust, missingMeasurements),
      waist: value(details.waist, backup.waist, missingMeasurements),
      hip: value(details.hip, backup.hip, missingMeasurements),
    );
    if (_isCancelled(cancellationToken)) {
      if (imagePath != null) {
        await _deleteManagedActressImage(imagePath!);
      }
      return imageStatus;
    }
    final updated = await db.syncActressDetails(
      actressId: actressId,
      details: syncDetails,
      missingOnly: options.fillMissingOnly,
      replaceImage: imagePath != null,
    );
    if (!updated && imagePath != null) {
      final file = File(imagePath!);
      if (file.existsSync()) {
        await file.delete();
      }
      return ActressImageSyncStatus.databaseFailed;
    } else if (updated && imagePath != null) {
      await _deletePreviousManagedAvatar(previousImagePath, imagePath!);
    }
    return imageStatus;
  }

  Future<void> _deleteManagedActressImage(String imagePath) async {
    final managedDirectory = path.normalize(
      path.absolute(path.join(imageDirectory, 'actresses')),
    );
    final image = path.normalize(path.absolute(imagePath));
    if (!path.isWithin(managedDirectory, image)) {
      return;
    }
    final file = File(image);
    if (file.existsSync()) {
      await file.delete();
    }
  }

  Future<void> _deletePreviousManagedAvatar(
    String? previousPath,
    String newPath,
  ) async {
    if (previousPath == null || previousPath.trim().isEmpty) {
      return;
    }
    final managedDirectory = path.normalize(
      path.absolute(path.join(imageDirectory, 'actresses')),
    );
    final previous = path.normalize(path.absolute(previousPath));
    final replacement = path.normalize(path.absolute(newPath));
    if (previous == replacement || !path.isWithin(managedDirectory, previous)) {
      return;
    }
    final file = File(previous);
    if (file.existsSync()) {
      await file.delete();
    }
  }

  Future<_WorkImageSaveResult> _saveWork({
    required int actressId,
    required ScrapeWorkDetails details,
    required bool missingOnly,
    WorksScrapeCancellationToken? cancellationToken,
    void Function(String code, WorkImageVariant variant)? onImageDownload,
  }) async {
    return _saveWorkUnlocked(
      actressId: actressId,
      details: details,
      missingOnly: missingOnly,
      cancellationToken: cancellationToken,
      onImageDownload: onImageDownload,
    );
  }

  Future<void> saveFc2Work(
    ScrapeWorkDetails details, {
    int? actressId,
    String? newCardName,
    String? selectedPerformerName,
  }) async {
    assert(actressId == null || newCardName == null);

    if (!details.source.isFc2) {
      throw ArgumentError('An FC2 work is required.');
    }
    await _saveWorkUnlocked(
      actressId: actressId,
      details: details,
      missingOnly: true,
      newFc2Card: newCardName == null
          ? null
          : (name: newCardName, alias: selectedPerformerName),
    );
  }

  Future<_WorkImageSaveResult> _saveWorkUnlocked({
    required int? actressId,
    ({String name, String? alias})? newFc2Card,
    required ScrapeWorkDetails details,
    required bool missingOnly,
    WorksScrapeCancellationToken? cancellationToken,
    void Function(String code, WorkImageVariant variant)? onImageDownload,
  }) async {
    if (_isCancelled(cancellationToken)) {
      throw const _ScrapeCancelled();
    }
    final code = scrapeWorkCanonicalStorageCode(
      details.code,
      externalIdentity: details.externalIdentity,
      identityEvidence: scrapeWorkIdentityEvidenceForDetails(details),
    );
    if (code == null) {
      throw ArgumentError('Work code must not be empty.');
    }
    if (details.code != code) {
      details = _withScrapeCode(
        details,
        code,
        fallbackTitle: details.title,
        fallbackReleaseDate: details.releaseDate,
      );
    }
    final performers = details.performers;
    final performerSource = performers?.isNotEmpty == true
        ? details.source.storageValue
        : null;
    var targetActressId = actressId;
    Future<int> upsert(Work work) async {
      if (targetActressId case final int target) {
        return db.upsertActressWork(
          actressId: target,
          work: work,
          missingOnly: missingOnly,
          performerSource: performerSource,
          performers: performers,
          provenance: details.provenanceFor(0),
        );
      }
      if (newFc2Card != null) {
        final created = await db.createFc2CardWithWork(
          name: newFc2Card.name,
          alias: newFc2Card.alias,
          work: work,
          performerSource: performerSource,
          performers: performers,
          provenance: details.provenanceFor(0),
        );
        targetActressId = created.actressId;
        return created.workId;
      }
      return db.upsertUnidentifiedFc2Work(
        work: work,
        performerSource: performerSource,
        performers: performers,
        provenance: details.provenanceFor(0),
      );
    }

    final prepared = await db.runManagedImageLifecycle(() async {
      final workId = await upsert(details.toWork());
      final current = await db.getWorkById(workId);
      return _PreparedWorkImage(
        details: details,
        currentCard: current?['card_image_path']?.toString() ?? '',
        currentDetail: current?['detail_image_path']?.toString() ?? '',
      );
    });
    if (_isCancelled(cancellationToken)) {
      throw const _ScrapeCancelled();
    }
    CatalogImage? catalogImage;
    if (details.source.usesConfirmedPerformer &&
        imageUriDownloader == null &&
        (!missingOnly ||
            !File(prepared.currentCard).existsSync() ||
            !File(prepared.currentDetail).existsSync())) {
      catalogImage = await _imageSemaphore.withPermit(
        () => bestCatalogImage(
          details.imageUris.where(
            (uri) => _acceptsCatalogCover(details.source, uri),
          ),
          isCancelled: () => _isCancelled(cancellationToken),
        ),
      );
    }
    if (_isCancelled(cancellationToken)) throw const _ScrapeCancelled();
    final imageResults = await Future.wait<_WorkImageResult>([
      _downloadWorkImage(
        details: prepared.details,
        variant: WorkImageVariant.card,
        targetPath: path.join(
          imageDirectory,
          'works',
          workImageDownloader.fileNameFor(
            code: prepared.details.code,
            variant: WorkImageVariant.card,
          ),
        ),
        currentPath: prepared.currentCard,
        missingOnly: missingOnly,
        catalogImage: catalogImage,
        onImageDownload: onImageDownload,
      ),
      _downloadWorkImage(
        details: prepared.details,
        variant: WorkImageVariant.detail,
        targetPath: path.join(
          imageDirectory,
          'works',
          workImageDownloader.fileNameFor(
            code: prepared.details.code,
            variant: WorkImageVariant.detail,
          ),
        ),
        currentPath: prepared.currentDetail,
        missingOnly: missingOnly,
        catalogImage: catalogImage,
        onImageDownload: onImageDownload,
      ),
    ]);
    if (_isCancelled(cancellationToken)) {
      throw const _ScrapeCancelled();
    }
    final cardPath = imageResults[0];
    final detailPath = imageResults[1];
    final work = prepared.details.toWork(
      cardImagePath: cardPath.path,
      detailImagePath: detailPath.path,
    );
    await db.runManagedImageLifecycle(() => upsert(work));
    return _WorkImageSaveResult(
      missingFromSource:
          details.source == perverzijaSource && details.imageUris.isEmpty,
      failedVariants: {
        if (cardPath.failed) WorkImageVariant.card,
        if (detailPath.failed) WorkImageVariant.detail,
      },
    );
  }

  Future<_WorkImageResult> _downloadWorkImage({
    required ScrapeWorkDetails details,
    required WorkImageVariant variant,
    required String targetPath,
    required String currentPath,
    required bool missingOnly,
    required CatalogImage? catalogImage,
    void Function(String code, WorkImageVariant variant)? onImageDownload,
  }) async {
    if (missingOnly &&
        currentPath.isNotEmpty &&
        File(currentPath).existsSync()) {
      return _WorkImageResult(path: currentPath);
    }
    if (details.source.usesConfirmedPerformer) {
      final urls = details.imageUris.where(
        (uri) => _acceptsCatalogCover(details.source, uri),
      );
      final failed =
          urls.isNotEmpty ||
          (details.source == perverzijaSource &&
              !File(currentPath).existsSync());
      if (imageUriDownloader == null) {
        if (catalogImage != null) {
          final existing = await localCatalogImageDimensions(currentPath);
          if ((existing == null && File(currentPath).existsSync()) ||
              (existing != null &&
                  existing.width * existing.height >= catalogImage.pixels)) {
            return _WorkImageResult(path: currentPath);
          }
          try {
            onImageDownload?.call(details.code, variant);
            await catalogImage.save(targetPath);
            return _WorkImageResult(path: targetPath);
          } on FileSystemException {
            // Leave the previous image in use when saving fails.
          }
        }
        return _WorkImageResult(
          path: currentPath.isEmpty ? null : currentPath,
          failed: failed,
        );
      }
      for (final uri in urls) {
        onImageDownload?.call(details.code, variant);
        final downloader = imageUriDownloader!;
        try {
          final saved = await _imageSemaphore.withPermit(
            () => downloader.download(uri: uri, targetPath: targetPath),
          );
          return _WorkImageResult(path: saved);
        } on Exception {
          continue;
        }
      }
      return _WorkImageResult(
        path: currentPath.isEmpty ? null : currentPath,
        failed: failed,
      );
    }
    onImageDownload?.call(details.code, variant);
    // Work images must come only from the explicit WorkImagePolicy hosts
    // (DMM/MGStage). Source pages are metadata and avatar sources only; never
    // use their jacket/gallery URI as a work image or as a fallback here.
    try {
      await _imageSemaphore.withPermit(
        () => workImageDownloader.downloadToFile(
          code: details.code,
          studio: details.studio,
          publisher: details.publisher,
          originalImageEvidenceUris: details.originalImageEvidenceUris,
          variant: variant,
          targetPath: targetPath,
        ),
      );
      return _WorkImageResult(path: targetPath);
    } catch (_) {
      return _WorkImageResult(
        path: currentPath.isEmpty ? null : currentPath,
        failed: true,
      );
    }
  }

  bool _acceptsCatalogCover(ScrapeSourceId source, Uri uri) {
    if (source.isFc2) return acceptsFc2Cover(uri);
    return sources[source]?.acceptsImageUri(uri) == true &&
        uri.userInfo.isEmpty &&
        (!uri.hasPort || uri.port == 443);
  }

  ScrapeWorkDetails _withScrapeCode(
    ScrapeWorkDetails details,
    String code, {
    required String fallbackTitle,
    required String? fallbackReleaseDate,
  }) {
    return ScrapeWorkDetails(
      source: details.source,
      code: code,
      rawCode: details.rawCode ?? details.code,
      title: details.title.trim().isEmpty ? fallbackTitle : details.title,
      releaseDate: details.releaseDate ?? fallbackReleaseDate,
      durationMinutes: details.durationMinutes,
      studio: details.studio,
      publisher: details.publisher,
      series: details.series,
      performerCount: details.performerCount,
      performers: details.performers,
      imageUris: details.imageUris,
      originalImageEvidenceUris: details.originalImageEvidenceUris,
      fieldSources: details.fieldSources,
      sourceUri: details.sourceUri,
      description: details.description,
      includedWorks: details.includedWorks,
      parentWorks: details.parentWorks,
      genres: details.genres,
      coPerformance: details.coPerformance,
      provenanceFacts: details.provenanceFacts,
      externalIdentity: details.externalIdentity,
      catalogEvidence: details.catalogEvidence,
    );
  }

  Future<ScrapeWorkDetails> _enrichJapaneseMetadata(
    _ResolvedWorkGroup work,
    ScrapeWorkDetails primary,
    Map<ScrapeSourceId, _SourceDetailScheduler> durationSchedulers,
    WorksScrapeCancellationToken? cancellationToken, {
    required bool lookupDuration,
  }) async {
    final matchedDetails = work.details
        .where(
          (detail) => ScrapeWorksGroup.japanese.sources.contains(detail.source),
        )
        .toList();
    var runtime = matchedDetails
        .where((detail) => detail.durationMinutes != null)
        .firstOrNull;
    if (runtime == null && lookupDuration) {
      final checked = matchedDetails.map((detail) => detail.source).toSet();
      for (final entry in durationSchedulers.entries) {
        if (_isCancelled(cancellationToken)) break;
        if (checked.contains(entry.key)) continue;
        final adapter = sources[entry.key] as ScrapeSourceWorkCodeLookup;
        try {
          final detail = await entry.value.add(
            () => adapter.fetchWorkDetailsByCode(work.code),
          );
          if (detail == null ||
              (scrapeWorkIdentityKeyForDetails(detail) != work.identityKey &&
                  _workCodeKey(detail.code) != _workCodeKey(work.code))) {
            continue;
          }
          matchedDetails.add(detail);
          if (detail.durationMinutes != null) {
            runtime = detail;
            break;
          }
        } on Exception {
          // Optional metadata must not hold up an otherwise complete work.
        }
      }
    }
    return primary.copyWith(
      durationMinutes: runtime?.durationMinutes,
      performers: [
        for (final detail in matchedDetails)
          for (final performer in detail.performers ?? const <WorkPerformer>[])
            WorkPerformer(
              name: performer.name,
              source: performer.source ?? detail.source,
              sourceUri: performer.sourceUri,
            ),
      ],
      fieldSources: {
        ...primary.fieldSources,
        if (runtime case final provider?)
          'duration_minutes':
              provider.fieldSources['duration_minutes'] ??
              WorkFieldSourceEvidence(
                source: provider.source.storageValue,
                sourceUri: provider.sourceUri,
              ),
      },
    );
  }

  bool _hasExactMatch(Iterable<ScrapeSourceRunResult> results) {
    return results.any(
      (result) =>
          result.error != null ||
          result.state == ScrapeSourceRunState.failed ||
          result.state == ScrapeSourceRunState.zeroResults,
    );
  }

  Map<String, _ExistingWorkState> _indexExistingWorks(
    Iterable<Map<String, Object?>> rows,
  ) {
    final result = <String, _ExistingWorkState>{};
    for (final row in rows) {
      final rawCode = row['code']?.toString().trim() ?? '';
      if (rawCode.isEmpty) continue;
      final canonicalCode = scrapeWorkCanonicalStorageCode(rawCode) ?? rawCode;
      result[_workCodeKey(canonicalCode)] = _ExistingWorkState(
        needsScrape: _existingWorkNeedsScrape(row),
        hasDuration: _hasStoredValue(row['duration_minutes']),
      );
    }
    return result;
  }

  bool _existingWorkNeedsScrape(Map<String, Object?> row) {
    const metadataFields = <String>[
      'title',
      'release_date',
      'duration_minutes',
      'studio',
      'publisher',
      'series',
    ];
    for (final field in metadataFields) {
      if (!_hasStoredValue(row[field])) return true;
    }
    for (final field in <String>['card_image_path', 'detail_image_path']) {
      final value = row[field]?.toString().trim() ?? '';
      if (value.isEmpty || !File(value).existsSync()) return true;
    }
    return false;
  }

  bool _shouldFetchActressDetails(
    WorkScrapeOptions options,
    Map<String, Object?>? existing,
  ) {
    if (options.replaceActressImage) return true;
    if (!options.syncDetails) return false;
    if (!options.fillMissingOnly ||
        existing == null ||
        !_hasActressImage(existing)) {
      return true;
    }
    return const <String>[
      'height',
      'bwh',
      'cup',
      'birth_date',
    ].any((field) => !_hasStoredValue(existing[field]));
  }

  static bool _hasActressImage(Map<String, Object?> actress) =>
      File(actress['img_path']?.toString() ?? '').existsSync();

  static bool _hasStoredValue(Object? value) {
    return value != null && value.toString().trim().isNotEmpty;
  }

  static String _workCodeKey(String value) => value.trim().toUpperCase();

  String? _workGroupCodeKey(_GlobalWorkGroup group) {
    final code = group.storageCode.trim();
    return code.isEmpty ? null : _workCodeKey(code);
  }

  bool _isCancelled(WorksScrapeCancellationToken? token) =>
      token?.shouldStop ?? false;

  void _notify(
    void Function(WorksScrapeProgress progress)? callback,
    int current,
    int total,
    int saved,
    int excluded,
    int failed, {
    int review = 0,
    WorksScrapePhase phase = WorksScrapePhase.savingWorks,
    ScrapeSourceId? source,
    String? workCode,
    bool totalKnown = false,
    bool updateSourceProgress = true,
    int? sourceCurrent,
    int? sourceTotal,
    bool? sourceTotalKnown,
    int? sourceDiscovered,
  }) {
    if (source != null) {
      final previous = _sourceProgress[source];
      final effectiveSourceTotal = sourceTotal ?? previous?.total ?? total;
      final effectiveSourceTotalKnown =
          sourceTotalKnown ?? previous?.totalKnown ?? totalKnown;
      final effectiveSourceCurrent = updateSourceProgress
          ? sourceCurrent ?? current
          : previous?.current ?? sourceCurrent ?? current;
      _sourceProgress[source] = WorksScrapeSourceProgress(
        phase: phase,
        current: effectiveSourceCurrent,
        total: effectiveSourceTotal,
        totalKnown: effectiveSourceTotalKnown,
        workCode: workCode,
        discovered: sourceDiscovered ?? previous?.discovered ?? 0,
      );
    }
    final isCollection =
        phase == WorksScrapePhase.collectingSources ||
        phase == WorksScrapePhase.syncingActress;
    final effectiveTotal = !isCollection && _uniqueTotal > 0
        ? _uniqueTotal
        : total;
    final effectiveCurrent = switch (phase) {
      WorksScrapePhase.fetchingDetails => _detailCompleted,
      WorksScrapePhase.savingWorks ||
      WorksScrapePhase.downloadingImages ||
      WorksScrapePhase.completed => saved + excluded + failed,
      _ => current,
    };
    final progress = WorksScrapeProgress(
      phase: phase,
      current: effectiveCurrent,
      total: effectiveTotal,
      saved: saved,
      excluded: excluded,
      failed: failed,
      review: review,
      totalKnown: totalKnown || (!isCollection && _uniqueTotal > 0),
      source: source,
      workCode: workCode,
      sourceProgress: Map.unmodifiable(_sourceProgress),
      detailsSource: _detailsSource,
      worksSources: _worksSources,
      rawDiscovered: _rawDiscovered,
      duplicateCount: _duplicateCount,
      detailCompleted: _detailCompleted,
      detailTotal: _detailTotal,
      supplementalEvidenceCompleted: _supplementalEvidenceCompleted,
      supplementalEvidenceTotal: _supplementalEvidenceTotal,
    );
    callback?.call(progress);
    _observer?.onProgress(progress);
  }

  void _notifyWorkOutcome({
    required String code,
    required ScrapeSourceId source,
    required _CanonicalWorkStatus status,
    WorksScrapeFailure? failure,
    String? reason,
    Set<WorkImageVariant> imageFailures = const <WorkImageVariant>{},
    bool cancelled = false,
    bool review = false,
    Map<String, Object?> metadata = const <String, Object?>{},
  }) {
    _observer?.onWorkOutcome(
      code: code,
      source: source,
      outcome: cancelled
          ? ScrapeWorkOutcomeState.cancelled
          : review && status == _CanonicalWorkStatus.saved
          ? ScrapeWorkOutcomeState.review
          : switch (status) {
              _CanonicalWorkStatus.saved => ScrapeWorkOutcomeState.saved,
              _CanonicalWorkStatus.excluded => ScrapeWorkOutcomeState.excluded,
              _CanonicalWorkStatus.failed => ScrapeWorkOutcomeState.failed,
            },
      error: failure?.error,
      reason: reason ?? failure?.reason.name,
      imageFailureVariants: imageFailures.map((variant) => variant.name),
      metadata: metadata,
    );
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

final class _WorkCandidate {
  const _WorkCandidate({required this.source, required this.summary});

  final ScrapeSource source;
  final ScrapeWorkSummary summary;
}

final class _GlobalWorkGroup {
  const _GlobalWorkGroup({
    required this.identityKey,
    required this.identityCodeKey,
    required this.storageCode,
    required this.candidates,
    required this.catalogEvidence,
    required this.ordinal,
  });

  final String identityKey;
  final String? identityCodeKey;
  final String storageCode;
  final List<_WorkCandidate> candidates;
  final List<ScrapeCatalogWorkEvidence> catalogEvidence;
  final int ordinal;
}

final class _GlobalCandidateSelection {
  const _GlobalCandidateSelection({
    required this.groups,
    required this.rawDiscovered,
    required this.uniqueCount,
    required this.duplicateCount,
  });

  final List<_GlobalWorkGroup> groups;
  final int rawDiscovered;
  final int uniqueCount;
  final int duplicateCount;
}

final class _ExistingWorkState {
  const _ExistingWorkState({
    required this.needsScrape,
    required this.hasDuration,
  });

  final bool needsScrape;
  final bool hasDuration;
}

final class _SourcePipelineOutcome {
  const _SourcePipelineOutcome({
    required this.sourceId,
    required this.result,
    this.collected,
    this.fetched = const [],
    this.failedCandidates = const [],
    this.unavailableCategoryEvidence = const {},
    this.categoryAttempts = const {},
    this.optionalCategoryEvidence = false,
  });

  final ScrapeSourceId sourceId;
  final _CollectedSource? collected;
  final ScrapeSourceRunResult result;
  final List<_FetchedWorkDetail> fetched;
  final List<_FailedWorkCandidate> failedCandidates;
  final Set<String> unavailableCategoryEvidence;
  final Set<String> categoryAttempts;
  final bool optionalCategoryEvidence;
}

final class _FetchedWorkDetail {
  const _FetchedWorkDetail({
    required this.candidate,
    required this.identityKey,
    required this.sourceId,
    required this.details,
  });

  final _WorkCandidate candidate;
  final String identityKey;
  final ScrapeSourceId sourceId;
  final ScrapeWorkDetails details;
}

final class _FailedWorkCandidate {
  const _FailedWorkCandidate({
    required this.candidate,
    required this.identityKey,
    required this.reason,
    this.error,
  });

  final _WorkCandidate candidate;
  final String identityKey;
  final WorksScrapeFailureReason reason;
  final Object? error;
}

final class _ResolvedWorkGroup {
  _ResolvedWorkGroup({
    required this.code,
    required this.details,
    required this.identityKey,
    required this.hadSourceFailure,
    required this.sourceId,
    this.failureReason,
    this.failureError,
  });

  final String code;
  final List<ScrapeWorkDetails> details;
  final String identityKey;
  ScrapeSourceId sourceId;
  bool hadSourceFailure;
  WorksScrapeFailureReason? failureReason;
  Object? failureError;
}

enum _CanonicalWorkStatus { saved, excluded, failed }

final class _CanonicalWorkOutcome {
  _CanonicalWorkOutcome({
    required this.code,
    required this.status,
    this.failure,
    Set<WorkImageVariant> imageFailures = const <WorkImageVariant>{},
    this.imageMissingFromSource = false,
    this.reason,
    this.review = false,
    Map<String, Object?> metadata = const <String, Object?>{},
  }) : imageFailures = {...imageFailures},
       metadata = Map.unmodifiable(metadata);

  final String code;
  _CanonicalWorkStatus status;
  WorksScrapeFailure? failure;
  String? reason;
  bool review;
  Map<String, Object?> metadata;
  final Set<WorkImageVariant> imageFailures;
  bool imageMissingFromSource;
}

final class _WorkImageResult {
  const _WorkImageResult({this.path, this.failed = false});

  final String? path;
  final bool failed;
}

final class _PreparedWorkImage {
  const _PreparedWorkImage({
    required this.details,
    required this.currentCard,
    required this.currentDetail,
  });

  final ScrapeWorkDetails details;
  final String currentCard;
  final String currentDetail;
}

final class _WorkImageSaveResult {
  const _WorkImageSaveResult({
    required this.failedVariants,
    required this.missingFromSource,
  });

  final Set<WorkImageVariant> failedVariants;
  final bool missingFromSource;
}

final class _SourceDetailScheduler {
  _SourceDetailScheduler({required this.delay});

  final Duration delay;
  Future<void> _tail = Future<void>.value();
  bool _hasStarted = false;

  Future<T> add<T>(Future<T> Function() operation) {
    final completer = Completer<T>();
    _tail = _tail.then((_) async {
      if (_hasStarted && delay > Duration.zero) {
        await Future<void>.delayed(delay);
      }
      _hasStarted = true;
      try {
        completer.complete(await operation());
      } on Object catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      }
    });
    return completer.future;
  }
}

class _ScrapeCancelled implements Exception {
  const _ScrapeCancelled();
}

final class _AsyncSemaphore {
  _AsyncSemaphore(this._available) : assert(_available > 0);

  int _available;
  final Queue<Completer<void>> _waiters = Queue<Completer<void>>();

  Future<T> withPermit<T>(Future<T> Function() action) async {
    await _acquire();
    try {
      return await action();
    } finally {
      _release();
    }
  }

  Future<void> _acquire() {
    if (_available > 0) {
      _available--;
      return Future<void>.value();
    }
    final waiter = Completer<void>();
    _waiters.addLast(waiter);
    return waiter.future;
  }

  void _release() {
    if (_waiters.isEmpty) {
      _available++;
      return;
    }
    _waiters.removeFirst().complete();
  }
}
