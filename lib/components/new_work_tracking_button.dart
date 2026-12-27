import 'package:flutter/material.dart';

import '../core/shapes.dart';
import '../l10n/app_localizations.dart';
import '../models/new_work_tracking.dart';
import 'app_glass_components.dart';

/// Home entry point for manual new-work tracking.
///
/// One compact row whose label is the honest batch state: idle, running
/// percentage with the current actress, paused/rate-limited resume, or the
/// finished new-work count. The trailing icon opens the inbox (or starts a
/// fresh check once finished); the badge counts unseen inbox works.
class NewWorkTrackingButton extends StatelessWidget {
  const NewWorkTrackingButton({
    super.key,
    required this.batch,
    required this.unseenCount,
    required this.currentActressName,
    required this.onPrimaryTap,
    required this.onInboxTap,
    required this.onRecheckTap,
  });

  final TrackingBatch? batch;
  final int unseenCount;
  final String? currentActressName;
  final VoidCallback onPrimaryTap;
  final VoidCallback onInboxTap;
  final VoidCallback onRecheckTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final state = batch?.state;
    final completed = state == TrackingBatchState.completed;
    final radius = BorderRadius.circular(AppShapeTokens.defaultCardRadius);

    return AppSurfaceMaterial(
      color: theme.colorScheme.surfaceContainerHigh,
      borderRadius: radius,
      child: Stack(
        children: [
          InkWell(
            key: const Key('new-work-tracking-button'),
            borderRadius: radius,
            onTap: onPrimaryTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: 14, end: 4),
                child: Row(
                  children: [
                    Icon(
                      completed
                          ? Icons.fiber_new_outlined
                          : Icons.manage_search_outlined,
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _label(l10n),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                    if (unseenCount > 0) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary,
                          borderRadius: BorderRadius.circular(
                            AppShapeTokens.swatchRadius,
                          ),
                        ),
                        child: Text(
                          '$unseenCount',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 2),
                    ],
                    IconButton(
                      key: const Key('new-work-tracking-trailing'),
                      tooltip: completed
                          ? l10n.trackingRecheck
                          : l10n.trackingOpenInbox,
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        completed
                            ? Icons.refresh
                            : Icons.move_to_inbox_outlined,
                        size: 21,
                      ),
                      onPressed: completed ? onRecheckTap : onInboxTap,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (state == TrackingBatchState.running && batch != null)
            PositionedDirectional(
              start: 0,
              end: 0,
              bottom: 0,
              child: ClipRRect(
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(AppShapeTokens.defaultCardRadius),
                ),
                child: LinearProgressIndicator(
                  value: batch!.totalCount <= 0
                      ? null
                      : batch!.settledCount / batch!.totalCount,
                  minHeight: 3,
                  backgroundColor: Colors.transparent,
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _label(AppLocalizations l10n) {
    final current = batch;
    if (current == null) return l10n.trackingCheckNewWorks;
    final percent = current.percent;
    final done = current.settledCount;
    final total = current.totalCount;
    return switch (current.state) {
      TrackingBatchState.running =>
        currentActressName == null || currentActressName!.isEmpty
            ? l10n.trackingChecking(percent, done, total)
            : l10n.trackingCheckingActress(
                percent,
                done,
                total,
                currentActressName!,
              ),
      TrackingBatchState.paused => l10n.trackingResumePercent(
        percent,
        done,
        total,
      ),
      TrackingBatchState.rateLimited => l10n.trackingRateLimitedPercent(
        percent,
        done,
        total,
      ),
      TrackingBatchState.failed => l10n.trackingFailedPercent(
        percent,
        done,
        total,
      ),
      TrackingBatchState.completed => l10n.trackingDoneNewWorks(
        current.foundCount,
      ),
      TrackingBatchState.cancelled => l10n.trackingCheckNewWorks,
    };
  }
}
