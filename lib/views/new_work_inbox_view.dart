import 'dart:async';

import 'package:flutter/material.dart';

import '../components/adaptive_page_layout.dart';
import '../components/app_glass_components.dart';
import '../components/app_scaffold.dart';
import '../components/local_work_image.dart';
import '../core/database.dart';
import '../core/layout.dart';
import '../core/shapes.dart';
import '../l10n/app_localizations.dart';
import '../models/new_work_tracking.dart';
import '../services/new_work_tracking_controller.dart';
import 'work_detail_view.dart';

/// New-work inbox and tracking batch detail in one page: batch status with
/// pause/resume/cancel, skipped actresses with reasons, and the inbox list
/// (cover, code, title, release date, actress) newest discovery first.
class NewWorkInboxView extends StatefulWidget {
  const NewWorkInboxView({
    super.key,
    required this.db,
    required this.controller,
  });

  final AppDatabase db;
  final NewWorkTrackingController controller;

  @override
  State<NewWorkInboxView> createState() => _NewWorkInboxViewState();
}

class _NewWorkInboxViewState extends State<NewWorkInboxView> {
  List<NewWorkInboxEntry> _inbox = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_reload);
    unawaited(_reload());
  }

  @override
  void dispose() {
    widget.controller.removeListener(_reload);
    super.dispose();
  }

  Future<void> _reload() async {
    final inbox = await widget.controller.listInbox();
    if (!mounted) return;
    setState(() {
      _inbox = inbox;
      _loading = false;
    });
  }

  Future<void> _openEntry(NewWorkInboxEntry entry) async {
    unawaited(widget.controller.markSeen(entry));
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WorkDetailView(
          db: widget.db,
          workId: entry.workId,
          currentActressId: entry.actressId,
        ),
      ),
    );
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final unseen = _inbox.where((entry) => !entry.isSeen).length;
        final seen = _inbox.length - unseen;
        return AppScaffold(
          appBar: AppBar(
            title: Text(l10n.trackingInboxTitle),
            actions: [
              if (unseen > 0)
                IconButton(
                  tooltip: l10n.trackingMarkAllSeen,
                  icon: const Icon(Icons.done_all),
                  onPressed: () => unawaited(widget.controller.markAllSeen()),
                ),
              if (seen > 0)
                IconButton(
                  tooltip: l10n.trackingClearSeen,
                  icon: const Icon(Icons.delete_sweep_outlined),
                  onPressed: () => unawaited(widget.controller.clearSeen()),
                ),
            ],
          ),
          body: AdaptivePageLayout(
            compactBuilder: _buildContent,
            expandedBuilder: _buildContent,
          ),
        );
      },
    );
  }

  Widget _buildContent(BuildContext context, AppLayoutTokens tokens) {
    final l10n = AppLocalizations.of(context);
    final controller = widget.controller;
    final batch = controller.batch;
    final skipped = batch?.skippedItems ?? const <TrackingBatchItem>[];
    final diagnosed = [
      for (final item in batch?.items ?? const <TrackingBatchItem>[])
        if (item.durationMs != null) item,
    ];
    return ListView(
      padding: EdgeInsets.only(bottom: tokens.pagePadding.bottom),
      children: [
        _buildStatusCard(context, tokens),
        if (diagnosed.isNotEmpty) ...[
          SizedBox(height: tokens.sectionGap),
          for (final item in diagnosed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      item.actressName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Text(
                      l10n.trackingItemDiagnostic(
                        (item.durationMs! / 1000).round(),
                        item.discoveredCount ?? 0,
                        item.processedCount ?? 0,
                        item.excludedWorkCount ?? 0,
                      ),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                    ),
                  ),
                ],
              ),
            ),
        ],
        if (skipped.isNotEmpty) ...[
          SizedBox(height: tokens.sectionGap),
          Text(
            l10n.trackingSkippedTitle,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 6),
          for (final item in skipped)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      item.actressName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Text(
                      _skipReasonLabel(l10n, item),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                    ),
                  ),
                ],
              ),
            ),
        ],
        SizedBox(height: tokens.sectionGap),
        if (_loading)
          const Center(child: CircularProgressIndicator())
        else if (_inbox.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Center(child: Text(l10n.trackingInboxEmpty)),
          )
        else
          for (final entry in _inbox) ...[
            _buildEntry(context, tokens, entry),
            SizedBox(height: tokens.gridGap),
          ],
      ],
    );
  }

  Widget _buildStatusCard(BuildContext context, AppLayoutTokens tokens) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final controller = widget.controller;
    final batch = controller.batch;
    final state = batch?.state;
    final running = state == TrackingBatchState.running;
    final resumable = state?.isResumable ?? false;

    final statusText = switch (state) {
      null || TrackingBatchState.cancelled => l10n.trackingCheckNewWorks,
      TrackingBatchState.running =>
        controller.currentActressName == null ||
                controller.currentActressName!.isEmpty
            ? l10n.trackingChecking(
                batch!.percent,
                batch.settledCount,
                batch.totalCount,
              )
            : l10n.trackingCheckingActress(
                batch!.percent,
                batch.settledCount,
                batch.totalCount,
                controller.currentActressName!,
              ),
      TrackingBatchState.paused => l10n.trackingResumePercent(
        batch!.percent,
        batch.settledCount,
        batch.totalCount,
      ),
      TrackingBatchState.rateLimited => l10n.trackingRateLimitedPercent(
        batch!.percent,
        batch.settledCount,
        batch.totalCount,
      ),
      TrackingBatchState.failed => l10n.trackingFailedPercent(
        batch!.percent,
        batch.settledCount,
        batch.totalCount,
      ),
      TrackingBatchState.completed => l10n.trackingDoneNewWorks(
        batch!.foundCount,
      ),
    };

    return AppCard(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(tokens.cardRadius),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(statusText, style: theme.textTheme.titleSmall),
            if (batch != null && batch.excludedCount > 0) ...[
              const SizedBox(height: 4),
              Text(
                l10n.trackingExcludedCount(batch.excludedCount),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (batch != null && batch.foundCount > 0) ...[
              const SizedBox(height: 4),
              Text(
                l10n.trackingFoundSoFar(batch.foundCount),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (running && batch != null && batch.totalCount > 0) ...[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(
                  AppShapeTokens.swatchRadius,
                ),
                child: LinearProgressIndicator(
                  value: batch.settledCount / batch.totalCount,
                  minHeight: 4,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Text(
              l10n.trackingNote,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                if (running || resumable)
                  TextButton(
                    onPressed: controller.cancelRequested
                        ? null
                        : () => unawaited(controller.cancel()),
                    child: Text(l10n.trackingCancelCheck),
                  ),
                if (running)
                  FilledButton.tonal(
                    onPressed: controller.pauseRequested
                        ? null
                        : controller.pause,
                    child: Text(l10n.trackingPause),
                  )
                else if (resumable)
                  FilledButton.tonal(
                    onPressed: () => unawaited(controller.resume()),
                    child: Text(l10n.trackingResume),
                  )
                else
                  FilledButton.tonal(
                    onPressed: () => unawaited(controller.start()),
                    child: Text(
                      state == TrackingBatchState.completed
                          ? l10n.trackingRecheck
                          : l10n.trackingStartCheck,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEntry(
    BuildContext context,
    AppLayoutTokens tokens,
    NewWorkInboxEntry entry,
  ) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final radius = BorderRadius.circular(tokens.cardRadius);
    final coverRadius = BorderRadius.circular(
      AppShapeTokens.insetRadius(tokens.cardRadius, 8),
    );
    final subtitle = [
      entry.actressName,
      if (entry.releaseDate != null && entry.releaseDate!.isNotEmpty)
        entry.releaseDate!,
    ].join(' · ');
    return AppCard(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: radius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: radius,
        onTap: () => unawaited(_openEntry(entry)),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: coverRadius,
                child: SizedBox(
                  width: 72,
                  height: 48,
                  child: LocalWorkImage(
                    path: entry.cardImagePath ?? '',
                    fallbackPath: entry.detailImagePath,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (!entry.isSeen) ...[
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary,
                              borderRadius: BorderRadius.circular(
                                AppShapeTokens.swatchRadius,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Expanded(
                          child: Text(
                            entry.code,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: entry.isSeen
                                  ? FontWeight.normal
                                  : FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      entry.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (!entry.isSeen)
                IconButton(
                  tooltip: l10n.trackingMarkSeen,
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.done, size: 20),
                  onPressed: () => unawaited(widget.controller.markSeen(entry)),
                ),
              IconButton(
                tooltip: l10n.trackingDismiss,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.block_outlined, size: 20),
                onPressed: () => unawaited(widget.controller.dismiss(entry)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _skipReasonLabel(AppLocalizations l10n, TrackingBatchItem item) {
    final label = switch (item.reason) {
      TrackingSkipReason.verification => l10n.trackingSkipVerification,
      TrackingSkipReason.noSource => l10n.trackingSkipNoSource,
      TrackingSkipReason.scrapeInProgress => l10n.trackingSkipScrapeInProgress,
      TrackingSkipReason.actressRemoved => l10n.trackingSkipActressRemoved,
      TrackingSkipReason.error || null => l10n.trackingSkipError,
    };
    final detail = item.reasonDetail?.trim();
    return detail == null || detail.isEmpty ? label : '$label · $detail';
  }
}
