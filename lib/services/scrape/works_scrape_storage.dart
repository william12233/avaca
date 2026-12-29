part of '../works_scrape_service.dart';

extension _WorksScrapeStorage on WorksScrapeService {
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
        (options.syncDetails &&
            current != null &&
            !WorksScrapeService._hasActressImage(current));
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

    final missingBirthDate = !WorksScrapeService._hasStoredValue(
      current?['birth_date'],
    );
    final missingHeight = !WorksScrapeService._hasStoredValue(
      current?['height'],
    );
    final missingCup = !WorksScrapeService._hasStoredValue(current?['cup']);
    final missingMeasurements = !WorksScrapeService._hasStoredValue(
      current?['bwh'],
    );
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
      evictFrameFileImage(previous);
    }
  }

  Future<_WorkImageSaveResult> _saveWork({
    required int actressId,
    required ScrapeWorkDetails details,
    required bool missingOnly,
    WorksScrapeCancellationToken? cancellationToken,
    void Function(String code, WorkImageVariant variant)? onImageDownload,
  }) async {
    if (_isCancelled(cancellationToken)) throw const _ScrapeCancelled();
    final existing = await db.getCollectedWork(details.code);
    final currentCard = existing?['card_image_path']?.toString() ?? '';
    final currentDetail = existing?['detail_image_path']?.toString() ?? '';
    final staging = await _createCoverDirectory();
    var kept = const <String>{};
    try {
      final images = staging == null
          ? (
              card: await _keepCurrentImage(currentCard, missingOnly),
              detail: await _keepCurrentImage(currentDetail, missingOnly),
            )
          : await _prepareWorkImages(
              details: details,
              directory: staging.path,
              currentCard: currentCard,
              currentDetail: currentDetail,
              missingOnly: missingOnly,
              cancellationToken: cancellationToken,
              onImageDownload: onImageDownload,
            );
      await db.runManagedImageLifecycle(() async {
        if (_isCancelled(cancellationToken)) throw const _ScrapeCancelled();
        final result = await db.upsertScrapedActressWork(
          actressId: actressId,
          work: details.toWork(
            cardImagePath: images.card.path != currentCard
                ? images.card.path
                : null,
            detailImagePath: images.detail.path != currentDetail
                ? images.detail.path
                : null,
          ),
          missingOnly: missingOnly,
          performerSource: details.performers?.isNotEmpty == true
              ? details.source.storageValue
              : null,
          performers: details.performers,
          provenance: details.provenanceFor(0),
        );
        kept = result.savedImages;
        _retiredCovers.addAll(result.retiredImages);
      });
      return _workImageSaveResult(details, images);
    } finally {
      if (staging != null) await _discardUncommittedCovers(staging, kept);
    }
  }

  bool _sameCoverWork(ScrapeWorkDetails expected, ScrapeWorkDetails candidate) {
    if (WorksScrapeService._workCodeKey(expected.code) !=
        WorksScrapeService._workCodeKey(candidate.rawCode ?? candidate.code)) {
      return false;
    }
    final firstMaker = ScrapeProvenanceSemantics.normalize(
      expected.studio ?? '',
    );
    final secondMaker = ScrapeProvenanceSemantics.normalize(
      candidate.studio ?? '',
    );
    if (firstMaker.isNotEmpty && secondMaker.isNotEmpty) {
      return firstMaker == secondMaker;
    }
    final firstTitle = ScrapeProvenanceSemantics.normalize(expected.title);
    return firstTitle.isNotEmpty &&
        firstTitle == ScrapeProvenanceSemantics.normalize(candidate.title);
  }

  Future<ScrapeWorkDetails?> _findExactCoverDetails(
    ScrapeWorkDetails expected,
    _WorkRequests requests,
    WorksScrapeCancellationToken? token,
  ) async {
    for (final source in sources.values) {
      if (_isCancelled(token)) break;
      if (source is! ScrapeSourceWorkCodeLookup) continue;
      try {
        final detail = await requests.lookup(
          source,
          expected.code,
          optional: true,
        );
        if (detail != null &&
            _sameCoverWork(expected, detail) &&
            officialCoverPair(
                  expected.code,
                  detail.originalImageEvidenceUris,
                ) !=
                null) {
          return detail;
        }
      } on Exception {
        // Optional cover evidence can come from the next configured source.
      }
    }
    return null;
  }

  Future<Set<WorkImageVariant>> _repairWorkImages({
    required int actressId,
    required String code,
    required Set<WorkImageVariant> variants,
    required WorksScrapeCancellationToken cancellationToken,
  }) async {
    final collected = await db.getCollectedWork(code);
    if (collected == null || cancellationToken.shouldStop) return variants;
    final workId = collected['id']! as int;
    final currentPaths = {
      WorkImageVariant.card: collected['card_image_path']?.toString() ?? '',
      WorkImageVariant.detail: collected['detail_image_path']?.toString() ?? '',
    };
    final missing = <WorkImageVariant>{};
    for (final variant in variants) {
      if (!await File(currentPaths[variant]!).exists()) missing.add(variant);
    }
    if (missing.isEmpty || cancellationToken.shouldStop) return missing;
    final work = await db.getWorkById(workId);
    if (work == null) return missing;
    final provenance = (work['field_provenance'] as List<Object?>? ?? const [])
        .whereType<Map<String, Object?>>();
    final recordedSources = provenance
        .map((field) => ScrapeSourceId.fromStorage(field['source']?.toString()))
        .whereType<ScrapeSourceId>();
    final sourceId = recordedSources.firstOrNull ?? sources.keys.firstOrNull;
    if (sourceId == null) return missing;
    final expected = ScrapeWorkDetails(
      source: sourceId,
      code: code,
      title: work['title']?.toString() ?? '',
      studio: work['studio']?.toString(),
      publisher: work['publisher']?.toString(),
    );
    final requests = _WorkRequests(
      delay: javBusDetailDelay,
      isStopped: () => cancellationToken.shouldStop,
    );
    final isFc2 = fc2ProductId(code) != null;
    ScrapeWorkDetails? details = isFc2
        ? await _withFc2CoverCandidates(expected)
        : null;
    final checked = <(ScrapeSourceId, Uri)>{};
    for (final field in isFc2 ? const <Map<String, Object?>>[] : provenance) {
      if (cancellationToken.shouldStop) return missing;
      final source =
          sources[ScrapeSourceId.fromStorage(field['source']?.toString())];
      final uri = Uri.tryParse(field['source_uri']?.toString() ?? '');
      if (source == null ||
          uri == null ||
          uri.scheme != 'https' ||
          !checked.add((source.id, uri))) {
        continue;
      }
      try {
        final candidate = await requests.fetch(
          _WorkCandidate(
            source: source,
            summary: ScrapeWorkSummary(
              source: source.id,
              code: code,
              detailUri: uri,
              title: expected.title,
            ),
          ),
          optional: true,
        );
        if (_sameCoverWork(expected, candidate) &&
            (candidate.source.usesConfirmedPerformer ||
                officialCoverPair(code, candidate.originalImageEvidenceUris) !=
                    null)) {
          details = candidate;
          break;
        }
      } on Exception {
        // Continue from other recorded work pages.
      }
    }
    details ??= await _findExactCoverDetails(
      expected,
      requests,
      cancellationToken,
    );
    if (cancellationToken.shouldStop) return missing;
    final selected = details ?? expected;
    final resolved = _withScrapeCode(
      selected,
      code,
      fallbackTitle: expected.title,
      fallbackReleaseDate: null,
    );
    final staging = await _createCoverDirectory();
    if (staging == null) return missing;
    var kept = const <String>{};
    try {
      final catalogImage =
          _usesCatalogWorkImages(resolved) && imageUriDownloader == null
          ? await _imageSemaphore.withPermit(
              () => bestCatalogImage(
                resolved.imageUris.where(
                  (uri) => _acceptsCatalogCover(resolved, uri),
                ),
                isCancelled: () => cancellationToken.shouldStop,
              ),
            )
          : null;
      final downloaded = <WorkImageVariant, _WorkImageResult>{};
      await Future.wait(
        missing.map((variant) async {
          downloaded[variant] = await _downloadWorkImage(
            details: resolved,
            variant: variant,
            targetPath: path.join(
              staging.path,
              workImageDownloader.fileNameFor(code: code, variant: variant),
            ),
            currentPath: currentPaths[variant]!,
            missingOnly: true,
            catalogImage: catalogImage,
            cancellationToken: cancellationToken,
          );
        }),
      );
      if (cancellationToken.shouldStop) return missing;
      String? newPath(WorkImageVariant variant) {
        final result = downloaded[variant];
        return result == null ||
                result.failed ||
                result.path == currentPaths[variant]
            ? null
            : result.path;
      }

      kept = await db.fillMissingWorkImages(
        actressId: actressId,
        workId: workId,
        cardImagePath: newPath(WorkImageVariant.card),
        detailImagePath: newPath(WorkImageVariant.detail),
      );
      final updated = await db.getCollectedWork(code);
      for (final variant in missing.toList()) {
        final field = variant == WorkImageVariant.card
            ? 'card_image_path'
            : 'detail_image_path';
        if (await File(updated?[field]?.toString() ?? '').exists()) {
          missing.remove(variant);
        }
      }
      return missing;
    } finally {
      await _discardUncommittedCovers(staging, kept);
    }
  }

  Future<void> _discardUncommittedCovers(
    Directory staging,
    Set<String> kept,
  ) async {
    try {
      if (kept.isEmpty) {
        await staging.delete(recursive: true);
      } else {
        await for (final entry in staging.list()) {
          if (!kept.contains(entry.path)) await entry.delete();
        }
      }
    } on FileSystemException {
      // The managed-image scan can identify files left after I/O failure.
    }
  }

  Future<Directory?> _createCoverDirectory() async {
    try {
      final root = await Directory(
        path.join(imageDirectory, 'works'),
      ).create(recursive: true);
      return await root.createTemp('cover-');
    } on FileSystemException {
      return null;
    }
  }

  Future<_WorkImageResult> _keepCurrentImage(
    String currentPath,
    bool missingOnly,
  ) async => _WorkImageResult(
    path: currentPath.isEmpty ? null : currentPath,
    failed:
        !missingOnly ||
        currentPath.isEmpty ||
        !await File(currentPath).exists(),
  );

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

    final existing = await db.runManagedImageLifecycle(() async {
      final workId = await upsert(details.toWork());
      return db.getWorkById(workId);
    });
    final images = await _prepareWorkImages(
      details: details,
      directory: path.join(imageDirectory, 'works'),
      currentCard: existing?['card_image_path']?.toString() ?? '',
      currentDetail: existing?['detail_image_path']?.toString() ?? '',
      missingOnly: missingOnly,
      cancellationToken: cancellationToken,
      onImageDownload: onImageDownload,
    );
    await db.runManagedImageLifecycle(
      () => upsert(
        details.toWork(
          cardImagePath: images.card.path,
          detailImagePath: images.detail.path,
        ),
      ),
    );
    return _workImageSaveResult(details, images);
  }

  Future<({_WorkImageResult card, _WorkImageResult detail})>
  _prepareWorkImages({
    required ScrapeWorkDetails details,
    required String directory,
    required String currentCard,
    required String currentDetail,
    required bool missingOnly,
    required WorksScrapeCancellationToken? cancellationToken,
    required void Function(String, WorkImageVariant)? onImageDownload,
  }) async {
    if (_isCancelled(cancellationToken)) throw const _ScrapeCancelled();
    CatalogImage? catalogImage;
    final needsImages =
        !missingOnly ||
        !File(currentCard).existsSync() ||
        !File(currentDetail).existsSync();
    if (needsImages && _usesCatalogWorkImages(details)) {
      if (!details.source.isFc2) {
        details = await _withFc2CoverCandidates(details);
      }
      if (imageUriDownloader == null) {
        catalogImage = await _imageSemaphore.withPermit(
          () => bestCatalogImage(
            details.imageUris.where(
              (uri) => _acceptsCatalogCover(details, uri),
            ),
            isCancelled: () => _isCancelled(cancellationToken),
          ),
        );
      }
    }
    if (_isCancelled(cancellationToken)) throw const _ScrapeCancelled();
    final imageResults = await Future.wait<_WorkImageResult>([
      _downloadWorkImage(
        details: details,
        variant: WorkImageVariant.card,
        targetPath: path.join(
          directory,
          workImageDownloader.fileNameFor(
            code: details.code,
            variant: WorkImageVariant.card,
          ),
        ),
        currentPath: currentCard,
        missingOnly: missingOnly,
        catalogImage: catalogImage,
        onImageDownload: onImageDownload,
        cancellationToken: cancellationToken,
      ),
      _downloadWorkImage(
        details: details,
        variant: WorkImageVariant.detail,
        targetPath: path.join(
          directory,
          workImageDownloader.fileNameFor(
            code: details.code,
            variant: WorkImageVariant.detail,
          ),
        ),
        currentPath: currentDetail,
        missingOnly: missingOnly,
        catalogImage: catalogImage,
        onImageDownload: onImageDownload,
        cancellationToken: cancellationToken,
      ),
    ]);
    if (_isCancelled(cancellationToken)) {
      throw const _ScrapeCancelled();
    }
    return (card: imageResults[0], detail: imageResults[1]);
  }

  _WorkImageSaveResult _workImageSaveResult(
    ScrapeWorkDetails details,
    ({_WorkImageResult card, _WorkImageResult detail}) images,
  ) => _WorkImageSaveResult(
    missingFromSource:
        (details.source == perverzijaSource && details.imageUris.isEmpty) ||
        ((images.card.failed || images.detail.failed) &&
            (!images.card.failed || images.card.definitiveMiss) &&
            (!images.detail.failed || images.detail.definitiveMiss)),
    failedVariants: {
      if (images.card.failed) WorkImageVariant.card,
      if (images.detail.failed) WorkImageVariant.detail,
    },
  );

  Future<_WorkImageResult> _downloadWorkImage({
    required ScrapeWorkDetails details,
    required WorkImageVariant variant,
    required String targetPath,
    required String currentPath,
    required bool missingOnly,
    required CatalogImage? catalogImage,
    required WorksScrapeCancellationToken? cancellationToken,
    void Function(String code, WorkImageVariant variant)? onImageDownload,
  }) async {
    var replacingSuspectStill = false;
    if (missingOnly &&
        currentPath.isNotEmpty &&
        File(currentPath).existsSync()) {
      // A 16:9 image in a jacket slot is a sample still saved by the old
      // evidence-route bug (jackets are portrait card / ~3:2 detail).
      // Fill-missing re-downloads it; failure keeps the current image.
      replacingSuspectStill =
          !_usesCatalogWorkImages(details) &&
          await _looksLikeSampleStill(currentPath);
      if (!replacingSuspectStill) {
        return _WorkImageResult(path: currentPath);
      }
    }
    if (_usesCatalogWorkImages(details)) {
      final urls = details.imageUris.where(
        (uri) => _acceptsCatalogCover(details, uri),
      );
      final failed =
          urls.isNotEmpty ||
          ((details.source == perverzijaSource ||
                  (!details.source.isFc2 &&
                      fc2ProductId(details.code) != null)) &&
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
          final saved = await _imageSemaphore.withPermit(() {
            if (_isCancelled(cancellationToken)) throw const _ScrapeCancelled();
            return downloader.download(uri: uri, targetPath: targetPath);
          });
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
      await _imageSemaphore.withPermit(() {
        if (_isCancelled(cancellationToken)) throw const _ScrapeCancelled();
        return workImageDownloader.downloadToFile(
          code: details.code,
          studio: details.studio,
          publisher: details.publisher,
          originalImageEvidenceUris: details.originalImageEvidenceUris,
          variant: variant,
          targetPath: targetPath,
        );
      });
      return _WorkImageResult(path: targetPath);
    } on WorkImageDownloadException catch (error) {
      return _WorkImageResult(
        path: currentPath.isEmpty ? null : currentPath,
        failed: !replacingSuspectStill,
        definitiveMiss:
            error.kind == WorkImageDownloadFailureKind.definitiveRouteMiss,
      );
    } catch (_) {
      return _WorkImageResult(
        path: currentPath.isEmpty ? null : currentPath,
        failed: !replacingSuspectStill,
      );
    }
  }

  Future<bool> _looksLikeSampleStill(String currentPath) async {
    final dimensions = await localCatalogImageDimensions(currentPath);
    if (dimensions == null || dimensions.height <= 0) return false;
    return dimensions.width / dimensions.height > 1.65;
  }

  Future<ScrapeWorkDetails> _withFc2CoverCandidates(
    ScrapeWorkDetails details,
  ) async {
    final productId = fc2ProductId(details.code);
    if (productId == null || details.imageUris.any(acceptsFc2Cover)) {
      return details;
    }
    final existingClient = sources.values
        .whereType<Fc2Source>()
        .firstOrNull
        ?.client;
    final client =
        existingClient ??
        Fc2CatalogClient(
          websiteAccess: WebsiteSessionManager.forDatabase(db).forSite,
        );
    try {
      final lookup = await ScrapeHttpQueue.withoutVerification(
        () => client.lookup(productId),
      );
      return details.copyWith(imageUris: lookup.work?.imageUris);
    } finally {
      if (existingClient == null) client.close();
    }
  }

  bool _usesCatalogWorkImages(ScrapeWorkDetails details) =>
      details.source.usesConfirmedPerformer ||
      fc2ProductId(details.code) != null;

  bool _acceptsCatalogCover(ScrapeWorkDetails details, Uri uri) {
    if (details.source.isFc2 || fc2ProductId(details.code) != null) {
      return acceptsFc2Cover(uri);
    }
    return sources[details.source]?.acceptsImageUri(uri) == true &&
        uri.userInfo.isEmpty &&
        (!uri.hasPort || uri.port == 443);
  }
}

final class _WorkImageResult {
  const _WorkImageResult({
    this.path,
    this.failed = false,
    this.definitiveMiss = false,
  });

  final String? path;
  final bool failed;

  /// Every approved cover route definitively missed: the source has no
  /// jacket image for this work, as opposed to a transient download error.
  final bool definitiveMiss;
}

final class _WorkImageSaveResult {
  const _WorkImageSaveResult({
    required this.failedVariants,
    required this.missingFromSource,
  });

  final Set<WorkImageVariant> failedVariants;
  final bool missingFromSource;
}
