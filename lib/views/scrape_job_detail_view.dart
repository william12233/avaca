import 'dart:async';

import 'package:flutter/material.dart';

import '../components/adaptive_page_layout.dart';
import '../components/aligned_app_bar_back_button.dart';
import '../components/app_glass_components.dart';
import '../components/app_scaffold.dart';
import '../components/app_snackbar.dart';
import '../components/javbus_verification_dialog.dart';
import '../core/app_motion.dart';
import '../core/database.dart';
import '../core/layout.dart';
import '../core/shapes.dart';
import '../l10n/app_localizations.dart';
import '../models/scrape_job.dart';
import '../models/scrape_source_settings.dart';
import '../models/work_scrape_options.dart';
import '../services/javbus/javbus_verification.dart';
import '../services/scrape_job_coordinator.dart';
import 'work_detail_view.dart';

enum _ScrapeJobItemFilter {
  all,
  review,
  keep,
  exclude,
  failed;

  bool matches(ScrapeJobItemState state) => switch (this) {
    _ScrapeJobItemFilter.all => true,
    _ScrapeJobItemFilter.review => state == ScrapeJobItemState.review,
    _ScrapeJobItemFilter.keep => state == ScrapeJobItemState.succeeded,
    _ScrapeJobItemFilter.exclude => state == ScrapeJobItemState.excluded,
    _ScrapeJobItemFilter.failed => state == ScrapeJobItemState.failed,
  };
}

class ScrapeJobDetailView extends StatefulWidget {
  const ScrapeJobDetailView({
    super.key,
    required this.db,
    required this.coordinator,
    required this.jobId,
  });

  final AppDatabase db;
  final ScrapeJobCoordinator coordinator;
  final String jobId;

  @override
  State<ScrapeJobDetailView> createState() => _ScrapeJobDetailViewState();
}

class _ScrapeJobDetailViewState extends State<ScrapeJobDetailView> {
  _JobDetailData _detail = const _JobDetailData.empty();
  bool _loading = true;
  Object? _loadError;
  bool _actionBusy = false;
  final Set<int> _selectedItemIds = <int>{};
  bool _deletingItems = false;
  bool _retainingItems = false;
  bool get _itemActionBusy => _deletingItems || _retainingItems;
  _ScrapeJobItemFilter _itemFilter = _ScrapeJobItemFilter.all;
  int _loadGeneration = 0;
  late final ScrollController _itemsScrollController;
  late final JavBusVerificationHandler? _previousVerificationHandler;
  late final JavBusVerificationHandler _installedVerificationHandler;

  @override
  void initState() {
    super.initState();
    _itemsScrollController = ScrollController();
    widget.coordinator.addListener(_handleChanged);
    _previousVerificationHandler = widget.coordinator.verificationHandler;
    _installedVerificationHandler = _showVerification;
    widget.coordinator.verificationHandler = _installedVerificationHandler;
    _reload();
  }

  @override
  void dispose() {
    _loadGeneration++;
    widget.coordinator.removeListener(_handleChanged);
    if (identical(
      widget.coordinator.verificationHandler,
      _installedVerificationHandler,
    )) {
      widget.coordinator.verificationHandler = _previousVerificationHandler;
    }
    _itemsScrollController.dispose();
    super.dispose();
  }

  void _handleChanged() {
    if (!mounted) return;
    _reload();
  }

  void _reload() {
    if (!mounted) return;
    final generation = ++_loadGeneration;
    unawaited(_loadLatest(generation));
  }

  Future<void> _loadLatest(int generation) async {
    try {
      final job = await widget.coordinator.repository.get(widget.jobId);
      if (!mounted || generation != _loadGeneration) return;
      if (job != null) {
        setState(() {
          _detail = _JobDetailData(
            job: job,
            items: _detail.items,
            events: _detail.events,
            sourceProgress: _detail.sourceProgress,
          );
          _loading = false;
          _loadError = null;
        });
      }
      final detail = job == null
          ? const _JobDetailData.empty()
          : await _load(job);
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _detail = detail;
        _selectedItemIds.retainAll(
          detail.items.map((item) => item.id).whereType<int>(),
        );
        _loading = false;
        _loadError = null;
      });
    } on Object catch (error) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _loading = false;
        _loadError = error;
      });
    }
  }

  Future<_JobDetailData> _load(ScrapeJob job) async {
    final repository = widget.coordinator.repository;
    final (items, events, sources) = await (
      repository.listItems(job.id),
      repository.listEvents(job.id),
      repository.listSourceProgress(job.id),
    ).wait;
    return _JobDetailData(
      job: job,
      items: items,
      events: events,
      sourceProgress: sources,
    );
  }

  Future<Map<String, String>?> _showVerification(
    JavBusVerificationChallenge challenge,
  ) {
    if (!mounted) return Future.value(null);
    return showDialog<Map<String, String>>(
      context: context,
      animationStyle: AppMotion.instantIfReduced(context),
      barrierDismissible: false,
      builder: (_) => JavBusVerificationDialog(challenge: challenge),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final selecting = _selectedItemIds.isNotEmpty;
    return PopScope(
      canPop: !selecting && !_itemActionBusy,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && selecting && !_itemActionBusy) _clearItemSelection();
      },
      child: AppScaffold(
        appBar: AppBar(
          leading: AlignedAppBarBackButton(
            enabled: !_itemActionBusy,
            onPressed: selecting ? _clearItemSelection : null,
          ),
          title: Text(
            selecting
                ? l10n.scrapeJobsSelectedCount(_selectedItemIds.length)
                : l10n.scrapeJobDetailTitle,
          ),
        ),
        bottomNavigationBar: selecting ? _buildItemSelectionBar(context) : null,
        body: AdaptivePageLayout(
          compactBuilder: (context, tokens) => _buildBody(context, tokens),
          expandedBuilder: (context, tokens) => _buildBody(context, tokens),
        ),
      ),
    );
  }

  /// Bottom bar while checkpoint items are selected, mirroring the
  /// scrape-jobs selection bar so delete is obvious after a long press.
  Widget _buildItemSelectionBar(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: Material(
        key: const Key('scrape-job-items-selection-bar'),
        color: colorScheme.surfaceContainerHigh,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.scrapeJobsSelectedCount(_selectedItemIds.length),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              TextButton.icon(
                key: const Key('scrape-job-items-selection-cancel'),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: _itemActionBusy ? null : _clearItemSelection,
                icon: const Icon(Icons.close, size: 20),
                label: Text(
                  l10n.cancel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 4),
              FilledButton.icon(
                key: const Key('scrape-job-items-retain-bar'),
                onPressed: (_itemActionBusy || _selectedReviewCount == 0)
                    ? null
                    : _retainSelectedItems,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                icon: _retainingItems
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.bookmark_outline, size: 20),
                label: Text(
                  l10n.scrapeJobItemsRetain,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 4),
              FilledButton.icon(
                key: const Key('scrape-job-items-delete-bar'),
                onPressed: _itemActionBusy ? null : _deleteSelectedItems,
                style: FilledButton.styleFrom(
                  backgroundColor: colorScheme.error,
                  foregroundColor: colorScheme.onError,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                icon: _deletingItems
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.delete_outline, size: 20),
                label: Text(
                  l10n.scrapeJobsDelete,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _toggleItemSelection(ScrapeJobItem item) {
    final id = item.id;
    if (_itemActionBusy || id == null) return;
    setState(() {
      if (!_selectedItemIds.add(id)) {
        _selectedItemIds.remove(id);
      }
    });
  }

  void _clearItemSelection() {
    if (_itemActionBusy || _selectedItemIds.isEmpty) return;
    setState(_selectedItemIds.clear);
  }

  int get _selectedReviewCount => _detail.items
      .where(
        (item) =>
            item.id != null &&
            _selectedItemIds.contains(item.id) &&
            item.state == ScrapeJobItemState.review,
      )
      .length;

  /// Moves the selected 待檢視 items into 保留； other selected states
  /// are left untouched and stay selected.
  Future<void> _retainSelectedItems() async {
    final job = _detail.job;
    if (job == null || _selectedReviewCount == 0) return;
    final l10n = AppLocalizations.of(context);
    if (job.state == ScrapeJobState.queued ||
        job.state == ScrapeJobState.running ||
        job.state == ScrapeJobState.waitingForVerification) {
      AppSnackBar.showError(context, l10n.scrapeJobItemsRetainActive);
      return;
    }
    final reviewIds = _detail.items
        .where(
          (item) =>
              item.id != null &&
              _selectedItemIds.contains(item.id) &&
              item.state == ScrapeJobItemState.review,
        )
        .map((item) => item.id!)
        .toList(growable: false);
    setState(() => _retainingItems = true);
    try {
      final retained = await widget.coordinator.retainJobReviewItems(
        job.id,
        reviewIds,
      );
      if (!mounted) return;
      setState(() {
        _selectedItemIds.removeAll(reviewIds);
        _retainingItems = false;
      });
      _reload();
      AppSnackBar.showSuccess(context, l10n.scrapeJobItemsRetained(retained));
    } on StateError {
      if (!mounted) return;
      setState(() => _retainingItems = false);
      AppSnackBar.showError(context, l10n.scrapeJobItemsRetainActive);
    } on Object {
      if (!mounted) return;
      setState(() => _retainingItems = false);
      AppSnackBar.showError(context, l10n.scrapeJobItemsRetainFailed);
    }
  }

  Future<void> _deleteSelectedItems() async {
    final job = _detail.job;
    final selectedIds = _selectedItemIds.toList(growable: false);
    if (job == null || selectedIds.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    if (job.state == ScrapeJobState.queued ||
        job.state == ScrapeJobState.running ||
        job.state == ScrapeJobState.waitingForVerification) {
      AppSnackBar.showError(context, l10n.scrapeJobItemsDeleteActive);
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      animationStyle: AppMotion.instantIfReduced(context),
      builder: (dialogContext) => appAlertDialog(
        dialogContext,
        title: Text(l10n.scrapeJobItemsDeleteTitle),
        content: Text(l10n.scrapeJobItemsDeleteMessage(selectedIds.length)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.scrapeJobsDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deletingItems = true);
    try {
      final deleted = await widget.coordinator.deleteJobItems(
        job.id,
        selectedIds,
      );
      if (!mounted) return;
      setState(() {
        _selectedItemIds.clear();
        _deletingItems = false;
      });
      _reload();
      AppSnackBar.showSuccess(context, l10n.scrapeJobItemsDeleted(deleted));
    } on StateError {
      if (!mounted) return;
      setState(() => _deletingItems = false);
      AppSnackBar.showError(context, l10n.scrapeJobItemsDeleteActive);
    } on Object {
      if (!mounted) return;
      setState(() => _deletingItems = false);
      AppSnackBar.showError(context, l10n.scrapeJobItemsDeleteFailed);
    }
  }

  Widget _buildBody(BuildContext context, AppLayoutTokens tokens) {
    if (_loading && _detail.job == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_loadError != null && _detail.job == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_loadError.toString(), textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              onPressed: _reload,
              icon: const Icon(Icons.refresh),
              label: Text(AppLocalizations.of(context).reload),
            ),
          ],
        ),
      );
    }
    final detail = _detail;
    final job = detail.job;
    if (job == null) {
      return Center(child: Text(AppLocalizations.of(context).dataNotFound));
    }
    return ListView(
      padding: EdgeInsets.only(bottom: tokens.sectionGap * 2),
      children: [
        AppCard(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  job.actressNameSnapshot,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(_stateLabel(context, job.state)),
                const SizedBox(height: 4),
                Text(_progressSummary(context, job)),
                if (detail.sourceProgress.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  for (final progress in detail.sourceProgress)
                    Text(_sourceProgressLabel(context, progress)),
                ],
                if (job.lastError != null) ...[
                  const SizedBox(height: 12),
                  _buildDiagnostic(context, job.lastError!),
                ],
                const SizedBox(height: 16),
                _buildActions(context, job),
              ],
            ),
          ),
        ),
        SizedBox(height: tokens.sectionGap),
        _buildSection(
          context,
          AppLocalizations.of(context).scrapeJobItems,
          _buildItemsPanel(context, job, detail.items),
        ),
        SizedBox(height: tokens.sectionGap),
        _buildSection(
          context,
          AppLocalizations.of(context).scrapeJobEvents,
          detail.events.isEmpty
              ? Text(AppLocalizations.of(context).scrapeJobNoEvents)
              : Column(
                  children: detail.events
                      .map((event) => _eventTile(context, event))
                      .toList(),
                ),
        ),
      ],
    );
  }

  Widget _buildDiagnostic(BuildContext context, String diagnostic) {
    final color = Theme.of(context).colorScheme.error;
    return Container(
      key: const Key('scrape-job-diagnostic'),
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppShapeTokens.defaultCardRadius),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.warning_amber_rounded, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLocalizations.of(context).scrapeJobDiagnostics,
                  style: TextStyle(color: color, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(diagnostic, maxLines: 8, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildItemsPanel(
    BuildContext context,
    ScrapeJob job,
    List<ScrapeJobItem> items,
  ) {
    if (items.isEmpty) {
      return Text(AppLocalizations.of(context).scrapeJobNoItems);
    }

    final filteredItems = items
        .where((item) => _itemFilter.matches(item.state))
        .toList(growable: false);
    final l10n = AppLocalizations.of(context);
    final filterLabels = <_ScrapeJobItemFilter, String>{
      _ScrapeJobItemFilter.all: l10n.scrapeJobFilterAll,
      _ScrapeJobItemFilter.review: l10n.scrapeJobFilterReview,
      _ScrapeJobItemFilter.keep: l10n.scrapeJobFilterKeep,
      _ScrapeJobItemFilter.exclude: l10n.scrapeJobFilterExclude,
      _ScrapeJobItemFilter.failed: l10n.scrapeJobFilterFailed,
    };
    final filters = SingleChildScrollView(
      key: const Key('scrape-job-item-filters'),
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final entry in filterLabels.entries) ...[
            ChoiceChip(
              key: ValueKey('scrape-job-item-filter-${entry.key.name}'),
              label: Text(entry.value),
              selected: _itemFilter == entry.key,
              showCheckmark: false,
              // Selection is kept across filter switches so items from
              // several states can be deleted in one batch; the bottom
              // bar always shows how many are selected in total.
              onSelected: (_) => setState(() => _itemFilter = entry.key),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
    if (filteredItems.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          filters,
          const SizedBox(height: 8),
          Text(l10n.scrapeJobNoFilteredItems),
        ],
      );
    }

    final screenHeight = MediaQuery.of(context).size.height;
    final maxHeight = (screenHeight * 0.42).clamp(180.0, 480.0).toDouble();
    final estimatedContentHeight = (filteredItems.length * 56.0 + 8)
        .clamp(56.0, maxHeight)
        .toDouble();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        filters,
        const SizedBox(height: 8),
        SizedBox(
          key: const Key('scrape-job-items-viewport'),
          height: estimatedContentHeight,
          child: Scrollbar(
            controller: _itemsScrollController,
            thumbVisibility: filteredItems.length > 2,
            child: ListView.separated(
              key: const Key('scrape-job-items-list'),
              controller: _itemsScrollController,
              primary: false,
              shrinkWrap: false,
              padding: const EdgeInsets.only(right: 8),
              itemCount: filteredItems.length,
              itemBuilder: (context, index) =>
                  _itemTile(context, job, filteredItems[index]),
              separatorBuilder: (_, _) =>
                  const SizedBox(height: AppLayoutTokens.settingsOptionGap),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildActions(BuildContext context, ScrapeJob job) {
    final retiredSource = ScrapeSourceSettings.decode(
      job.sourceSettingsSnapshot,
    ).onlyRetiredWorksSource;
    final canPause =
        job.state == ScrapeJobState.running ||
        job.state == ScrapeJobState.queued;
    final canResume =
        !retiredSource &&
        (job.state == ScrapeJobState.paused ||
            job.state == ScrapeJobState.waitingForVerification);
    final canCancel = job.isActive;
    final imageRetryOnly =
        _detail.items.any((item) => item.missingImageVariants.isNotEmpty) &&
        !_detail.items.any((item) => item.state == ScrapeJobItemState.failed);
    final canRetry =
        !retiredSource &&
        (job.state == ScrapeJobState.failed ||
            job.state == ScrapeJobState.partial);
    final canRecheck =
        !retiredSource &&
        !job.isActive &&
        _detail.items.any((item) => item.state == ScrapeJobItemState.review) &&
        WorkScrapeOptions.decode(
          job.optionsSnapshot,
        ).selectedCategories.isNotEmpty;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (retiredSource && job.state != ScrapeJobState.succeeded)
          Text(AppLocalizations.of(context).catalogRetiredSourceJob),
        if (canPause)
          OutlinedButton.icon(
            onPressed: _actionBusy
                ? null
                : () => _runAction(() => widget.coordinator.pause(job.id)),
            icon: const Icon(Icons.pause),
            label: Text(AppLocalizations.of(context).scrapeJobPause),
          ),
        if (canResume)
          FilledButton.icon(
            onPressed: _actionBusy
                ? null
                : () => _runAction(() => widget.coordinator.resume(job.id)),
            icon: const Icon(Icons.play_arrow),
            label: Text(AppLocalizations.of(context).scrapeJobResume),
          ),
        if (canCancel)
          TextButton.icon(
            onPressed: _actionBusy
                ? null
                : () => _runAction(() => widget.coordinator.cancel(job.id)),
            icon: const Icon(Icons.cancel_outlined),
            label: Text(AppLocalizations.of(context).scrapeJobCancel),
          ),
        if (canRetry)
          OutlinedButton.icon(
            onPressed: _actionBusy
                ? null
                : () =>
                      _runAction(() => widget.coordinator.retryFailed(job.id)),
            icon: const Icon(Icons.replay),
            label: Text(
              imageRetryOnly
                  ? AppLocalizations.of(context).scrapeJobRetryImages
                  : ScrapeSourceSettings.decode(
                      job.sourceSettingsSnapshot,
                    ).confirmedPerformers.isEmpty
                  ? AppLocalizations.of(context).scrapeJobRetryFailed
                  : AppLocalizations.of(context).catalogRetrySources,
            ),
          ),
        if (canRecheck)
          OutlinedButton.icon(
            onPressed: _actionBusy
                ? null
                : () => _runAction(
                    () => widget.coordinator.recheckReview(job.id),
                  ),
            icon: const Icon(Icons.rule),
            label: Text(AppLocalizations.of(context).scrapeJobRecheckReview),
          ),
      ],
    );
  }

  String _progressSummary(BuildContext context, ScrapeJob job) {
    final l10n = AppLocalizations.of(context);
    final collection = l10n.scrapeJobCandidateSummary(
      job.discoveredCount,
      job.duplicateCount,
    );
    final details = l10n.scrapeJobDetailProgress(
      job.detailCompletedCount,
      job.detailTotalCount,
    );
    final supplemental = job.supplementalEvidenceTotalCount > 0
        ? l10n.scrapeJobSupplementalEvidence(
            job.supplementalEvidenceCompletedCount,
            job.supplementalEvidenceTotalCount,
          )
        : null;
    final terminal = l10n.scrapeJobOutcomeSummary(
      job.processedCount,
      job.discoveredCount,
      job.savedCount - job.reviewCount < 0
          ? 0
          : job.savedCount - job.reviewCount,
      job.reviewCount,
      job.excludedCount,
      job.failedCount,
    );
    return switch (job.phase) {
      ScrapeJobPhase.collectingSources =>
        '${l10n.scrapePhaseCollecting}\n${l10n.scrapeJobFoundCandidates(job.rawDiscoveredCount)}',
      ScrapeJobPhase.fetchingDetails || ScrapeJobPhase.resolvingWorks =>
        '$collection\n$details${supplemental == null ? '' : '\n$supplemental'}',
      _ =>
        '$collection\n$details${supplemental == null ? '' : '\n$supplemental'}\n$terminal',
    };
  }

  String _sourceProgressLabel(
    BuildContext context,
    ScrapeJobSourceProgress progress,
  ) {
    final l10n = AppLocalizations.of(context);
    final source = switch (progress.source) {
      ScrapeSourceId.javbus => l10n.scrapeSourceJavBus,
      ScrapeSourceId.avbase => l10n.scrapeSourceAvBase,
      ScrapeSourceId.avwiki => l10n.scrapeSourceAvWiki,
      ScrapeSourceId.fc2db ||
      ScrapeSourceId.fc2cmadb ||
      ScrapeSourceId.perverzija ||
      ScrapeSourceId.adultEmbed ||
      ScrapeSourceId.stashdb => progress.source.catalogLabel!,
    };
    final pages = progress.totalKnown
        ? '${progress.current}/${progress.total}'
        : '${progress.current}';
    final status = progress.phase == ScrapeJobPhase.collectingSources
        ? progress.totalKnown
              ? l10n.scrapeJobSourcePages(pages, progress.discovered)
              : l10n.scrapeJobSearchingActress
        : '$pages · ${progress.discovered}';
    return '$source · $status';
  }

  Future<void> _runAction(Future<void> Function() action) async {
    if (_actionBusy) return;
    setState(() => _actionBusy = true);
    try {
      await action();
    } on Object {
      if (!mounted) return;
      AppSnackBar.showError(
        context,
        AppLocalizations.of(context).scrapeJobActionFailed,
      );
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  Widget _buildSection(BuildContext context, String title, Widget child) {
    return AppCard(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            child,
          ],
        ),
      ),
    );
  }

  Future<void> _openItemWork(ScrapeJob job, ScrapeJobItem item) async {
    final work = await widget.db.getCollectedWork(item.canonicalCode);
    if (!mounted) return;
    final workId = work?['id'];
    if (workId is! int) {
      AppSnackBar.showInfo(
        context,
        AppLocalizations.of(context).scrapeJobWorkNotSaved,
      );
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WorkDetailView(
          db: widget.db,
          workId: workId,
          currentActressId: job.actressId,
        ),
      ),
    );
    // Filter chip and scroll position live in this state, so returning
    // keeps both; just reload the items.
    _reload();
  }

  Widget _itemTile(BuildContext context, ScrapeJob job, ScrapeJobItem item) {
    final selecting = _selectedItemIds.isNotEmpty;
    final selected = item.id != null && _selectedItemIds.contains(item.id);
    final colorScheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onSecondaryTap: () => _toggleItemSelection(item),
      child: ListTile(
        key: ValueKey('scrape-job-item-${item.canonicalCode}'),
        dense: true,
        contentPadding: EdgeInsets.zero,
        selected: selected,
        selectedTileColor: colorScheme.primaryContainer.withValues(alpha: 0.45),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppShapeTokens.defaultCardRadius),
        ),
        leading: selecting
            ? Checkbox(
                value: selected,
                onChanged: (_) => _toggleItemSelection(item),
              )
            : Icon(switch (item.state) {
                ScrapeJobItemState.succeeded => Icons.check,
                ScrapeJobItemState.review => Icons.rate_review_outlined,
                ScrapeJobItemState.failed => Icons.error_outline,
                ScrapeJobItemState.excluded => Icons.remove_circle_outline,
                _ => Icons.sync,
              }),
        title: Text(item.canonicalCode),
        subtitle: item.lastError == null
            ? null
            : Text(
                _categoryDiagnostic(context, item.lastError!),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                _itemStateLabel(context, item.state),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (!selecting) ...[
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right, size: 20),
            ],
          ],
        ),
        onTap: selecting
            ? () => _toggleItemSelection(item)
            : () => _openItemWork(job, item),
        onLongPress: () => _toggleItemSelection(item),
      ),
    );
  }

  Widget _eventTile(BuildContext context, ScrapeJobEvent event) {
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        event.severity == ScrapeJobEventSeverity.error
            ? Icons.error_outline
            : Icons.info_outline,
      ),
      title: Text(_categoryDiagnostic(context, event.message)),
      subtitle: Text(
        '${_phaseLabel(context, event.stage)} · ${event.createdAt.toLocal()}',
      ),
    );
  }

  String _categoryDiagnostic(BuildContext context, String diagnostic) {
    final parts = diagnostic.split(' · ');
    final l10n = AppLocalizations.of(context);
    final reason = switch (parts.first) {
      'category_match' => l10n.scrapeCategoryMatch,
      'category_manual_keep' => l10n.scrapeCategoryManualKeep,
      'category_unresolved' => l10n.scrapeCategoryMissingEvidence,
      'category_reuse_suspected' => l10n.scrapeCategoryReuseSuspected,
      'category_evidence_conflict' => l10n.scrapeCategoryEvidenceConflict,
      'category_source_unavailable' => l10n.scrapeCategorySourceUnavailable,
      'category_retrospective_not_selected' =>
        l10n.scrapeCategoryRetrospectiveNotSelected,
      'category_not_selected' => l10n.scrapeCategoryNotSelected,
      _ => parts.first,
    };
    return [reason, ...parts.skip(1)].join(' · ');
  }

  String _stateLabel(BuildContext context, ScrapeJobState state) {
    final l10n = AppLocalizations.of(context);
    return switch (state) {
      ScrapeJobState.queued => l10n.scrapeJobStateQueued,
      ScrapeJobState.running => l10n.scrapeJobStateRunning,
      ScrapeJobState.paused => l10n.scrapeJobStatePaused,
      ScrapeJobState.waitingForVerification => l10n.scrapeJobStateWaiting,
      ScrapeJobState.succeeded => l10n.scrapeJobStateSucceeded,
      ScrapeJobState.partial => l10n.scrapeJobStatePartial,
      ScrapeJobState.failed => l10n.scrapeJobStateFailed,
      ScrapeJobState.cancelled => l10n.scrapeJobStateCancelled,
    };
  }

  String _itemStateLabel(BuildContext context, ScrapeJobItemState state) {
    final l10n = AppLocalizations.of(context);
    return switch (state) {
      ScrapeJobItemState.queued => l10n.scrapeJobStateQueued,
      ScrapeJobItemState.running => l10n.scrapeJobStateRunning,
      ScrapeJobItemState.succeeded => l10n.scrapeJobStateSucceeded,
      ScrapeJobItemState.review => l10n.scrapeJobStateReview,
      ScrapeJobItemState.excluded => l10n.scrapeJobStateExcluded,
      ScrapeJobItemState.failed => l10n.scrapeJobStateFailed,
      ScrapeJobItemState.cancelled => l10n.scrapeJobStateCancelled,
    };
  }

  String _phaseLabel(BuildContext context, ScrapeJobPhase phase) {
    final l10n = AppLocalizations.of(context);
    return switch (phase) {
      ScrapeJobPhase.queued => l10n.scrapeJobStateQueued,
      ScrapeJobPhase.collectingSources => l10n.scrapePhaseCollecting,
      ScrapeJobPhase.syncingActress => l10n.scrapePhaseSyncingActress,
      ScrapeJobPhase.fetchingDetails => l10n.scrapePhaseFetchingDetails,
      ScrapeJobPhase.resolvingWorks => l10n.scrapePhaseResolvingWorks,
      ScrapeJobPhase.savingWorks ||
      ScrapeJobPhase.downloadingImages => l10n.scrapePhaseSavingWorks,
      ScrapeJobPhase.completed => l10n.scrapePhaseCompleted,
    };
  }
}

class _JobDetailData {
  const _JobDetailData({
    required this.job,
    required this.items,
    required this.events,
    required this.sourceProgress,
  });
  const _JobDetailData.empty()
    : job = null,
      items = const [],
      events = const [],
      sourceProgress = const [];

  final ScrapeJob? job;
  final List<ScrapeJobItem> items;
  final List<ScrapeJobEvent> events;
  final List<ScrapeJobSourceProgress> sourceProgress;
}
