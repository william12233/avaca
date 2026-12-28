import 'package:flutter/material.dart';

import '../components/adaptive_page_layout.dart';
import '../components/aligned_app_bar_back_button.dart';
import '../components/app_glass_components.dart';
import '../components/app_scaffold.dart';
import '../components/centered_settings_control.dart';
import '../core/app_motion.dart';
import '../core/database.dart';
import '../core/layout.dart';
import '../l10n/app_localizations.dart';
import '../models/data_health.dart';
import '../services/data_health_service.dart';
import '../services/scrape_job_coordinator.dart';
import 'actress_merge_view.dart';
import 'data_health_issue_list_view.dart';
import 'scrape_jobs_view.dart';

class DataHealthView extends StatefulWidget {
  const DataHealthView({super.key, required this.db, this.coordinator});

  final AppDatabase db;
  final ScrapeJobCoordinator? coordinator;

  @override
  State<DataHealthView> createState() => _DataHealthViewState();
}

class _DataHealthViewState extends State<DataHealthView> {
  late final DataHealthService _service;
  late Future<DataHealthSnapshot> _future;
  late Future<int> _duplicateCountFuture;

  @override
  void initState() {
    super.initState();
    _service = DataHealthService(db: widget.db);
    _future = _service.load();
    _duplicateCountFuture = _loadDuplicateCount();
  }

  Future<int> _loadDuplicateCount() async {
    try {
      return (await widget.db.findDuplicateActressCandidates()).length;
    } catch (_) {
      return 0;
    }
  }

  void _refresh() => setState(() {
    _future = _service.load();
    _duplicateCountFuture = _loadDuplicateCount();
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppScaffold(
      appBar: AppBar(
        leading: const AlignedAppBarBackButton(),
        title: Text(l10n.dataHealthTitle),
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
    return FutureBuilder<DataHealthSnapshot>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _loadError(context, tokens);
        }
        final health = snapshot.data;
        if (health == null) {
          return Center(
            child: Text(AppLocalizations.of(context).loadFailedGeneric),
          );
        }
        final l10n = AppLocalizations.of(context);
        return ListView(
          padding: EdgeInsets.only(bottom: tokens.sectionGap * 2),
          children: [
            Text(
              l10n.dataHealthSubtitle,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            if (health.warnings.isNotEmpty) ...[
              const SizedBox(height: AppLayoutTokens.settingsOptionGap),
              _warningCard(context, health.warnings),
            ],
            const SizedBox(height: AppLayoutTokens.settingsOptionGap),
            _metricGrid(context, tokens, [
              _Metric(
                l10n.dataHealthActresses,
                health.actressCount,
                DataHealthIssueKind.actresses,
              ),
              _Metric(
                l10n.dataHealthWorks,
                health.workCount,
                DataHealthIssueKind.works,
              ),
              _Metric(
                l10n.dataHealthStored,
                health.storedWorkCount,
                DataHealthIssueKind.storedWorks,
              ),
              _Metric(
                l10n.dataHealthNotStored,
                health.notStoredWorkCount,
                DataHealthIssueKind.notStoredWorks,
              ),
            ]),
            const SizedBox(height: AppLayoutTokens.settingsOptionGap),
            AppCard(
              margin: EdgeInsets.zero,
              child: Column(
                spacing: AppLayoutTokens.settingsOptionGap,
                children: [
                  _issueTile(
                    context,
                    l10n.dataHealthMetadataIssues,
                    health.metadataWorkCount,
                    DataHealthIssueKind.metadata,
                  ),
                  _issueTile(
                    context,
                    l10n.dataHealthMissingImages,
                    health.missingImageWorkCount,
                    DataHealthIssueKind.missingImages,
                  ),
                  _issueTile(
                    context,
                    l10n.dataHealthMissingProvenance,
                    health.missingProvenanceCount,
                    DataHealthIssueKind.missingProvenance,
                  ),
                  _issueTile(
                    context,
                    l10n.dataHealthPendingDeletions,
                    health.pendingDeletionCount,
                    DataHealthIssueKind.pendingDeletions,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppLayoutTokens.settingsOptionGap),
            AppCard(
              margin: EdgeInsets.zero,
              child: FutureBuilder<int>(
                future: _duplicateCountFuture,
                builder: (context, duplicateSnapshot) {
                  final count = duplicateSnapshot.data ?? 0;
                  return ListTile(
                    key: const Key('data-health-duplicates'),
                    dense: true,
                    contentPadding: AppLayoutTokens.settingsTilePadding,
                    titleAlignment: ListTileTitleAlignment.center,
                    leading: const Icon(Icons.people_outline),
                    title: Text(l10n.duplicateActressesTitle),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('$count'),
                        const SizedBox(width: 4),
                        const Icon(Icons.chevron_right, size: 20),
                      ],
                    ),
                    onTap: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (context) =>
                              DuplicateActressesView(db: widget.db),
                        ),
                      );
                      if (mounted) _refresh();
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: AppLayoutTokens.settingsOptionGap),
            _mapSection(context, l10n.dataHealthJobStates, health.jobCounts),
            const SizedBox(height: AppLayoutTokens.settingsOptionGap),
            _mapSection(
              context,
              l10n.dataHealthSourceErrors,
              health.sourceErrorCounts,
            ),
            const SizedBox(height: AppLayoutTokens.settingsOptionGap),
            _databaseSection(context),
          ],
        );
      },
    );
  }

  Widget _databaseSection(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppCard(
      margin: EdgeInsets.zero,
      child: ExpansionTile(
        key: const Key('data-health-database'),
        tilePadding: AppLayoutTokens.settingsExpansionPadding,
        expansionAnimationStyle: AppMotion.instantIfReduced(context),
        shape: const Border(),
        collapsedShape: const Border(),
        title: Text(l10n.databaseInfoTitle),
        children: [
          Column(
            spacing: AppLayoutTokens.settingsOptionGap,
            children: [
              _healthTile(
                l10n.databaseSchemaVersion,
                widget.db.openedSchemaVersion ?? AppDatabase.schemaVersion,
              ),
              FutureBuilder<DateTime?>(
                future: widget.db.latestSnapshotAt(),
                builder: (context, snapshot) {
                  final at = snapshot.data;
                  return ListTile(
                    dense: true,
                    contentPadding: AppLayoutTokens.settingsTilePadding,
                    titleAlignment: ListTileTitleAlignment.center,
                    title: Text(l10n.databaseLastSnapshot),
                    trailing: CenteredSettingsControl(
                      child: Text(
                        at == null
                            ? l10n.databaseNoSnapshot
                            : _formatSnapshotTime(at),
                      ),
                    ),
                  );
                },
              ),
              if (widget.db.migrationError != null)
                ListTile(
                  dense: true,
                  contentPadding: AppLayoutTokens.settingsTilePadding,
                  titleAlignment: ListTileTitleAlignment.center,
                  leading: Icon(
                    Icons.warning_amber_outlined,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  title: Text(l10n.databaseMigrationFailed),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatSnapshotTime(DateTime at) {
    final local = at.toLocal();
    String two(int value) => value.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)} '
        '${two(local.hour)}:${two(local.minute)}';
  }

  Widget _loadError(BuildContext context, AppLayoutTokens tokens) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: AppCard(
        margin: EdgeInsets.all(tokens.sectionGap),
        child: Padding(
          padding: const EdgeInsets.all(20),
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
        ),
      ),
    );
  }

  Widget _warningCard(BuildContext context, List<String> warnings) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    return AppCard(
      margin: EdgeInsets.zero,
      color: colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          warnings
              .map(
                (warning) => l10n.dataHealthSectionUnavailable(
                  _warningLabel(context, warning),
                ),
              )
              .join('\n'),
        ),
      ),
    );
  }

  String _warningLabel(BuildContext context, String warning) {
    final l10n = AppLocalizations.of(context);
    return switch (warning) {
      'actresses' => l10n.dataHealthActresses,
      'works' => l10n.dataHealthWorks,
      'storedWorks' => l10n.dataHealthStored,
      'pendingDeletions' => l10n.dataHealthPendingDeletions,
      'metadata' => l10n.dataHealthMetadataIssues,
      'images' => l10n.dataHealthMissingImages,
      'provenance' => l10n.dataHealthMissingProvenance,
      'jobStates' => l10n.dataHealthJobStates,
      'sourceErrors' => l10n.dataHealthSourceErrors,
      _ => warning,
    };
  }

  Widget _metricGrid(
    BuildContext context,
    AppLayoutTokens tokens,
    List<_Metric> metrics,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 640 ? 4 : 2;
        final textScale = MediaQuery.textScalerOf(context).scale(1);
        return GridView.count(
          crossAxisCount: columns,
          crossAxisSpacing: tokens.gridGap,
          mainAxisSpacing: tokens.gridGap,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          // Cell height grows with text scale instead of clipping the
          // label/value column at large font sizes.
          mainAxisExtent: 86 * textScale.clamp(1.0, 2.0),
          children: metrics
              .map(
                (metric) => AppCard(
                  margin: EdgeInsets.zero,
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: ValueKey('data-health-metric-${metric.kind.name}'),
                    onTap: metric.value > 0
                        ? () => _openIssues(context, metric.kind, metric.label)
                        : null,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            metric.label,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${metric.value}',
                                  style: Theme.of(
                                    context,
                                  ).textTheme.headlineSmall,
                                ),
                              ),
                              if (metric.value > 0)
                                const Icon(Icons.chevron_right, size: 20),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              )
              .toList(),
        );
      },
    );
  }

  Future<void> _openIssues(
    BuildContext context,
    DataHealthIssueKind kind,
    String title,
  ) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DataHealthIssueListView(
          db: widget.db,
          kind: kind,
          title: title,
          coordinator: widget.coordinator,
        ),
      ),
    );
    if (mounted) _refresh();
  }

  Widget _issueTile(
    BuildContext context,
    String label,
    int value,
    DataHealthIssueKind kind,
  ) => ListTile(
    key: ValueKey('data-health-issue-tile-${kind.name}'),
    dense: true,
    contentPadding: AppLayoutTokens.settingsTilePadding,
    titleAlignment: ListTileTitleAlignment.center,
    title: Text(label),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('$value'),
        if (value > 0) ...[
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right, size: 20),
        ],
      ],
    ),
    onTap: value > 0 ? () => _openIssues(context, kind, label) : null,
  );

  Widget _healthTile(String label, int value) => ListTile(
    dense: true,
    contentPadding: AppLayoutTokens.settingsTilePadding,
    titleAlignment: ListTileTitleAlignment.center,
    title: Text(label),
    trailing: CenteredSettingsControl(child: Text('$value')),
  );

  Widget _mapTile(BuildContext context, MapEntry<String, int> entry) {
    final coordinator = widget.coordinator;
    return ListTile(
      dense: true,
      contentPadding: AppLayoutTokens.settingsTilePadding,
      titleAlignment: ListTileTitleAlignment.center,
      title: Text(entry.key),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('${entry.value}'),
          if (coordinator != null) ...[
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right, size: 20),
          ],
        ],
      ),
      onTap: coordinator == null
          ? null
          : () async {
              await Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      ScrapeJobsView(db: widget.db, coordinator: coordinator),
                ),
              );
              if (mounted) _refresh();
            },
    );
  }

  Widget _mapSection(
    BuildContext context,
    String title,
    Map<String, int> values,
  ) {
    return AppCard(
      margin: EdgeInsets.zero,
      child: ExpansionTile(
        tilePadding: AppLayoutTokens.settingsExpansionPadding,
        expansionAnimationStyle: AppMotion.instantIfReduced(context),
        shape: const Border(),
        collapsedShape: const Border(),
        title: Text(title),
        children: [
          Column(
            spacing: AppLayoutTokens.settingsOptionGap,
            children: values.isEmpty
                ? [const ListTile(title: Text('—'))]
                : values.entries
                      .map((entry) => _mapTile(context, entry))
                      .toList(),
          ),
        ],
      ),
    );
  }
}

class _Metric {
  const _Metric(this.label, this.value, this.kind);
  final String label;
  final int value;
  final DataHealthIssueKind kind;
}
