import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/new_work_tracking.dart';

/// App-bar entry point for manual new-work tracking, beside search.
///
/// A single small icon whose shape carries the batch state: a sync glyph
/// when idle (with an unseen-count badge), a determinate progress ring
/// with the honest percentage inside while running, and the same ring
/// muted with a pause mark when the batch is resumable. Tap semantics are
/// decided by the caller (start / resume / open inbox).
class NewWorkTrackingIconButton extends StatelessWidget {
  const NewWorkTrackingIconButton({
    super.key,
    required this.batch,
    required this.unseenCount,
    required this.onTap,
  });

  final TrackingBatch? batch;
  final int unseenCount;
  final VoidCallback onTap;

  /// Matches the tightened home app-bar icon slot.
  static const double slotSize = 40;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final label = _label(l10n);
    return Semantics(
      button: true,
      label: label,
      child: IconButton(
        key: const Key('new-work-tracking-button'),
        tooltip: label,
        visualDensity: VisualDensity.compact,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(
          minWidth: slotSize,
          minHeight: slotSize,
          maxWidth: slotSize,
          maxHeight: slotSize,
        ),
        icon: _icon(context),
        onPressed: onTap,
      ),
    );
  }

  Widget _icon(BuildContext context) {
    final theme = Theme.of(context);
    final state = batch?.state;
    final inProgress =
        state == TrackingBatchState.running ||
        state == TrackingBatchState.paused ||
        state == TrackingBatchState.rateLimited ||
        state == TrackingBatchState.failed;
    if (!inProgress || batch == null) {
      final icon = Icon(
        Icons.sync,
        size: 22,
        color: theme.colorScheme.onSurface,
      );
      if (unseenCount <= 0) return icon;
      return Badge(
        key: const Key('new-work-tracking-badge'),
        label: Text('$unseenCount'),
        child: icon,
      );
    }

    final running = state == TrackingBatchState.running;
    final percent = batch!.percent;
    return SizedBox(
      key: const Key('new-work-tracking-progress'),
      width: 36,
      height: 36,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CircularProgressIndicator(
            value: batch!.totalCount <= 0 ? null : percent / 100,
            strokeWidth: 3,
            color: running
                ? theme.colorScheme.primary
                : theme.colorScheme.onSurfaceVariant,
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '$percent%',
                maxLines: 1,
                style: TextStyle(
                  fontSize: 11,
                  height: 1,
                  fontWeight: FontWeight.w700,
                  color: running
                      ? theme.colorScheme.onSurface
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
          if (!running)
            PositionedDirectional(
              end: 0,
              bottom: 0,
              child: Container(
                width: 13,
                height: 13,
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  state == TrackingBatchState.failed
                      ? Icons.priority_high
                      : Icons.pause,
                  size: 10,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _label(AppLocalizations l10n) {
    final current = batch;
    if (current == null) {
      return unseenCount > 0
          ? l10n.trackingDoneNewWorks(unseenCount)
          : l10n.trackingCheckNewWorks;
    }
    final percent = current.percent;
    final done = current.settledCount;
    final total = current.totalCount;
    return switch (current.state) {
      TrackingBatchState.running => l10n.trackingChecking(percent, done, total),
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
