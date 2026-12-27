import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:path/path.dart' as path;

import '../components/frame_image.dart';
import '../core/database.dart';
import '../core/resource_policy.dart';
import '../models/catalog_identity.dart';
import '../models/scrape_source_settings.dart';
import '../models/scrape_exclusion_policy.dart' show ScrapeFinalAction;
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
import 'javbus/official_cover_evidence.dart';
import 'scrape/provenance_semantics.dart';
import 'javbus/work_image_policy.dart';
import 'new_work_tracking_repository.dart';
import 'safe_image.dart';
import 'scrape/scrape_category_classifier.dart';
import 'scrape/scrape_classification_context.dart';
import 'scrape/scrape_image_downloader.dart';
import 'scrape/scrape_http_queue.dart';
import 'scrape/scrape_models.dart';
import 'scrape_run_observer.dart';
import 'scrape/scrape_source.dart';
import 'scrape/scrape_source_registry.dart';
import 'scrape/work_identity.dart';
import 'website_session_manager.dart';
import 'website_verification.dart';

part 'scrape/works_scrape_catalog.dart';
part 'scrape/works_scrape_pipeline.dart';
part 'scrape/works_scrape_storage.dart';
part 'scrape/works_scrape_requests.dart';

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
  final _retiredCovers = <String>{};
  ScrapeRunObserver? _observer;
  bool _runActive = false;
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
    Map<String, ScrapeWorkOutcomeState> settledWorks = const {},
  }) async {
    if (_runActive) {
      throw StateError('A scrape is already running in this session.');
    }
    _runActive = true;
    try {
      Future<WorksScrapeResult> run() => _scrape(
        actressId: actressId,
        actressName: actressName,
        aliases: aliases,
        options: options,
        sourceSettings: sourceSettings,
        cancellationToken: cancellationToken,
        onProgress: onProgress,
        observer: observer,
        settledWorks: settledWorks,
      );
      return await ScrapeHttpQueue(
        isStopped: () => _isCancelled(cancellationToken),
      ).scope(
        // A tracking check never prompts for verification mid-batch; the
        // source reports verificationRequired and the actress is skipped.
        () => options.trackingCheck
            ? ScrapeHttpQueue.withoutVerification(run)
            : run(),
      );
    } finally {
      _runActive = false;
      _observer = null;
    }
  }

  /// Retries only missing image variants for an existing collection entry.
  Future<Set<WorkImageVariant>> repairWorkImages({
    required int actressId,
    required String code,
    required Set<WorkImageVariant> variants,
    required WorksScrapeCancellationToken cancellationToken,
  }) => ScrapeHttpQueue(isStopped: () => cancellationToken.shouldStop).scope(
    () => _repairWorkImages(
      actressId: actressId,
      code: code,
      variants: variants,
      cancellationToken: cancellationToken,
    ),
  );

  Future<WorksScrapeResult> _scrape({
    required int actressId,
    required String actressName,
    required List<String> aliases,
    required WorkScrapeOptions options,
    required ScrapeSourceSettings? sourceSettings,
    required WorksScrapeCancellationToken? cancellationToken,
    required void Function(WorksScrapeProgress progress)? onProgress,
    required ScrapeRunObserver? observer,
    required Map<String, ScrapeWorkOutcomeState> settledWorks,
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
    final existingWorksFuture = options.fillMissingOnly
        ? db.getWorksForActress(actressId).then(_indexExistingWorks)
        : Future.value(const <String, _ExistingWorkState>{});
    final existingActressFuture = db.getActressById(actressId);
    final requestedWorkIds = ScrapeSourceRegistry.resolveWorksSources(
      settings.worksSources,
    );
    final usesJapaneseSources = requestedWorkIds.any(
      ScrapeWorksGroup.japanese.sources.contains,
    );
    final fallbackId = settings.fallbackActressDetailsSource;
    final aliasSourceId = options.scrapeAliases ? settings.aliasSource : null;
    _detailsSource = settings.actressDetailsSource;
    _worksSources = List.unmodifiable(requestedWorkIds);
    final requests = _WorkRequests(
      delay: javBusDetailDelay,
      isStopped: () => _isCancelled(cancellationToken),
    );
    final settled = {
      for (final entry in settledWorks.entries)
        _workCodeKey(entry.key): entry.value,
    };
    // Tracking check: codes already linked to this actress, dismissed
    // by her, or decisively excluded under the same category settings
    // are known. Catalogs stop paging after the first page made only of
    // known codes, and known works skip detail fetch, category
    // re-check, and image work entirely. Excluded works must be in this
    // set: otherwise every page containing one looks unknown, the scan
    // pages the whole catalog, and every excluded candidate is
    // re-fetched (detail + supplemental evidence, serially paced) on
    // every check.
    final knownCodeKeys = options.trackingCheck
        ? await NewWorkTrackingRepository(db: db).knownCodeKeys(
            actressId,
            options: options,
            worksSources: requestedWorkIds,
            evidenceSources: categoryEvidenceSources,
          )
        : const <String>{};
    bool isKnownSummary(ScrapeWorkSummary summary) {
      final code = scrapeWorkCanonicalStorageCode(
        summary.rawCode ?? summary.code,
        externalIdentity: summary.externalIdentity,
        identityEvidence: scrapeWorkIdentityEvidenceForSummary(summary),
      );
      return code != null && knownCodeKeys.contains(_workCodeKey(code));
    }

    bool shouldStopAfterPage(List<ScrapeWorkSummary> pageWorks) =>
        pageWorks.isNotEmpty && pageWorks.every(isKnownSummary);
    final workProgress = _WorkRunOutcomes(
      () => _skippedExistingCount,
      settled.values,
    );
    final prefetched = <(ScrapeSourceId, String)>{};
    final preparations = <Future<void>>[];
    final retryKeys = options.retryWorkCodes.map(_workCodeKey).toSet();
    Future<void> prepareDetails(
      ScrapeSource source,
      List<ScrapeWorkSummary> page,
    ) async {
      if (requestedWorkIds.firstOrNull != source.id || page.isEmpty) return;
      final existingWorkStates = await existingWorksFuture;
      if (_isCancelled(cancellationToken)) return;
      for (final summary in page) {
        final evidence = scrapeWorkIdentityEvidenceForSummary(summary);
        final rawCode = summary.rawCode ?? summary.code;
        final code = scrapeWorkCanonicalStorageCode(
          rawCode,
          externalIdentity: summary.externalIdentity,
          identityEvidence: evidence,
        );
        if (code == null ||
            scrapeWorkCodeIsSpecialEdition(rawCode, evidence: evidence) ||
            knownCodeKeys.contains(_workCodeKey(code)) ||
            settled.containsKey(_workCodeKey(code)) ||
            (retryKeys.isNotEmpty && !retryKeys.contains(_workCodeKey(code))) ||
            (existingWorkStates[_workCodeKey(code)]?.needsScrape == false &&
                !retryKeys.contains(_workCodeKey(code)) &&
                !_checksJapaneseCategories(
                  code,
                  source.id,
                  options.selectedCategories,
                )) ||
            !prefetched.add((source.id, _workCodeKey(code)))) {
          continue;
        }
        requests.prepare(_WorkCandidate(source: source, summary: summary));
      }
    }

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
                if (!_isCancelled(cancellationToken)) {
                  preparations.add(prepareDetails(source, progress.newWorks));
                }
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
              shouldStopAfterPage: options.trackingCheck
                  ? shouldStopAfterPage
                  : null,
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
    final existingActress = await existingActressFuture;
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
        !options.trackingCheck &&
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

    final existingWorkStates = await existingWorksFuture;
    final sourcePipelines = _runConditionalWorkPipelines(
      requestedWorkIds: requestedWorkIds,
      collectedById: collectedById,
      retryWorkCodes: options.retryWorkCodes,
      selectedCategories: options.selectedCategories,
      classificationContext: classificationContext,
      existingWorkStates: existingWorkStates,
      settledCodes: settled.keys.toSet(),
      knownCodeKeys: knownCodeKeys,
      ensureCollection: ensureCollection,
      cancellationToken: cancellationToken,
      onProgress: onProgress,
      requests: requests,
      onResolved: (work, unavailable, attempts) => _completeWork(
        resolved: work,
        evidenceUnavailable: unavailable,
        categoryAttempts: attempts,
        progress: workProgress,
        requests: requests,
        actressId: actressId,
        options: options,
        classificationContext: classificationContext,
        existingWorkStates: existingWorkStates,
        cancellationToken: cancellationToken,
        onProgress: onProgress,
      ),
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
    await Future.wait(preparations);
    await requests.drainPreparations();
    if (_retiredCovers.isNotEmpty) {
      for (final cover in _retiredCovers) {
        evictFrameFileImage(cover);
      }
      _retiredCovers.clear();
      await db.runManagedImageLifecycle(db.flushDataTransferFileDeletions);
    }
    final verificationError = pipelineResults.verificationError;
    if (!_isCancelled(cancellationToken) && verificationError != null) {
      throw verificationError;
    }
    for (final pipeline in pipelineResults.sources) {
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

    final successfulWorkSources = pipelineResults.sources
        .where(
          (pipeline) =>
              requestedWorkIds.contains(pipeline.sourceId) &&
              pipeline.collected?.result.succeeded == true,
        )
        .toList(growable: false);
    if (successfulWorkSources.isEmpty && !_isCancelled(cancellationToken)) {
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

    final saved = workProgress.saved;
    final review = workProgress.review;
    final excluded = workProgress.excluded;
    final failed = workProgress.failed;
    final outcomes = workProgress.outcomes;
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
        workProgress.hadSourceFailure;
    if (!cancelled) {
      _notify(
        onProgress,
        workProgress.completed,
        _detailTotal,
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

  Future<void> _completeWork({
    required _ResolvedWorkGroup resolved,
    required bool evidenceUnavailable,
    required Set<ScrapeSourceId> categoryAttempts,
    required _WorkRunOutcomes progress,
    required _WorkRequests requests,
    required int actressId,
    required WorkScrapeOptions options,
    required ScrapeClassificationContext classificationContext,
    required Map<String, _ExistingWorkState> existingWorkStates,
    required WorksScrapeCancellationToken? cancellationToken,
    required void Function(WorksScrapeProgress progress)? onProgress,
  }) async {
    if (_isCancelled(cancellationToken)) return;
    progress.hadSourceFailure |= resolved.hadSourceFailure;
    final code = scrapeWorkCanonicalStorageCode(resolved.code);
    if (code == null) {
      final failureCode = resolved.code.isEmpty ? '未知番號：來源候選' : resolved.code;
      progress.record(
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
      progress.record(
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
        selectedCategories:
            _checksJapaneseCategories(
              code,
              selectedDetails.source,
              options.selectedCategories,
            )
            ? options.selectedCategories
            : const [],
        details: resolved.details,
        context: classificationContext,
        evidenceUnavailable: evidenceUnavailable,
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
          ...categoryAttempts.map((source) => source.storageValue),
        }.toList(),
        'primarySource': selectedDetails.source.storageValue,
        'secondaryEscalated': resolved.details.length > 1,
        if (resolved.details.length > 1)
          'escalationReason': selectedDetails.source.isFc2
              ? 'cross_source_metadata'
              : 'primary_uncertain',
      };
      if (decision.finalAction == ScrapeFinalAction.exclude) {
        // Persist the decisive exclusion (manual scrapes seed this too)
        // so repeat tracking checks skip this work entirely. Keyed by
        // the category/policy settings: changing them re-evaluates.
        try {
          await NewWorkTrackingRepository(db: db).recordSeenExcluded(
            actressId: actressId,
            code: code,
            settingsKey: trackingSeenSettingsKey(
              options: options,
              worksSources: _worksSources,
              evidenceSources: categoryEvidenceSources,
            ),
          );
        } on Object {
          // A failed seen-record only costs speed on the next check.
        }
        progress.record(
          identityKey: resolved.identityKey,
          code: code,
          status: _CanonicalWorkStatus.excluded,
          reason: decision.reason,
          metadata: decisionMetadata,
        );
      } else {
        try {
          final detailsToSave =
              fc2ProductId(code) == null &&
                  ScrapeWorksGroup.japanese.sources.contains(
                    selectedDetails.source,
                  )
              ? await _enrichJapaneseMetadata(
                  resolved,
                  selectedDetails,
                  requests,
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
                progress.completed,
                _detailTotal,
                progress.saved,
                progress.excluded,
                progress.failed,
                review: progress.review,
                phase: WorksScrapePhase.downloadingImages,
                source: resolved.sourceId,
                workCode: imageCode,
                totalKnown: true,
                updateSourceProgress: false,
              );
            },
          );
          progress.record(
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
          return;
        } catch (_) {
          progress.record(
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

    final outcome = progress.outcomes[resolved.identityKey]!;
    _notifyWorkOutcome(
      code: outcome.code,
      source: resolved.sourceId,
      status: outcome.status,
      failure: outcome.failure,
      reason: outcome.reason,
      imageFailures: outcome.imageFailures,
      review: outcome.review,
      metadata: outcome.metadata,
    );
    _notify(
      onProgress,
      progress.completed,
      _detailTotal,
      progress.saved,
      progress.excluded,
      progress.failed,
      review: progress.review,
      phase: WorksScrapePhase.savingWorks,
      source: resolved.sourceId,
      totalKnown: true,
      updateSourceProgress: false,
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
    final requests = _WorkRequests(
      delay: javBusDetailDelay,
      isStopped: () => false,
    );
    await ScrapeHttpQueue(isStopped: () => false).scope(
      () => Future.wait([
        for (final group in groups)
          _runCategoryEvidence(
            sourceIds: sourceIds,
            requests: requests,
            unresolved: [group],
            record: (result) {
              for (final work in result.fetched) {
                (details[work.identityKey] ??= []).add(work.details);
              }
              unavailable.addAll(result.unavailableCategoryEvidence);
            },
            remainingGroups: (groups) => groups
                .where(
                  (group) => ScrapeCategoryClassifier.shouldCheckOtherSources(
                    decide(group.identityKey),
                    selectedCategories,
                  ),
                )
                .toList(),
          ),
      ]),
    );
    return {for (final code in codes) code: decide(identityByCode[code])};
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
    _WorkRequests requests,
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
      for (final id in _worksSources.where(
        ScrapeWorksGroup.japanese.sources.contains,
      )) {
        if (_isCancelled(cancellationToken)) break;
        final source = sources[id];
        if (checked.contains(id) || source is! ScrapeSourceWorkCodeLookup) {
          continue;
        }
        try {
          final detail = await requests.lookup(
            source!,
            work.code,
            optional: true,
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
    final imageEvidence = <Uri>{...primary.originalImageEvidenceUris};
    if (officialCoverPair(work.code, imageEvidence) == null) {
      for (final detail in matchedDetails) {
        if (_sameCoverWork(primary, detail)) {
          imageEvidence.addAll(detail.originalImageEvidenceUris);
        }
      }
    }
    if (requiresExactOfficialCover(work.code) && imageEvidence.isEmpty) {
      final matching = await _findExactCoverDetails(
        primary,
        requests,
        cancellationToken,
      );
      imageEvidence.addAll(matching?.originalImageEvidenceUris ?? const []);
    }
    return primary.copyWith(
      durationMinutes: runtime?.durationMinutes,
      originalImageEvidenceUris: imageEvidence.toList(growable: false),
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

  Future<Map<String, _ExistingWorkState>> _indexExistingWorks(
    List<Map<String, Object?>> rows,
  ) async {
    final result = <String, _ExistingWorkState>{};
    // Limit outstanding filesystem calls even for a large collection.
    const batchSize = 8;
    for (var offset = 0; offset < rows.length; offset += batchSize) {
      await Future.wait(
        rows.skip(offset).take(batchSize).map((row) async {
          final rawCode = row['code']?.toString().trim() ?? '';
          if (rawCode.isEmpty) return;
          final canonicalCode =
              scrapeWorkCanonicalStorageCode(rawCode) ?? rawCode;
          result[_workCodeKey(canonicalCode)] = _ExistingWorkState(
            needsScrape: await _existingWorkNeedsScrape(row),
            hasDuration: _hasStoredValue(row['duration_minutes']),
          );
        }),
      );
    }
    return result;
  }

  Future<bool> _existingWorkNeedsScrape(Map<String, Object?> row) async {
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
      if (value.isEmpty || !await File(value).exists()) return true;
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

  bool _checksJapaneseCategories(
    String code,
    ScrapeSourceId source,
    List<ScrapeWorkCategory> selectedCategories,
  ) =>
      selectedCategories.isNotEmpty &&
      ScrapeWorksGroup.japanese.sources.contains(source) &&
      fc2ProductId(code) == null;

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

final class _ExistingWorkState {
  const _ExistingWorkState({
    required this.needsScrape,
    required this.hasDuration,
  });

  final bool needsScrape;
  final bool hasDuration;
}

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
  }) : imageFailures = Set.unmodifiable(imageFailures),
       metadata = Map.unmodifiable(metadata);

  final String code;
  final _CanonicalWorkStatus status;
  final WorksScrapeFailure? failure;
  final String? reason;
  final bool review;
  final Map<String, Object?> metadata;
  final Set<WorkImageVariant> imageFailures;
  final bool imageMissingFromSource;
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
