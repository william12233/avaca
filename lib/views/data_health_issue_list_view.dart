import 'package:flutter/material.dart';

import '../components/adaptive_page_layout.dart';
import '../components/aligned_app_bar_back_button.dart';
import '../components/app_glass_components.dart';
import '../components/app_scaffold.dart';
import '../components/app_snackbar.dart';
import '../core/database.dart';
import '../core/layout.dart';
import '../l10n/app_localizations.dart';
import '../models/data_health.dart';
import '../services/data_health_service.dart';
import '../services/scrape_job_coordinator.dart';
import 'catalog_scrape_flow.dart';
import 'detail_view.dart';
import 'work_detail_view.dart';

/// Drill-down list behind a data-health tile or metric. Tapping a row
/// opens the actress/work detail; returning refreshes the list.
class DataHealthIssueListView extends StatefulWidget {
  const DataHealthIssueListView({
    super.key,
    required this.db,
    required this.kind,
    required this.title,
    this.coordinator,
  });

  final AppDatabase db;
  final DataHealthIssueKind kind;
  final String title;
  final ScrapeJobCoordinator? coordinator;

  @override
  State<DataHealthIssueListView> createState() =>
      _DataHealthIssueListViewState();
}

class _DataHealthIssueListViewState extends State<DataHealthIssueListView> {
  late final DataHealthService _service;
  late Future<List<DataHealthIssueItem>> _future;
  bool _fillBusy = false;
  bool _opening = false;

  bool get _canFill =>
      widget.coordinator != null &&
      switch (widget.kind) {
        DataHealthIssueKind.metadata ||
        DataHealthIssueKind.missingImages ||
        DataHealthIssueKind.missingProvenance => true,
        _ => false,
      };

  @override
  void initState() {
    super.initState();
    _service = DataHealthService(db: widget.db);
    _future = _service.listIssues(widget.kind);
  }

  void _refresh() {
    if (!mounted) return;
    setState(() {
      _future = _service.listIssues(widget.kind);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppScaffold(
      appBar: AppBar(
        leading: const AlignedAppBarBackButton(),
        title: Text(widget.title),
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
    return FutureBuilder<List<DataHealthIssueItem>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(l10n.loadFailedGeneric),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _refresh,
                  child: Text(l10n.dataHealthRefresh),
                ),
              ],
            ),
          );
        }
        final items = snapshot.data ?? const <DataHealthIssueItem>[];
        if (items.isEmpty) {
          return Center(child: Text(l10n.dataHealthIssueEmpty));
        }
        return Column(
          children: [
            if (_canFill)
              Padding(
                padding: EdgeInsets.only(bottom: tokens.sectionGap),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    key: const Key('data-health-fill-missing'),
                    onPressed: _fillBusy ? null : () => _fillMissing(items),
                    icon: _fillBusy
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.manage_search),
                    label: Text(l10n.batchFillMissing),
                  ),
                ),
              ),
            Expanded(
              child: ListView.separated(
                padding: EdgeInsets.only(bottom: tokens.sectionGap * 2),
                itemCount: items.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppLayoutTokens.settingsOptionGap),
                itemBuilder: (context, index) => _itemCard(items[index]),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _itemCard(DataHealthIssueItem item) {
    final l10n = AppLocalizations.of(context);
    final isPath = widget.kind == DataHealthIssueKind.pendingDeletions;
    final isActress = widget.kind == DataHealthIssueKind.actresses;
    final title = isPath
        ? (item.path ?? '')
        : isActress
        ? (item.title ?? '')
        : '${item.code ?? ''}  ${item.title ?? ''}'.trim();
    final subtitleParts = <String>[
      if (isActress && item.workCount != null)
        l10n.actressWorksCount(item.workCount!),
      if (!isActress && !isPath && (item.actressName?.isNotEmpty ?? false))
        item.actressName!,
      if (item.missingFields.isNotEmpty)
        l10n.dataHealthMissingFields(
          item.missingFields.map((field) => _fieldLabel(l10n, field)).join('、'),
        ),
    ];
    return AppCard(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        key: ValueKey(
          'data-health-issue-${item.workId ?? item.actressId ?? item.path}',
        ),
        dense: true,
        contentPadding: AppLayoutTokens.settingsTilePadding,
        titleAlignment: ListTileTitleAlignment.center,
        title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: subtitleParts.isEmpty
            ? null
            : Text(
                subtitleParts.join(' · '),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
        trailing: isPath ? null : const Icon(Icons.chevron_right, size: 20),
        onTap: isPath ? null : () => _open(item),
      ),
    );
  }

  String _fieldLabel(AppLocalizations l10n, DataHealthMissingField field) =>
      switch (field) {
        DataHealthMissingField.releaseDate => l10n.dataHealthMissingReleaseDate,
        DataHealthMissingField.studio => l10n.studio,
        DataHealthMissingField.publisher => l10n.publisher,
        DataHealthMissingField.series => l10n.series,
        DataHealthMissingField.cardImage => l10n.dataHealthMissingCardImage,
        DataHealthMissingField.detailImage => l10n.dataHealthMissingDetailImage,
        DataHealthMissingField.provenance => l10n.workFieldProvenanceTitle,
      };

  Future<void> _open(DataHealthIssueItem item) async {
    if (_opening) return;
    _opening = true;
    try {
      await _openOnce(item);
    } finally {
      _opening = false;
    }
  }

  Future<void> _openOnce(DataHealthIssueItem item) async {
    final Widget? page;
    if (widget.kind == DataHealthIssueKind.actresses) {
      page = item.actressId == null
          ? null
          : DetailView(db: widget.db, actressId: item.actressId!);
    } else {
      page = item.workId == null
          ? null
          : WorkDetailView(
              db: widget.db,
              workId: item.workId!,
              currentActressId: item.actressId,
            );
    }
    if (page == null) return;
    final destination = page;
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => destination));
    _refresh();
  }

  Future<void> _fillMissing(List<DataHealthIssueItem> items) async {
    final coordinator = widget.coordinator;
    if (coordinator == null || _fillBusy) return;
    final byActress = <int, List<String>>{};
    var skipped = 0;
    for (final item in items) {
      final actressId = item.actressIds.firstOrNull;
      final code = item.code;
      if (actressId == null || code == null || code.isEmpty) {
        skipped++;
      } else {
        byActress.putIfAbsent(actressId, () => []).add(code);
      }
    }
    setState(() => _fillBusy = true);
    var queued = 0;
    try {
      for (final entry in byActress.entries) {
        if (!mounted) return;
        final job = await startCatalogScrape(
          context,
          widget.db,
          coordinator,
          entry.key,
          targetCodes: entry.value,
        );
        if (job != null) queued += entry.value.length;
      }
    } finally {
      if (mounted) setState(() => _fillBusy = false);
    }
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    if (queued > 0) {
      AppSnackBar.showSuccess(
        context,
        [
          l10n.batchFillQueued(queued),
          if (skipped > 0) l10n.dataHealthFillSkipped(skipped),
        ].join('；'),
      );
    } else if (skipped > 0 && byActress.isEmpty) {
      AppSnackBar.showInfo(context, l10n.dataHealthFillSkipped(skipped));
    } else if (byActress.isNotEmpty) {
      AppSnackBar.showError(context, l10n.batchFillFailed);
    }
  }
}
