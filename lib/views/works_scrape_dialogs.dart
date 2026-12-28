part of 'works_view.dart';

class _ScrapeProgressDialog extends StatelessWidget {
  const _ScrapeProgressDialog({
    required this.progress,
    required this.actressName,
    required this.onCancel,
  });

  final ValueListenable<WorksScrapeProgress?> progress;
  final String actressName;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final padding = _scrapeProgressDialogPadding(context);
    final viewportSize = MediaQuery.sizeOf(context);
    final dialogWidth = (viewportSize.width - padding * 2)
        .clamp(240.0, 640.0)
        .toDouble();
    final contentWidth = dialogWidth - padding * 2;
    return appAlertDialog(
      context,
      key: const Key('scrape-progress-dialog'),
      insetPadding: EdgeInsets.symmetric(horizontal: padding, vertical: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(_scrapeDialogRadius),
      ),
      titlePadding: EdgeInsets.fromLTRB(padding, 16, padding, 0),
      title: _ScrapeDialogHeading(
        title: l10n.scrapeSyncingTitle,
        subtitle: actressName.trim().isEmpty ? null : actressName.trim(),
        compact: true,
      ),
      contentPadding: EdgeInsets.fromLTRB(padding, 8, padding, 0),
      content: SizedBox(
        width: contentWidth,
        child: _ScrapeDialogViewport(
          shrinkWrap: true,
          child: ValueListenableBuilder<WorksScrapeProgress?>(
            valueListenable: progress,
            builder: (context, value, child) {
              return _ScrapeProgressContent(value: value);
            },
          ),
        ),
      ),
      actionsPadding: EdgeInsets.fromLTRB(padding, 4, padding, 8),
      actions: [TextButton(onPressed: onCancel, child: Text(l10n.stopScrape))],
    );
  }
}

class _ScrapeProgressContent extends StatelessWidget {
  const _ScrapeProgressContent({required this.value});

  final WorksScrapeProgress? value;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final phase = value?.phase ?? WorksScrapePhase.collectingSources;
    final sourceProgress =
        value?.sourceProgress ??
        const <ScrapeSourceId, WorksScrapeSourceProgress>{};
    final detailsSource = value?.detailsSource;
    final inferredWorkSources = sourceProgress.keys
        .where((source) => source != detailsSource)
        .toList(growable: false);
    final worksSources = value?.worksSources.isNotEmpty == true
        ? value!.worksSources
        : inferredWorkSources.isNotEmpty
        ? inferredWorkSources
        : value?.source != null && value!.source != detailsSource
        ? [value!.source!]
        : const <ScrapeSourceId>[];
    final workCode = value?.workCode?.trim();

    final detailsBody = detailsSource == null
        ? _ScrapeEmptyState(text: l10n.scrapeStatusWaiting)
        : _ScrapeSourceRow(
            label: _scrapeSourceLabel(l10n, detailsSource),
            status: _scrapeDetailsProgressStatus(
              l10n,
              value,
              detailsSource,
              sourceProgress[detailsSource],
            ),
            compact: true,
          );

    final worksBody = Column(
      key: const Key('scrape-progress-sources'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (worksSources.isEmpty)
          _ScrapeEmptyState(text: l10n.scrapeStatusWaiting)
        else
          for (final source in worksSources)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _ScrapeSourceProgressRow(
                source: source,
                value: value,
                progress: sourceProgress[source],
                isActive: value?.source == source,
              ),
            ),
        _ScrapeSummary(
          key: const Key('scrape-progress-summary'),
          saved: value?.saved ?? 0,
          excluded: value?.excluded ?? 0,
          failed: value?.failed ?? 0,
          compact: true,
        ),
      ],
    );

    final downloadActive = phase == WorksScrapePhase.downloadingImages;
    final downloadComplete =
        phase.index > WorksScrapePhase.downloadingImages.index;
    final downloadBody = _ScrapeSourceRow(
      label: l10n.scrapeImagesLabel,
      status: downloadActive
          ? l10n.scrapeStatusSyncing
          : downloadComplete
          ? l10n.scrapeStatusCompleted
          : l10n.scrapeStatusWaiting,
      detail: downloadActive && workCode != null && workCode.isNotEmpty
          ? l10n.scrapeCurrentWork(workCode)
          : null,
      detailKey: downloadActive
          ? const Key('scrape-progress-current-work')
          : null,
      indeterminateProgress: downloadActive,
      progressIndicatorKey: downloadActive
          ? const Key('scrape-progress-download-circular')
          : null,
      reserveProgressIndicator: true,
      reserveDetailSlot: true,
      compact: true,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _ScrapeSection(
          title: l10n.scrapeDetailsSection,
          compact: true,
          child: detailsBody,
        ),
        _ScrapeSection(
          title: l10n.scrapeWorksSection,
          compact: true,
          child: worksBody,
        ),
        _ScrapeSection(
          title: l10n.scrapeDownloadSection,
          compact: true,
          child: downloadBody,
        ),
      ],
    );
  }
}

class _ScrapeResultDialog extends StatelessWidget {
  const _ScrapeResultDialog({required this.notice, this.result});

  final String? notice;
  final WorksScrapeResult? result;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final padding = _scrapeDialogPadding(context);
    final currentResult = result;
    final detailsSource = currentResult == null
        ? null
        : _resultDetailsSource(currentResult);
    final worksSources = currentResult == null
        ? const <ScrapeSourceId>[]
        : _resultWorksSources(currentResult, detailsSource);

    final body = <Widget>[
      if (notice != null && notice!.trim().isNotEmpty)
        Text(
          notice!,
          key: const Key('scrape-result-message'),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      if (currentResult != null) ...[
        _ScrapeSection(
          title: l10n.scrapeDetailsSection,
          child: detailsSource == null
              ? _ScrapeEmptyState(text: l10n.scrapeStatusUnavailable)
              : _ScrapeResultDetailsBody(
                  source: detailsSource,
                  result: currentResult,
                ),
        ),
        _ScrapeSection(
          title: l10n.scrapeWorksSection,
          titleKey: const Key('scrape-source-results-title'),
          child: _ScrapeResultWorksBody(
            sources: worksSources,
            result: currentResult,
          ),
        ),
        _ScrapeSection(
          title: l10n.scrapeDownloadSection,
          child: _ScrapeResultDownloadBody(result: currentResult),
        ),
      ],
    ];
    if (body.isEmpty) {
      body.add(
        Text(l10n.scrapeFailed, key: const Key('scrape-result-message')),
      );
    }

    return appAlertDialog(
      context,
      key: const Key('scrape-result-dialog'),
      insetPadding: EdgeInsets.symmetric(horizontal: padding, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(_scrapeDialogRadius),
      ),
      titlePadding: EdgeInsets.fromLTRB(padding, 24, padding, 0),
      title: _ScrapeDialogHeading(
        title: _scrapeResultTitle(l10n, currentResult),
      ),
      contentPadding: EdgeInsets.fromLTRB(padding, 16, padding, 0),
      content: _ScrapeDialogViewport(
        key: const Key('scrape-result-scroll'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: body,
        ),
      ),
      actionsPadding: EdgeInsets.fromLTRB(padding, 8, padding, 16),
      actions: [
        FilledButton(
          key: const Key('scrape-result-done'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.done),
        ),
      ],
    );
  }
}

class _ScrapeResultDetailsBody extends StatelessWidget {
  const _ScrapeResultDetailsBody({required this.source, required this.result});

  final ScrapeSourceId source;
  final WorksScrapeResult result;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sourceResult = result.sourceResults[source];
    final imageNotice = switch (result.actressImageStatus) {
      ActressImageSyncStatus.unavailable => l10n.scrapeAvatarUnavailable,
      ActressImageSyncStatus.downloadFailed ||
      ActressImageSyncStatus.databaseFailed => l10n.scrapeAvatarFailed,
      ActressImageSyncStatus.notRequested ||
      ActressImageSyncStatus.kept ||
      ActressImageSyncStatus.replaced => null,
    };
    return _ScrapeSourceRow(
      label: _scrapeSourceLabel(l10n, source),
      status: sourceResult == null
          ? result.cancelled
                ? l10n.scrapeStatusCancelled
                : l10n.scrapeStatusUnavailable
          : _scrapeSourceStateLabel(
              l10n,
              sourceResult.state,
              isDetailsSource: true,
            ),
      detail: imageNotice,
    );
  }
}

class _ScrapeResultWorksBody extends StatelessWidget {
  const _ScrapeResultWorksBody({required this.sources, required this.result});

  final List<ScrapeSourceId> sources;
  final WorksScrapeResult result;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rows = <Widget>[];
    for (final source in sources) {
      final sourceResult = result.sourceResults[source];
      rows.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _ScrapeSourceRow(
            label: _scrapeSourceLabel(l10n, source),
            status: sourceResult == null
                ? result.cancelled
                      ? l10n.scrapeStatusCancelled
                      : l10n.scrapeStatusUnavailable
                : _scrapeSourceStateLabel(l10n, sourceResult.state),
            detail: sourceResult?.error?.toString(),
          ),
        ),
      );
    }
    if (rows.isEmpty) {
      rows.add(_ScrapeEmptyState(text: l10n.scrapeStatusUnavailable));
    }
    rows.add(
      _ScrapeSummary(
        saved: result.saved,
        excluded: result.excluded,
        failed: result.failed,
      ),
    );
    if (result.failedWorks.isNotEmpty) {
      rows.add(const SizedBox(height: 16));
      rows.add(
        Text(
          l10n.scrapeFailedWorksTitle(result.failedWorks.length),
          style: Theme.of(context).textTheme.titleSmall,
        ),
      );
      rows.add(const SizedBox(height: 8));
      rows.add(
        _ScrapeFailureList(
          children: [
            for (final failure in result.failedWorks)
              _ScrapeFailureRow(
                code: failure.code,
                reason: _scrapeFailureReasonLabel(l10n, failure.reason),
                error: failure.error,
              ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }
}

class _ScrapeResultDownloadBody extends StatelessWidget {
  const _ScrapeResultDownloadBody({required this.result});

  final WorksScrapeResult result;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final failures = result.imageFailures;
    final status = result.cancelled
        ? l10n.scrapeStatusCancelled
        : failures.isEmpty
        ? l10n.scrapeStatusCompleted
        : l10n.scrapeStatusPartial;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ScrapeSourceRow(
          label: l10n.scrapeImagesLabel,
          status: status,
          detail: failures.isEmpty
              ? null
              : l10n.scrapeImageFailuresTitle(failures.length),
        ),
        if (failures.isNotEmpty) ...[
          const SizedBox(height: 16),
          _ScrapeFailureList(
            children: [
              for (final failure in failures)
                _ScrapeFailureRow(
                  code: failure.code,
                  reason: failure.missingFromSource
                      ? l10n.catalogCoverMissing
                      : _scrapeImageFailureLabel(l10n, failure.variants),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _ScrapeDialogHeading extends StatelessWidget {
  const _ScrapeDialogHeading({
    required this.title,
    this.subtitle,
    this.compact = false,
  });

  final String title;
  final String? subtitle;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        if (subtitle != null && subtitle!.trim().isNotEmpty) ...[
          SizedBox(height: compact ? 2 : 4),
          Text(
            subtitle!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

class _ScrapeDialogViewport extends StatelessWidget {
  const _ScrapeDialogViewport({
    required this.child,
    this.shrinkWrap = false,
    super.key,
  });

  final Widget child;
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) {
    final scrollable = SingleChildScrollView(child: child);
    if (shrinkWrap) {
      return scrollable;
    }
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: 640,
        maxHeight: MediaQuery.sizeOf(context).height * 0.68,
      ),
      child: scrollable,
    );
  }
}

class _ScrapeSection extends StatelessWidget {
  const _ScrapeSection({
    required this.title,
    required this.child,
    this.titleKey,
    this.compact = false,
  });

  final String title;
  final Widget child;
  final Key? titleKey;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final tokens = AppLayoutPolicy.resolve(
      BoxConstraints.tightFor(width: width),
    );
    final sectionGap = compact ? 8.0 : tokens.sectionGap;
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(top: sectionGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Divider(
            height: sectionGap,
            color: theme.colorScheme.outline.withValues(alpha: 0.35),
          ),
          Text(
            title,
            key: titleKey,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: compact ? 6 : 10),
          child,
        ],
      ),
    );
  }
}

class _ScrapeSourceProgressRow extends StatelessWidget {
  const _ScrapeSourceProgressRow({
    required this.source,
    required this.value,
    required this.progress,
    required this.isActive,
  });

  final ScrapeSourceId source;
  final WorksScrapeProgress? value;
  final WorksScrapeSourceProgress? progress;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final total = progress?.total ?? 0;
    final current = _scrapeSafeProgressCurrent(progress?.current ?? 0, total);
    final hasKnownTotal = progress?.hasKnownTotal ?? false;
    final hasCount = hasKnownTotal && total > 0;
    final indeterminate = isActive && !hasKnownTotal;
    return _ScrapeSourceRow(
      label: _scrapeSourceLabel(l10n, source),
      status: _scrapeWorkProgressStatus(l10n, value, progress, isActive),
      count: hasCount ? '$current / $total' : null,
      countKey: isActive && hasCount
          ? const Key('scrape-progress-count')
          : null,
      progressValue: hasCount
          ? _scrapeProgressValue(progress?.current ?? 0, total)
          : null,
      indeterminateProgress: indeterminate,
      progressIndicatorKey: isActive
          ? const Key('scrape-progress-circular')
          : null,
      reserveProgressIndicator: true,
      reserveCountSlot: true,
      compact: true,
    );
  }
}

class _ScrapeSourceRow extends StatelessWidget {
  const _ScrapeSourceRow({
    required this.label,
    required this.status,
    this.count,
    this.countKey,
    this.detail,
    this.detailKey,
    this.progressValue,
    this.indeterminateProgress = false,
    this.progressIndicatorKey,
    this.reserveProgressIndicator = false,
    this.reserveCountSlot = false,
    this.reserveDetailSlot = false,
    this.compact = false,
  });

  final String label;
  final String status;
  final String? count;
  final Key? countKey;
  final String? detail;
  final Key? detailKey;
  final double? progressValue;
  final bool indeterminateProgress;
  final Key? progressIndicatorKey;
  final bool reserveProgressIndicator;
  final bool reserveCountSlot;
  final bool reserveDetailSlot;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasProgressIndicator = progressValue != null || indeterminateProgress;
    final showProgressIndicator =
        hasProgressIndicator || reserveProgressIndicator;
    final showCountSlot = count != null || reserveCountSlot;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: compact ? 24 : 28,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  alignment: Alignment.centerRight,
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        status,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium,
                      ),
                      if (showProgressIndicator) ...[
                        SizedBox(width: compact ? 6 : 8),
                        SizedBox(
                          width: compact ? 18 : 20,
                          height: compact ? 18 : 20,
                          child: hasProgressIndicator
                              ? CircularProgressIndicator(
                                  key: progressIndicatorKey,
                                  value: progressValue,
                                  strokeWidth: 2.5,
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                      if (showCountSlot) ...[
                        SizedBox(width: compact ? 6 : 8),
                        SizedBox(
                          width: compact ? 64 : 72,
                          height: compact ? 22 : 24,
                          child: count == null
                              ? const SizedBox.shrink()
                              : Align(
                                  alignment: Alignment.centerRight,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerRight,
                                    child: Text(
                                      count!,
                                      key: countKey,
                                      maxLines: 1,
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ),
                                ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        if (reserveDetailSlot)
          SizedBox(
            height: compact ? 22 : 24,
            child: detail != null && detail!.trim().isNotEmpty
                ? Text(
                    detail!,
                    key: detailKey,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  )
                : const SizedBox.shrink(),
          )
        else if (detail != null && detail!.trim().isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            detail!,
            key: detailKey,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

class _ScrapeSummary extends StatelessWidget {
  const _ScrapeSummary({
    required this.saved,
    required this.excluded,
    required this.failed,
    this.compact = false,
    super.key,
  });

  final int saved;
  final int excluded;
  final int failed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final summary =
        '${l10n.scrapeSavedCount} $saved '
        '${l10n.scrapeExcludedCount} $excluded '
        '${l10n.scrapeFailedCount} $failed';
    return SizedBox(
      height: compact ? 24 : 28,
      child: FittedBox(
        alignment: Alignment.centerLeft,
        fit: BoxFit.scaleDown,
        child: Text(summary, maxLines: 1),
      ),
    );
  }
}

class _ScrapeEmptyState extends StatelessWidget {
  const _ScrapeEmptyState({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(text, style: Theme.of(context).textTheme.bodySmall);
  }
}

class _ScrapeFailureList extends StatelessWidget {
  const _ScrapeFailureList({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var index = 0; index < children.length; index++) ...[
          if (index > 0) const SizedBox(height: 8),
          children[index],
        ],
      ],
    );
  }
}

class _ScrapeFailureRow extends StatelessWidget {
  const _ScrapeFailureRow({
    required this.code,
    required this.reason,
    this.error,
  });

  final String code;
  final String reason;
  final Object? error;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(code, style: theme.textTheme.bodyMedium),
        Text(
          reason,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        if (error != null)
          Text(
            error.toString(),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}

const _scrapeDialogRadius = AppShapeTokens.dialogRadius;

double _scrapeDialogPadding(BuildContext context) {
  final width = MediaQuery.sizeOf(context).width;
  final tokens = AppLayoutPolicy.resolve(BoxConstraints.tightFor(width: width));
  return tokens.isCompact ? 20 : 24;
}

double _scrapeProgressDialogPadding(BuildContext context) {
  final width = MediaQuery.sizeOf(context).width;
  final tokens = AppLayoutPolicy.resolve(BoxConstraints.tightFor(width: width));
  return tokens.isCompact ? 16 : 20;
}

int _scrapeSafeProgressCurrent(int current, int total) {
  final nonNegative = current < 0 ? 0 : current;
  if (total <= 0) {
    return nonNegative;
  }
  return nonNegative.clamp(0, total).toInt();
}

double _scrapeProgressValue(int current, int total) {
  if (total <= 0) {
    return 0;
  }
  return _scrapeSafeProgressCurrent(current, total) / total;
}

String _scrapeResultTitle(AppLocalizations l10n, WorksScrapeResult? result) {
  if (result == null) {
    return l10n.scrapeSyncFailed;
  }
  if (result.cancelled) {
    return l10n.scrapeSyncStopped;
  }
  final hasWorkFailure = result.failed > 0;
  final hasSourceFailure = result.sourceResults.values.any(
    (source) =>
        source.state != ScrapeSourceRunState.success &&
        source.state != ScrapeSourceRunState.zeroResults,
  );
  if ((hasWorkFailure || hasSourceFailure) &&
      result.saved == 0 &&
      result.excluded == 0) {
    return l10n.scrapeSyncFailed;
  }
  final hasPartialState =
      result.partialSuccess ||
      result.imageFailures.isNotEmpty ||
      hasSourceFailure;
  return hasPartialState ? l10n.scrapeSyncPartial : l10n.scrapeSyncCompleted;
}

ScrapeSourceId? _resultDetailsSource(WorksScrapeResult result) {
  if (result.detailsSource != null) {
    return result.detailsSource;
  }
  if (result.sourceResults.containsKey(ScrapeSourceId.avwiki) &&
      !result.worksSources.contains(ScrapeSourceId.avwiki)) {
    return ScrapeSourceId.avwiki;
  }
  if (result.sourceResults.containsKey(ScrapeSourceId.avbase) &&
      !result.worksSources.contains(ScrapeSourceId.avbase)) {
    return ScrapeSourceId.avbase;
  }
  return null;
}

List<ScrapeSourceId> _resultWorksSources(
  WorksScrapeResult result,
  ScrapeSourceId? detailsSource,
) {
  if (result.worksSources.isNotEmpty) {
    return result.worksSources;
  }
  return result.sourceResults.keys
      .where((source) => source != detailsSource)
      .toList(growable: false);
}

String _scrapeDetailsProgressStatus(
  AppLocalizations l10n,
  WorksScrapeProgress? value,
  ScrapeSourceId source,
  WorksScrapeSourceProgress? progress,
) {
  if (value == null ||
      value.phase.index < WorksScrapePhase.syncingActress.index) {
    return l10n.scrapeStatusWaiting;
  }
  if (value.phase == WorksScrapePhase.syncingActress &&
      (value.source == source ||
          progress?.phase == WorksScrapePhase.syncingActress)) {
    return l10n.scrapeStatusSyncing;
  }
  if (value.phase.index > WorksScrapePhase.syncingActress.index) {
    return l10n.scrapeStatusCompleted;
  }
  return l10n.scrapeStatusWaiting;
}

String _scrapeWorkProgressStatus(
  AppLocalizations l10n,
  WorksScrapeProgress? value,
  WorksScrapeSourceProgress? progress,
  bool isActive,
) {
  if (value == null || progress == null) {
    return l10n.scrapeStatusWaiting;
  }
  if (value.phase == WorksScrapePhase.completed) {
    return l10n.scrapeStatusCompleted;
  }
  if (isActive) {
    return l10n.scrapeStatusSyncing;
  }
  if (value.phase.index > progress.phase.index) {
    return l10n.scrapeStatusCompleted;
  }
  return _scrapePhaseLabel(l10n, progress.phase);
}

String _scrapeSourceStateLabel(
  AppLocalizations l10n,
  ScrapeSourceRunState state, {
  bool isDetailsSource = false,
}) {
  return switch (state) {
    ScrapeSourceRunState.success => l10n.scrapeStatusCompleted,
    ScrapeSourceRunState.zeroResults =>
      isDetailsSource
          ? l10n.scrapeStatusCompleted
          : l10n.scrapeStatusNoNewWorks,
    ScrapeSourceRunState.partial => l10n.scrapeStatusPartial,
    ScrapeSourceRunState.unavailable => l10n.scrapeStatusUnavailable,
    ScrapeSourceRunState.failed => l10n.scrapeStatusFailed,
    ScrapeSourceRunState.cancelled => l10n.scrapeStatusCancelled,
    ScrapeSourceRunState.verificationRequired =>
      l10n.scrapeSourceVerificationRequired,
    ScrapeSourceRunState.blocked => l10n.scrapeStatusBlocked,
    ScrapeSourceRunState.rateLimited => l10n.scrapeStatusRateLimited,
    ScrapeSourceRunState.timedOut => l10n.scrapeStatusTimedOut,
  };
}

String _scrapePhaseLabel(AppLocalizations l10n, WorksScrapePhase phase) {
  return switch (phase) {
    WorksScrapePhase.collectingSources => l10n.scrapePhaseCollecting,
    WorksScrapePhase.syncingActress => l10n.scrapePhaseSyncingActress,
    WorksScrapePhase.fetchingDetails => l10n.scrapePhaseFetchingDetails,
    WorksScrapePhase.resolvingWorks => l10n.scrapePhaseResolvingWorks,
    WorksScrapePhase.savingWorks => l10n.scrapePhaseSavingWorks,
    WorksScrapePhase.downloadingImages => l10n.scrapePhaseSavingWorks,
    WorksScrapePhase.completed => l10n.scrapePhaseCompleted,
  };
}

String _scrapeSourceLabel(AppLocalizations l10n, ScrapeSourceId source) {
  return switch (source) {
    ScrapeSourceId.javbus => l10n.scrapeSourceJavBus,
    ScrapeSourceId.avbase => l10n.scrapeSourceAvBase,
    ScrapeSourceId.avwiki => l10n.scrapeSourceAvWiki,
    ScrapeSourceId.fc2db ||
    ScrapeSourceId.fc2cmadb ||
    ScrapeSourceId.perverzija ||
    ScrapeSourceId.adultEmbed ||
    ScrapeSourceId.stashdb => source.catalogLabel!,
  };
}

String _scrapeFailureReasonLabel(
  AppLocalizations l10n,
  WorksScrapeFailureReason reason,
) {
  return switch (reason) {
    WorksScrapeFailureReason.detailsUnavailable =>
      l10n.scrapeFailureDetailsUnavailable,
    WorksScrapeFailureReason.detailCodeMismatch =>
      l10n.scrapeFailureDetailCodeMismatch,
    WorksScrapeFailureReason.invalidCode => l10n.scrapeFailureInvalidCode,
    WorksScrapeFailureReason.databaseSaveFailed =>
      l10n.scrapeFailureDatabaseSave,
  };
}

String _scrapeImageFailureLabel(
  AppLocalizations l10n,
  List<WorkImageVariant> variants,
) {
  final hasCard = variants.contains(WorkImageVariant.card);
  final hasDetail = variants.contains(WorkImageVariant.detail);
  if (hasCard && hasDetail) {
    return l10n.scrapeImageFailureBoth;
  }
  if (hasCard) {
    return l10n.scrapeImageFailureCard;
  }
  return l10n.scrapeImageFailureDetail;
}
