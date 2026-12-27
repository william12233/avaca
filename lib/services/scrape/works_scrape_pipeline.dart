part of '../works_scrape_service.dart';

extension _WorksScrapePipeline on WorksScrapeService {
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

  Future<({List<_SourcePipelineOutcome> sources, Object? verificationError})>
  _runConditionalWorkPipelines({
    required List<ScrapeSourceId> requestedWorkIds,
    required Map<ScrapeSourceId, _CollectedSource> collectedById,
    required List<String> retryWorkCodes,
    required List<ScrapeWorkCategory> selectedCategories,
    required ScrapeClassificationContext classificationContext,
    required Map<String, _ExistingWorkState> existingWorkStates,
    required Set<String> settledCodes,
    Set<String> knownCodeKeys = const {},
    required Future<_SourceCollectionOutcome> Function(ScrapeSourceId)
    ensureCollection,
    required WorksScrapeCancellationToken? cancellationToken,
    void Function(WorksScrapeProgress progress)? onProgress,
    required _WorkRequests requests,
    required Future<void> Function(
      _ResolvedWorkGroup work,
      bool evidenceUnavailable,
      Set<ScrapeSourceId> categoryAttempts,
    )
    onResolved,
  }) async {
    final collected = await Future.wait(requestedWorkIds.map(ensureCollection));
    final selection = _selectGlobalWorkCandidates(
      requestedWorkIds: requestedWorkIds,
      collectedById: collectedById,
      retryWorkCodes: retryWorkCodes,
    );
    _rawDiscovered = selection.rawDiscovered;
    _duplicateCount = selection.duplicateCount;
    _uniqueTotal = selection.uniqueCount;
    final retryKeys = retryWorkCodes
        .map(WorksScrapeService._workCodeKey)
        .toSet();
    final groups = <_GlobalWorkGroup>[];
    for (final group in selection.groups) {
      final code = _workGroupCodeKey(group);
      if (settledCodes.contains(code)) continue;
      // Tracking check: already-linked or dismissed works are done. No
      // detail fetch, no category re-check, no image work.
      if (code != null && knownCodeKeys.contains(code)) {
        _skippedExistingCount++;
        continue;
      }
      if (group.storageCode.isNotEmpty) {
        final primary = group.candidates.first;
        _observer?.onWorkDiscovered(
          canonicalCode: group.storageCode,
          rawCode: primary.summary.rawCode ?? primary.summary.code,
          source: primary.source.id,
        );
      }
      if (code != null &&
          existingWorkStates[code]?.needsScrape == false &&
          !_checksJapaneseCategories(
            group.storageCode,
            group.candidates.first.source.id,
            selectedCategories,
          ) &&
          !retryKeys.contains(code)) {
        _skippedExistingCount++;
      } else {
        groups.add(group);
      }
    }
    _detailTotal = groups.length;
    final sourceTotals = <ScrapeSourceId, int>{};
    final sourceCompleted = <ScrapeSourceId, int>{};
    for (final group in groups) {
      sourceTotals.update(
        group.candidates.first.source.id,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }
    final optionalSources = categoryEvidenceSources
        .where((id) => !requestedWorkIds.contains(id))
        .toList();
    final sourceResults = {
      for (final (index, id) in requestedWorkIds.indexed)
        id: collected[index].result,
    };
    final verificationRequired = <Object>[];
    for (final outcome in collected) {
      if (outcome.result case ScrapeSourceRunResult(
        state: ScrapeSourceRunState.verificationRequired,
        error: final Object error,
      )) {
        verificationRequired.add(error);
      }
    }
    await Future.wait([
      for (final group in groups)
        () async {
          if (_isCancelled(cancellationToken)) return;
          final pipelines = await _resolveWorkEvidence(
            group: group,
            requestedWorkIds: requestedWorkIds,
            optionalSources: optionalSources,
            sourceTotals: sourceTotals,
            sourceCompleted: sourceCompleted,
            selectedCategories: selectedCategories,
            classificationContext: classificationContext,
            requests: requests,
            cancellationToken: cancellationToken,
            onProgress: onProgress,
          );
          for (final pipeline in pipelines) {
            if (pipeline.optionalCategoryEvidence) continue;
            final result = pipeline.result;
            final previous = sourceResults[pipeline.sourceId];
            if (!result.succeeded && previous?.succeeded == true) {
              sourceResults[pipeline.sourceId] = ScrapeSourceRunResult(
                source: result.source,
                state: result.state,
                discovered: previous!.discovered,
                error: result.error,
              );
            }
          }
          final resolved = _resolveAcrossSources(
            pipelines.expand((item) => item.fetched).toList(),
            pipelines.expand((item) => item.failedCandidates).toList(),
          ).firstOrNull;
          if (resolved?.details.isEmpty ?? true) {
            final requiredSources = pipelines.where(
              (item) => !item.optionalCategoryEvidence,
            );
            for (final source in requiredSources) {
              if (source.result case ScrapeSourceRunResult(
                state: ScrapeSourceRunState.verificationRequired,
                error: final Object error,
              )) {
                verificationRequired.add(error);
                return;
              }
            }
          }
          if (resolved == null) return;
          await onResolved(
            resolved,
            pipelines.any(
              (item) =>
                  item.unavailableCategoryEvidence.contains(group.identityKey),
            ),
            {
              for (final item in pipelines)
                if (item.categoryAttempts.contains(group.identityKey))
                  item.sourceId,
            },
          );
        }(),
    ]);
    await requests.drainPreparations();
    return (
      sources: [
        for (final sourceId in requestedWorkIds)
          _SourcePipelineOutcome(
            sourceId: sourceId,
            collected: collectedById[sourceId],
            result: sourceResults[sourceId]!,
          ),
      ],
      verificationError: verificationRequired.firstOrNull,
    );
  }

  Future<List<_SourcePipelineOutcome>> _resolveWorkEvidence({
    required _GlobalWorkGroup group,
    required List<ScrapeSourceId> requestedWorkIds,
    required List<ScrapeSourceId> optionalSources,
    required Map<ScrapeSourceId, int> sourceTotals,
    required Map<ScrapeSourceId, int> sourceCompleted,
    required List<ScrapeWorkCategory> selectedCategories,
    required ScrapeClassificationContext classificationContext,
    required _WorkRequests requests,
    required WorksScrapeCancellationToken? cancellationToken,
    required void Function(WorksScrapeProgress progress)? onProgress,
  }) async {
    final stages = <_SourcePipelineOutcome>[];
    final details = <ScrapeWorkDetails>[];
    final isFc2 = group.candidates.any(
      (candidate) => candidate.source.id.isFc2,
    );
    final primaryId = group.candidates.first.source.id;

    void record(_SourcePipelineOutcome result) {
      stages.add(result);
      details.addAll(result.fetched.map((work) => work.details));
    }

    bool needsMoreEvidence() {
      if (details.isEmpty) return true;
      if (isFc2) {
        return group.candidates.any(
          (candidate) =>
              candidate.source.id.isFc2 &&
              !details.any((detail) => detail.source == candidate.source.id),
        );
      }
      return _checksJapaneseCategories(
            group.storageCode,
            details.first.source,
            selectedCategories,
          ) &&
          ScrapeCategoryClassifier.shouldCheckOtherSources(
            _categoryDecision(
              selectedCategories: selectedCategories,
              catalogEvidence: group.catalogEvidence,
              details: details,
              context: classificationContext,
            ),
            selectedCategories,
          );
    }

    Future<void> fetchCandidate(
      ScrapeSourceId id,
      List<_WorkCandidate> candidates,
    ) async {
      final primary = id == primaryId;
      if (!primary) _supplementalEvidenceTotal++;
      _notify(
        onProgress,
        _detailCompleted,
        _detailTotal,
        0,
        0,
        0,
        phase: WorksScrapePhase.fetchingDetails,
        source: id,
        workCode: group.storageCode,
        totalKnown: true,
        sourceCurrent: sourceCompleted[id] ?? 0,
        sourceTotal: sourceTotals[id],
      );
      final result = await _fetchWorkCandidate(
        group: group,
        candidates: candidates,
        sourceId: id,
        requests: requests,
        cancellationToken: cancellationToken,
      );
      record(result);
      if (primary) {
        _detailCompleted++;
        sourceCompleted.update(id, (count) => count + 1, ifAbsent: () => 1);
      } else {
        _supplementalEvidenceCompleted++;
      }
      _notify(
        onProgress,
        _detailCompleted,
        _detailTotal,
        0,
        0,
        0,
        phase: WorksScrapePhase.fetchingDetails,
        source: id,
        workCode: group.storageCode,
        sourceCurrent: sourceCompleted[id] ?? 0,
        sourceTotal: sourceTotals[id],
        totalKnown: true,
      );
    }

    Future<void> fetchCategoryEvidence(Iterable<ScrapeSourceId> sourceIds) =>
        _runCategoryEvidence(
          sourceIds: sourceIds,
          unresolved: [group],
          record: record,
          remainingGroups: (groups) => needsMoreEvidence() ? groups : const [],
          requests: requests,
          cancellationToken: cancellationToken,
          onProgress: onProgress,
        );

    final primaryIndex = requestedWorkIds.indexOf(primaryId);
    for (var index = primaryIndex; index < requestedWorkIds.length; index++) {
      if (_isCancelled(cancellationToken) || !needsMoreEvidence()) break;
      final id = requestedWorkIds[index];
      final candidates = group.candidates
          .where((candidate) => candidate.source.id == id)
          .toList();
      if (index == primaryIndex || isFc2) {
        if (candidates.isNotEmpty) await fetchCandidate(id, candidates);
        continue;
      }
      final remaining = requestedWorkIds.skip(index);
      final evidence = {...remaining, ...optionalSources};
      if (selectedCategories.isNotEmpty &&
          details.isNotEmpty &&
          evidence.containsAll(ScrapeCategoryClassifier.catalogSources) &&
          ScrapeCategoryClassifier.catalogSources.every(
            (id) => sources[id] is ScrapeSourceWorkCodeLookup,
          ) &&
          remaining.every(
            (id) =>
                ScrapeWorksGroup.japanese.sources.contains(id) &&
                sources[id] is ScrapeSourceWorkCodeLookup,
          )) {
        await fetchCategoryEvidence(evidence);
        return stages;
      }
      final source = sources[id];
      if (source is ScrapeSourceWorkCodeLookup) {
        record(
          await _runDirectSecondaryEvidence(
            source: source!,
            groups: [group],
            evidenceOnly: {if (details.isNotEmpty) group.identityKey},
            requests: requests,
            cancellationToken: cancellationToken,
            onProgress: onProgress,
          ),
        );
      } else if (candidates.isNotEmpty) {
        await fetchCandidate(id, candidates);
      }
    }
    if (!_isCancelled(cancellationToken) &&
        selectedCategories.isNotEmpty &&
        group.candidates.every(
          (candidate) =>
              ScrapeWorksGroup.japanese.sources.contains(candidate.source.id),
        ) &&
        needsMoreEvidence()) {
      await fetchCategoryEvidence(optionalSources);
    }
    return stages;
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
    required _WorkRequests requests,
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
      return _runDirectSecondaryEvidence(
        source: source,
        groups: groups,
        requests: requests,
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
    required List<_GlobalWorkGroup> groups,
    required _WorkRequests requests,
    required WorksScrapeCancellationToken? cancellationToken,
    void Function(WorksScrapeProgress progress)? onProgress,
    bool optional = false,
    Set<String> evidenceOnly = const {},
  }) async {
    final fetched = <_FetchedWorkDetail>[];
    final unavailable = <String>{};
    final attempted = <String>{};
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
      _supplementalEvidenceTotal++;
      final progressCode = group.storageCode.isEmpty ? code : group.storageCode;
      try {
        if (sourceStop != null || (optionalLookup && verificationUnavailable)) {
          unavailable.add(group.identityKey);
          return;
        }
        attempted.add(group.identityKey);
        _observer?.onWorkAttemptStarted(code: progressCode, source: source.id);
        final details =
            sourceCandidate.source.id == source.id &&
                sourceCandidate.summary.detailUri.scheme == 'https' &&
                !(optionalLookup && source is JavBusScrapeSource)
            ? await requests.fetch(sourceCandidate, optional: optionalLookup)
            : await requests.lookup(source, code, optional: optionalLookup);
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
        if (_sourceStateForError(error) ==
            ScrapeSourceRunState.verificationRequired) {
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
          _notify(
            onProgress,
            _detailCompleted,
            _detailTotal,
            0,
            0,
            0,
            phase: WorksScrapePhase.fetchingDetails,
            source: source.id,
            workCode: progressCode,
            totalKnown: true,
            updateSourceProgress: false,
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

  Future<_SourcePipelineOutcome> _fetchWorkCandidate({
    required _GlobalWorkGroup group,
    required List<_WorkCandidate> candidates,
    required ScrapeSourceId sourceId,
    required _WorkRequests requests,
    required WorksScrapeCancellationToken? cancellationToken,
  }) async {
    final failures = <_FailedWorkCandidate>[];
    _FetchedWorkDetail? fetched;
    Object? sourceError;
    for (final candidate in candidates) {
      if (_isCancelled(cancellationToken)) break;
      final sourceId = candidate.source.id;
      final attemptCode = group.storageCode.isEmpty
          ? candidate.summary.title
          : group.storageCode;
      _observer?.onWorkAttemptStarted(code: attemptCode, source: sourceId);
      try {
        final details = await requests.fetch(candidate);
        if (!_detailsMatchGroup(group, details)) {
          failures.add(
            _FailedWorkCandidate(
              candidate: candidate,
              identityKey: group.identityKey,
              reason: WorksScrapeFailureReason.detailCodeMismatch,
            ),
          );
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
          failures.add(
            _FailedWorkCandidate(
              candidate: candidate,
              identityKey: group.identityKey,
              reason: WorksScrapeFailureReason.invalidCode,
            ),
          );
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
      } on _ScrapeCancelled {
        break;
      } on Object catch (error) {
        final state = _sourceStateForError(error);
        if (state == ScrapeSourceRunState.verificationRequired ||
            state == ScrapeSourceRunState.cancelled ||
            state == ScrapeSourceRunState.blocked ||
            state == ScrapeSourceRunState.rateLimited) {
          sourceError = error;
        }
        failures.add(
          _FailedWorkCandidate(
            candidate: candidate,
            identityKey: group.identityKey,
            reason: WorksScrapeFailureReason.detailsUnavailable,
            error: error,
          ),
        );
        _observer?.onError(
          stage: WorksScrapePhase.fetchingDetails.name,
          code: attemptCode,
          error: error,
        );
      }
    }
    return _SourcePipelineOutcome(
      sourceId: sourceId,
      result: ScrapeSourceRunResult(
        source: sourceId,
        state: sourceError == null
            ? ScrapeSourceRunState.success
            : _sourceStateForError(sourceError),
        error: sourceError,
      ),
      fetched: [?fetched],
      failedCandidates: failures,
    );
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
