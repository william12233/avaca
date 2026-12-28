import 'dart:async';

import 'package:flutter/material.dart';

import '../components/adaptive_page_layout.dart';
import '../components/aligned_app_bar_back_button.dart';
import '../components/app_glass_components.dart';
import '../components/app_scaffold.dart';
import '../components/app_snackbar.dart';
import '../components/local_work_image.dart';
import '../core/app_motion.dart';
import '../core/database.dart';
import '../core/layout.dart';
import '../core/shapes.dart';
import '../l10n/app_localizations.dart';
import '../models/actress_merge.dart';

/// Lists actress card pairs that may be the same person. Nothing is
/// merged automatically; each pair needs an explicit confirmation.
class DuplicateActressesView extends StatefulWidget {
  const DuplicateActressesView({super.key, required this.db});

  final AppDatabase db;

  @override
  State<DuplicateActressesView> createState() => _DuplicateActressesViewState();
}

class _DuplicateActressesViewState extends State<DuplicateActressesView> {
  late Future<List<DuplicateActressCandidate>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.db.findDuplicateActressCandidates();
  }

  void _refresh() {
    setState(() {
      _future = widget.db.findDuplicateActressCandidates();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppScaffold(
      appBar: AppBar(
        leading: const AlignedAppBarBackButton(),
        title: Text(l10n.duplicateActressesTitle),
        actions: [
          IconButton(
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
            tooltip: l10n.dataHealthRefresh,
          ),
        ],
      ),
      body: AdaptivePageLayout(
        compactBuilder: (context, tokens) => _buildBody(context, tokens),
        expandedBuilder: (context, tokens) => _buildBody(context, tokens),
      ),
    );
  }

  Widget _buildBody(BuildContext context, AppLayoutTokens tokens) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder<List<DuplicateActressCandidate>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text(l10n.loadFailedGeneric));
        }
        final candidates = snapshot.data ?? const [];
        if (candidates.isEmpty) {
          return Center(child: Text(l10n.duplicateActressesEmpty));
        }
        return ListView.separated(
          padding: EdgeInsets.only(bottom: tokens.sectionGap * 2),
          itemCount: candidates.length,
          separatorBuilder: (context, index) =>
              const SizedBox(height: AppLayoutTokens.settingsOptionGap),
          itemBuilder: (context, index) =>
              _candidateCard(context, candidates[index]),
        );
      },
    );
  }

  Widget _candidateCard(
    BuildContext context,
    DuplicateActressCandidate candidate,
  ) {
    final l10n = AppLocalizations.of(context);
    return AppCard(
      key: Key(
        'duplicate-candidate-${candidate.first.id}-${candidate.second.id}',
      ),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _actressSummary(context, candidate.first)),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 24),
                  child: Icon(Icons.compare_arrows, size: 20),
                ),
                Expanded(child: _actressSummary(context, candidate.second)),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final reason in candidate.reasons)
                  Chip(
                    label: Text(_reasonLabel(l10n, reason, candidate)),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: const VisualDensity(vertical: -2),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                key: Key(
                  'duplicate-merge-${candidate.first.id}-${candidate.second.id}',
                ),
                onPressed: () async {
                  final merged = await showActressMergeDialog(
                    context,
                    widget.db,
                    candidate.first,
                    candidate.second,
                  );
                  if (merged != null && mounted) _refresh();
                },
                icon: const Icon(Icons.merge_type, size: 18),
                label: Text(l10n.mergeActresses),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _reasonLabel(
    AppLocalizations l10n,
    DuplicateActressReason reason,
    DuplicateActressCandidate candidate,
  ) => switch (reason) {
    DuplicateActressReason.sameName => l10n.duplicateReasonSameName,
    DuplicateActressReason.nameMatchesAlias => l10n.duplicateReasonNameAlias,
    DuplicateActressReason.sameAlias => l10n.duplicateReasonAlias,
    DuplicateActressReason.sharedWorks => l10n.duplicateReasonSharedWorks(
      candidate.sharedWorkCount,
    ),
  };
}

Widget _actressSummary(BuildContext context, ActressCardSummary actress) {
  final l10n = AppLocalizations.of(context);
  final textTheme = Theme.of(context).textTheme;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(AppShapeTokens.defaultCardRadius),
        child: AspectRatio(
          aspectRatio: 1,
          child: LocalWorkImage(path: actress.imgPath),
        ),
      ),
      const SizedBox(height: 6),
      Text(
        actress.name,
        style: textTheme.titleSmall,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      Text(
        l10n.actressWorksCount(actress.workCount),
        style: textTheme.bodySmall,
      ),
      if (actress.aliases.isNotEmpty)
        Text(
          actress.aliases.join('、'),
          style: textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
    ],
  );
}

/// Confirm dialog for merging two cards. The user picks which card
/// survives; returns the survivor id when a merge completed.
Future<int?> showActressMergeDialog(
  BuildContext context,
  AppDatabase db,
  ActressCardSummary first,
  ActressCardSummary second,
) async {
  final survivorId = await showDialog<int>(
    context: context,
    animationStyle: AppMotion.instantIfReduced(context),
    builder: (dialogContext) =>
        _ActressMergeDialog(first: first, second: second),
  );
  if (survivorId == null || !context.mounted) return null;
  final l10n = AppLocalizations.of(context);
  final primary = survivorId == first.id ? first : second;
  final secondary = survivorId == first.id ? second : first;
  try {
    final report = await db.mergeActresses(
      primaryId: primary.id,
      secondaryId: secondary.id,
    );
    if (context.mounted) {
      AppSnackBar.showSuccess(context, l10n.mergeDone(report.primaryName));
    }
    return report.primaryId;
  } on ActressMergeActiveJobException {
    if (context.mounted) AppSnackBar.showError(context, l10n.mergeActiveJob);
    return null;
  } catch (_) {
    if (context.mounted) AppSnackBar.showError(context, l10n.mergeFailed);
    return null;
  }
}

class _ActressMergeDialog extends StatefulWidget {
  const _ActressMergeDialog({required this.first, required this.second});

  final ActressCardSummary first;
  final ActressCardSummary second;

  @override
  State<_ActressMergeDialog> createState() => _ActressMergeDialogState();
}

class _ActressMergeDialogState extends State<_ActressMergeDialog> {
  late int _survivorId = widget.first.workCount >= widget.second.workCount
      ? widget.first.id
      : widget.second.id;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final trackingDiffers =
        widget.first.trackingEnabled != widget.second.trackingEnabled;
    return appAlertDialog(
      context,
      key: const Key('actress-merge-dialog'),
      title: Text(l10n.mergeChooseSurvivor),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Material(
              type: MaterialType.transparency,
              child: RadioGroup<int>(
                groupValue: _survivorId,
                onChanged: (value) {
                  if (value != null) setState(() => _survivorId = value);
                },
                child: Column(
                  children: [
                    for (final actress in [widget.first, widget.second])
                      RadioListTile<int>(
                        key: Key('merge-survivor-${actress.id}'),
                        value: actress.id,
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: Text(
                          actress.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          l10n.actressWorksCount(actress.workCount),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(l10n.mergeSummary),
            if (trackingDiffers) ...[
              const SizedBox(height: 8),
              Text(l10n.mergeTrackingDiffers),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: const Key('actress-merge-confirm'),
          onPressed: () => Navigator.of(context).pop(_survivorId),
          child: Text(l10n.mergeConfirm),
        ),
      ],
    );
  }
}

/// Picker for manual merge from an actress page: choose the other card.
Future<ActressCardSummary?> showActressMergePicker(
  BuildContext context,
  AppDatabase db, {
  required int excludeActressId,
}) {
  return showAppModalBottomSheet<ActressCardSummary>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) =>
        _ActressMergePicker(db: db, excludeActressId: excludeActressId),
  );
}

class _ActressMergePicker extends StatefulWidget {
  const _ActressMergePicker({required this.db, required this.excludeActressId});

  final AppDatabase db;
  final int excludeActressId;

  @override
  State<_ActressMergePicker> createState() => _ActressMergePickerState();
}

class _ActressMergePickerState extends State<_ActressMergePicker> {
  late final Future<List<ActressCardSummary>> _future;
  var _query = '';

  @override
  void initState() {
    super.initState();
    _future = widget.db.listActressCardSummaries();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.mergePickOther,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('merge-picker-search'),
              decoration: InputDecoration(
                hintText: l10n.search,
                prefixIcon: const Icon(Icons.search),
                isDense: true,
              ),
              onChanged: (value) => setState(() => _query = value.trim()),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: FutureBuilder<List<ActressCardSummary>>(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final query = _query.toLowerCase();
                  final actresses = (snapshot.data ?? const [])
                      .where((actress) => actress.id != widget.excludeActressId)
                      .where(
                        (actress) =>
                            query.isEmpty ||
                            actress.name.toLowerCase().contains(query) ||
                            actress.aliases.any(
                              (alias) => alias.toLowerCase().contains(query),
                            ),
                      )
                      .toList(growable: false);
                  if (actresses.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.all(24),
                      child: Center(child: Text(l10n.duplicateActressesEmpty)),
                    );
                  }
                  return ListView.builder(
                    shrinkWrap: true,
                    itemCount: actresses.length,
                    itemBuilder: (context, index) {
                      final actress = actresses[index];
                      return Material(
                        type: MaterialType.transparency,
                        child: ListTile(
                          key: Key('merge-picker-${actress.id}'),
                          dense: true,
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(
                              AppShapeTokens.inputRadius,
                            ),
                            child: SizedBox.square(
                              dimension: 40,
                              child: LocalWorkImage(path: actress.imgPath),
                            ),
                          ),
                          title: Text(
                            actress.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            l10n.actressWorksCount(actress.workCount),
                          ),
                          onTap: () => Navigator.of(context).pop(actress),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
