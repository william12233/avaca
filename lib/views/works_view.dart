import 'dart:async';

import 'package:flutter/foundation.dart';

import '../components/frame_image.dart';
import 'package:flutter/material.dart';

import '../components/adaptive_page_layout.dart';
import '../components/aligned_app_bar_back_button.dart';
import '../components/perverzija_credit.dart';
import '../components/app_glass_components.dart';
import '../components/app_glass_menus.dart';
import '../components/app_scaffold.dart';
import '../components/app_snackbar.dart';
import '../components/javbus_verification_dialog.dart';
import '../components/local_work_image.dart';
import '../controllers/works_controller.dart';
import '../core/app_appearance.dart';
import '../core/app_motion.dart';
import '../core/database.dart';
import '../core/layout.dart';
import '../core/shapes.dart';
import '../l10n/app_localizations.dart';
import '../models/scrape_source_settings.dart';
import '../models/work_scrape_options.dart';
import '../models/work_storage.dart';
import '../services/avbase/avbase_client.dart';
import '../services/avbase/avbase_scrape_source.dart';
import '../services/avbase/avbase_transport.dart';
import '../services/avwiki/avwiki_client.dart';
import '../services/avwiki/avwiki_scrape_source.dart';
import '../services/avwiki/avwiki_transport.dart';
import '../services/javbus/javbus_client.dart';
import '../services/javbus/javbus_scrape_source.dart';
import '../services/javbus/javbus_verification.dart';
import '../services/javbus/work_image_downloader.dart';
import '../services/javbus/work_image_policy.dart';
import '../services/scrape/scrape_models.dart';
import '../services/scrape/scrape_source.dart';
import '../services/scrape/scrape_source_registry.dart';
import '../services/scrape_job_coordinator.dart';
import '../services/works_scrape_service.dart';
import '../services/website_session_manager.dart';
import '../services/website_verification.dart';
import '../controllers/settings_controller.dart';
import 'catalog_scrape_flow.dart';
import 'work_detail_view.dart';

part 'works_batch_dialogs.dart';
part 'works_card.dart';
part 'works_scrape_dialogs.dart';

typedef WorksScrapeExecutor =
    Future<WorksScrapeResult> Function(
      WorkScrapeOptions options,
      WorksScrapeCancellationToken token,
      void Function(WorksScrapeProgress progress) onProgress,
    );

enum _WorksMenuAction {
  search,
  scrape,
  jobs,
  filterStored,
  filterNotStored,
  filterAll,
}

class WorksView extends StatefulWidget {
  const WorksView({
    super.key,
    required this.db,
    required this.actressId,
    this.scrapeExecutor,
    this.scrapeJobCoordinator,
  });

  final AppDatabase db;
  final int actressId;
  final WorksScrapeExecutor? scrapeExecutor;
  final ScrapeJobCoordinator? scrapeJobCoordinator;

  @override
  State<WorksView> createState() => _WorksViewState();
}

class _WorksViewState extends State<WorksView> {
  late final WorksController controller;

  late final Future<void> initFuture;

  final selectedWorkIds = <int>{};
  final searchTextController = TextEditingController();
  final searchFocusNode = FocusNode();

  var deletionBusy = false;
  var batchBusy = false;
  var searchOpen = false;
  Timer? _scrapeReloadTimer;
  int _lastWorkDataRevision = 0;
  late final SettingsController settingsController;

  @override
  void initState() {
    super.initState();

    controller = WorksController(db: widget.db, actressId: widget.actressId);

    settingsController = SettingsController(db: widget.db);

    initFuture = controller.init();

    settingsController.loadFromPrefs();

    controller.addListener(_handleControllerChanged);

    settingsController.addListener(_handleSettingsChanged);

    final coordinator = widget.scrapeJobCoordinator;
    if (coordinator != null) {
      _lastWorkDataRevision = coordinator.workDataRevision;
      coordinator.addListener(_handleScrapeJobChanged);
    }
  }

  @override
  void dispose() {
    controller.removeListener(_handleControllerChanged);

    settingsController.removeListener(_handleSettingsChanged);

    _scrapeReloadTimer?.cancel();
    widget.scrapeJobCoordinator?.removeListener(_handleScrapeJobChanged);

    settingsController.dispose();

    searchTextController.dispose();
    searchFocusNode.dispose();

    controller.dispose();

    super.dispose();
  }

  void _handleControllerChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _handleSettingsChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _handleScrapeJobChanged() {
    final coordinator = widget.scrapeJobCoordinator;
    if (!mounted || coordinator == null) return;
    final revision = coordinator.workDataRevision;
    if (revision <= _lastWorkDataRevision) return;
    _lastWorkDataRevision = revision;
    _scrapeReloadTimer ??= Timer(const Duration(milliseconds: 120), () {
      _scrapeReloadTimer = null;
      if (mounted) unawaited(controller.reloadWorks());
    });
  }

  bool get isSelecting => selectedWorkIds.isNotEmpty;

  void _clearSelection() {
    if (selectedWorkIds.isEmpty || !mounted) {
      return;
    }

    setState(selectedWorkIds.clear);
  }

  void _handleBack() {
    if (isSelecting) {
      _clearSelection();

      return;
    }

    if (searchOpen) {
      _closeSearch();

      return;
    }

    Navigator.of(context).pop();
  }

  void _openSearch() {
    if (searchOpen || !mounted) {
      return;
    }

    setState(() => searchOpen = true);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && searchOpen) {
        searchFocusNode.requestFocus();
      }
    });
  }

  void _closeSearch() {
    if (!searchOpen) {
      return;
    }

    searchFocusNode.unfocus();
    searchTextController.clear();
    controller.changeSearch('');

    if (mounted) {
      setState(() => searchOpen = false);
    }
  }

  void _toggleSelection(Map<String, Object?> work) {
    if (deletionBusy || batchBusy) {
      return;
    }

    final workId = work['id'];

    if (workId is! int) {
      return;
    }

    setState(() {
      if (!selectedWorkIds.add(workId)) {
        selectedWorkIds.remove(workId);
      }
    });
  }

  List<Map<String, Object?>> get _selectedWorks => controller.works
      .where((work) => selectedWorkIds.contains(work['id']))
      .toList(growable: false);

  Future<void> _openBatchStorage() async {
    if (batchBusy || selectedWorkIds.isEmpty) return;
    final patch = await showDialog<WorkStoragePatch>(
      context: context,
      animationStyle: AppMotion.instantIfReduced(context),
      builder: (dialogContext) =>
          _BatchStorageDialog(count: selectedWorkIds.length),
    );
    if (patch == null || patch.isEmpty || !mounted) return;
    setState(() => batchBusy = true);
    int? updated;
    try {
      updated = await widget.db.updateWorksStorageBatch(
        workIds: selectedWorkIds.toList(growable: false),
        patch: patch,
      );
      await controller.reloadWorks();
    } catch (_) {
      updated = null;
    }
    if (!mounted) return;
    setState(() {
      batchBusy = false;
      if (updated != null) selectedWorkIds.clear();
    });
    final l10n = AppLocalizations.of(context);
    if (updated == null) {
      AppSnackBar.showError(context, l10n.batchStorageFailed);
    } else {
      AppSnackBar.showSuccess(context, l10n.batchStorageDone(updated));
    }
  }

  Future<void> _queueBatchFillMissing() async {
    if (batchBusy || selectedWorkIds.isEmpty) return;
    final codes = _selectedWorks
        .map((work) => work['code']?.toString().trim() ?? '')
        .where((code) => code.isNotEmpty)
        .toList(growable: false);
    if (codes.isEmpty) return;
    final coordinator = widget.scrapeJobCoordinator;
    if (coordinator == null) {
      // Legacy executor path (tests / no coordinator): same targeted,
      // fill-missing-only options through the direct scrape runner.
      WorkScrapeOptions options;
      try {
        options = WorkScrapeOptions.decode(
          await widget.db.getSetting('works_scrape_options'),
        );
      } catch (_) {
        options = const WorkScrapeOptions();
      }
      if (!mounted) return;
      setState(selectedWorkIds.clear);
      await _runScrape(
        options.copyWith(
          syncDetails: false,
          scrapeAliases: false,
          fillMissingOnly: true,
          selectedCategories: const [],
          retryWorkCodes: codes,
        ),
      );
      return;
    }
    setState(() => batchBusy = true);
    final job = await startCatalogScrape(
      context,
      widget.db,
      coordinator,
      widget.actressId,
      targetCodes: codes,
    );
    if (!mounted) return;
    setState(() {
      batchBusy = false;
      if (job != null) selectedWorkIds.clear();
    });
    if (job != null) {
      AppSnackBar.showSuccess(
        context,
        AppLocalizations.of(context).batchFillQueued(codes.length),
      );
    }
  }

  Future<void> _openDeleteConfirmation() async {
    if (deletionBusy || selectedWorkIds.isEmpty) {
      return;
    }

    final l10n = AppLocalizations.of(context);

    final confirmed = await showDialog<bool>(
      context: context,
      animationStyle: AppMotion.instantIfReduced(context),

      barrierDismissible: false,

      builder: (dialogContext) => appAlertDialog(
        dialogContext,
        key: const Key('works-delete-confirm'),

        title: Text(l10n.deleteWorksTitle),

        content: Text(l10n.deleteWorksWarning),

        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),

            child: Text(l10n.cancel),
          ),

          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),

            style: FilledButton.styleFrom(
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,

              backgroundColor: Theme.of(dialogContext).colorScheme.error,
            ),

            child: Text(l10n.confirmDelete),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await _deleteSelectedWorks();
    }
  }

  Future<void> _deleteSelectedWorks() async {
    if (deletionBusy || selectedWorkIds.isEmpty) {
      return;
    }

    final requested = selectedWorkIds.toList(growable: false);

    setState(() => deletionBusy = true);

    WorkDeletionReport? report;

    Object? error;

    try {
      report = await widget.db.deleteWorksWithReport(requested);

      if (report.databaseCommitted) {
        for (final imagePath in report.cacheEvictionPaths) {
          evictFrameFileImage(imagePath);
        }

        await controller.reloadWorks();
      }
    } catch (caught) {
      error = caught;
    }

    if (!mounted) {
      return;
    }

    setState(() {
      deletionBusy = false;

      if (report?.databaseCommitted == true) {
        selectedWorkIds.clear();
      }
    });

    final failed = error != null || report?.databaseCommitted != true;

    final message = failed
        ? AppLocalizations.of(context).deleteFailed
        : AppLocalizations.of(context).worksDeleted(report!.deletedWorkRows);

    if (failed) {
      AppSnackBar.showError(context, message);
    } else {
      AppSnackBar.showSuccess(context, message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: initFuture,

      builder: (context, snapshot) {
        return PopScope(
          canPop: !isSelecting && !searchOpen && !deletionBusy && !batchBusy,

          onPopInvokedWithResult: (didPop, result) {
            if (!didPop && isSelecting) {
              _clearSelection();
            } else if (!didPop && searchOpen) {
              _closeSearch();
            }
          },

          child: AppScaffold(
            appBar: AppBar(
              leading: AlignedAppBarBackButton(onPressed: _handleBack),

              title: Text(
                isSelecting
                    ? AppLocalizations.of(
                        context,
                      ).worksSelectedCount(selectedWorkIds.length)
                    : _buildTitle(context),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),

              actions: [
                if (isSelecting)
                  IconButton(
                    key: const Key('works-selection-close'),
                    tooltip: AppLocalizations.of(context).close,
                    onPressed: deletionBusy || batchBusy
                        ? null
                        : _clearSelection,
                    icon: const Icon(Icons.close),
                  )
                else
                  _buildOverflowMenu(),
              ],
            ),

            bottomNavigationBar: isSelecting
                ? _buildSelectionBar(context)
                : null,

            body: AdaptivePageLayout(
              padding: EdgeInsets.zero,
              compactBuilder: (context, tokens) =>
                  _buildWorksContent(context, tokens),
              expandedBuilder: (context, tokens) =>
                  _buildWorksContent(context, tokens),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSelectionBar(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final busy = deletionBusy || batchBusy;
    final colorScheme = Theme.of(context).colorScheme;
    Widget action({
      required Key key,
      required IconData icon,
      required String label,
      required VoidCallback? onPressed,
      Color? foreground,
    }) {
      return Expanded(
        child: TextButton.icon(
          key: key,
          onPressed: onPressed,
          style: TextButton.styleFrom(
            foregroundColor: foreground,
            visualDensity: const VisualDensity(vertical: -1),
            padding: const EdgeInsets.symmetric(horizontal: 4),
          ),
          icon: Icon(icon, size: 20),
          label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      );
    }

    return SafeArea(
      top: false,
      child: Material(
        color: colorScheme.surfaceContainerHigh,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              action(
                key: const Key('works-batch-storage-action'),
                icon: Icons.bookmark_outline,
                label: l10n.batchStorage,
                onPressed: busy ? null : _openBatchStorage,
              ),
              action(
                key: const Key('works-batch-fill-action'),
                icon: Icons.manage_search,
                label: l10n.batchFillMissing,
                onPressed: busy ? null : _queueBatchFillMissing,
              ),
              action(
                key: const Key('works-delete-action'),
                icon: Icons.delete_outline,
                label: l10n.deleteWorks,
                foreground: colorScheme.error,
                onPressed: busy ? null : _openDeleteConfirmation,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOverflowMenu() {
    final l10n = AppLocalizations.of(context);
    final enabled = controller.status == WorksLoadStatus.loaded;

    return AppPopupMenuButton<_WorksMenuAction>(
      popUpAnimationStyle: AppMotion.instantIfReduced(context),
      key: const Key('works-overflow-menu'),
      icon: const Icon(Icons.more_vert),
      onSelected: (action) {
        switch (action) {
          case _WorksMenuAction.search:
            _openSearch();
          case _WorksMenuAction.scrape:
            _openScrapeSettings();
          case _WorksMenuAction.jobs:
            Navigator.of(context).pushNamed('/scrape-jobs');
          case _WorksMenuAction.filterStored:
            controller.changeStorageFilter(WorkStorageFilter.stored);
          case _WorksMenuAction.filterNotStored:
            controller.changeStorageFilter(WorkStorageFilter.notStored);
          case _WorksMenuAction.filterAll:
            controller.changeStorageFilter(WorkStorageFilter.all);
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem<_WorksMenuAction>(
          key: const Key('works-search-menu-item'),
          value: _WorksMenuAction.search,
          enabled: enabled,
          child: Row(
            children: [
              const Icon(Icons.search),
              const SizedBox(width: 12),
              Text(l10n.searchWorks),
            ],
          ),
        ),
        PopupMenuItem<_WorksMenuAction>(
          key: const Key('works-scrape-menu-item'),
          value: _WorksMenuAction.scrape,
          enabled: enabled,
          child: Row(
            children: [
              const Icon(Icons.manage_search),
              const SizedBox(width: 12),
              Text(l10n.scrapeWorks),
            ],
          ),
        ),
        PopupMenuItem<_WorksMenuAction>(
          key: const Key('works-scrape-jobs-menu-item'),
          value: _WorksMenuAction.jobs,
          child: Row(
            children: [
              const Icon(Icons.queue_play_next_outlined),
              const SizedBox(width: 12),
              Text(l10n.scrapeJobsTitle),
            ],
          ),
        ),
        const PopupMenuDivider(),
        PopupMenuItem<_WorksMenuAction>(
          key: const Key('works-filter-stored-menu-item'),
          value: _WorksMenuAction.filterStored,
          enabled: enabled,
          child: _buildStorageFilterMenuRow(
            l10n.workStorageFilterStored,
            WorkStorageFilter.stored,
            Icons.bookmark,
          ),
        ),
        PopupMenuItem<_WorksMenuAction>(
          key: const Key('works-filter-not-stored-menu-item'),
          value: _WorksMenuAction.filterNotStored,
          enabled: enabled,
          child: _buildStorageFilterMenuRow(
            l10n.workStorageFilterNotStored,
            WorkStorageFilter.notStored,
            Icons.bookmark_border,
          ),
        ),
        PopupMenuItem<_WorksMenuAction>(
          key: const Key('works-filter-all-menu-item'),
          value: _WorksMenuAction.filterAll,
          enabled: enabled,
          child: _buildStorageFilterMenuRow(
            l10n.workStorageFilterAll,
            WorkStorageFilter.all,
            Icons.video_library_outlined,
          ),
        ),
      ],
    );
  }

  Widget _buildStorageFilterMenuRow(
    String label,
    WorkStorageFilter filter,
    IconData icon,
  ) {
    final selected = controller.storageFilter == filter;
    return Row(
      children: [
        Icon(icon),
        const SizedBox(width: 12),
        Expanded(child: Text(label)),
        if (selected) const Icon(Icons.check, size: 18),
      ],
    );
  }

  Widget _buildWorksContent(BuildContext context, AppLayoutTokens tokens) {
    return Column(
      children: [
        _buildSearchBar(tokens),
        Expanded(child: _buildBody(context, tokens)),
      ],
    );
  }

  Widget _buildSearchBar(AppLayoutTokens tokens) {
    final isOpen = searchOpen;
    final l10n = AppLocalizations.of(context);

    return AnimatedContainer(
      duration: AppMotion.duration(context, const Duration(milliseconds: 250)),
      curve: Curves.decelerate,
      height: isOpen ? 55 : 0,
      margin: EdgeInsets.only(
        left: tokens.gridPadding.left + 5,
        right: tokens.gridPadding.right + 5,
        top: isOpen ? tokens.gridGap : 0,
        bottom: isOpen ? tokens.gridGap : 0,
      ),
      child: AppSurfaceMaterial(
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppShapeTokens.pillRadius),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppShapeTokens.pillRadius),
          onTap: searchFocusNode.requestFocus,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                const Icon(Icons.search),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    key: const Key('works-search-field'),
                    controller: searchTextController,
                    focusNode: searchFocusNode,
                    decoration: InputDecoration(
                      hintText: l10n.workCodeSearchHint,
                      isDense: true,
                      filled: false,
                      fillColor: Colors.transparent,
                      hoverColor: Colors.transparent,
                      contentPadding: EdgeInsets.zero,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                      errorBorder: InputBorder.none,
                      focusedErrorBorder: InputBorder.none,
                    ),
                    onChanged: controller.changeSearch,
                  ),
                ),
                IconButton(
                  key: const Key('works-search-close'),
                  tooltip: l10n.close,
                  onPressed: _closeSearch,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _buildTitle(BuildContext context) {
    if (controller.status == WorksLoadStatus.loaded &&
        controller.actressName.isNotEmpty) {
      return AppLocalizations.of(
        context,
      ).actressWorksTitle(controller.actressName);
    }

    return AppLocalizations.of(context).works;
  }

  Widget _buildBody(BuildContext context, AppLayoutTokens tokens) {
    return switch (controller.status) {
      WorksLoadStatus.loading => const Center(
        child: CircularProgressIndicator(),
      ),

      WorksLoadStatus.error => Center(
        child: Text(AppLocalizations.of(context).loadFailedGeneric),
      ),

      WorksLoadStatus.notFound => Center(
        child: Text(AppLocalizations.of(context).dataNotFound),
      ),

      WorksLoadStatus.loaded => _buildLoadedBody(context, tokens),
    };
  }

  Widget _buildLoadedBody(BuildContext context, AppLayoutTokens tokens) {
    if (controller.works.isEmpty) {
      return Center(child: Text(AppLocalizations.of(context).noWorks));
    }

    final visibleWorks = controller.visibleWorks;

    if (visibleWorks.isEmpty) {
      return Center(child: Text(AppLocalizations.of(context).noMatchingWorks));
    }

    final grid = _buildWorksGrid(tokens, visibleWorks);
    if (!visibleWorks.any((work) => PerverzijaCredit.isWork(work['code']))) {
      return grid;
    }
    return Column(
      children: [
        Expanded(child: grid),
        const PerverzijaCredit(),
      ],
    );
  }

  Widget _buildWorksGrid(
    AppLayoutTokens tokens,
    List<Map<String, Object?>> works,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isSmall = settingsController.worksPageSize == WorksPageSize.small;

        final geometry = tokens.gridGeometry(
          availableWidth: constraints.maxWidth,

          minItemWidth: isSmall
              ? tokens.workCardSmallMinWidth
              : tokens.workCardMinWidth,

          maxItemWidth: isSmall
              ? tokens.workCardSmallMaxWidth
              : tokens.workCardMaxWidth,

          itemCount: works.length,

          // Works cards should use the available width naturally. The
          // generic geometry still protects other grids with their own
          // maxUsefulColumns values, but a fixed 4/6 cap leaves artificial
          // rails on wide Works pages when there are enough items.
          maxUsefulColumns: works.length,
        );

        return Align(
          alignment: Alignment.topCenter,

          child: SizedBox(
            width: geometry.railWidth,

            height: constraints.maxHeight,

            child: GridView.builder(
              padding: EdgeInsets.fromLTRB(
                0,

                tokens.sectionGap,

                0,

                tokens.sectionGap * 1.5,
              ),

              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: geometry.columns,

                crossAxisSpacing: tokens.gridGap,

                mainAxisSpacing: tokens.sectionGap,

                childAspectRatio: 0.54,
              ),

              itemCount: works.length,

              itemBuilder: (context, index) {
                final work = works[index];

                final workId = work['id'];

                final selected =
                    workId is int && selectedWorkIds.contains(workId);

                return KeyedSubtree(
                  key: selected ? Key('work-card-selected-$workId') : null,

                  child: _WorkCard(
                    key: Key('work-card-$workId'),

                    work: work,
                    cardRadius: tokens.cardRadius,

                    selected: selected,

                    onTap: () {
                      if (isSelecting) {
                        _toggleSelection(work);
                      } else {
                        _openWorkDetail(work);
                      }
                    },

                    onLongPress: () => _toggleSelection(work),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Future<void> _openWorkDetail(Map<String, Object?> work) async {
    final workId = work['id'];

    if (workId is! int) {
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => WorkDetailView(
          db: widget.db,
          workId: workId,
          currentActressId: widget.actressId,
        ),
      ),
    );

    if (mounted) {
      await controller.reloadWorks();
    }
  }

  Future<void> _openScrapeSettings() async {
    WorkScrapeOptions options;

    try {
      options = WorkScrapeOptions.decode(
        await widget.db.getSetting('works_scrape_options'),
      );
    } catch (_) {
      options = const WorkScrapeOptions();
    }

    if (!mounted) {
      return;
    }

    final coordinator = widget.scrapeJobCoordinator;
    if (coordinator != null) {
      final job = await startCatalogScrape(
        context,
        widget.db,
        coordinator,
        widget.actressId,
      );
      if (!mounted || job == null) return;
      await Navigator.of(context).pushNamed('/scrape-job/${job.id}');
      if (mounted) await controller.init();
      return;
    }

    await _runScrape(options);
  }

  Future<void> _runScrape(WorkScrapeOptions options) async {
    final token = WorksScrapeCancellationToken();

    final progress = ValueNotifier<WorksScrapeProgress?>(null);

    final executor = widget.scrapeExecutor ?? _defaultScrapeExecutor;

    NavigatorState? progressNavigator;

    Route<void>? progressRoute;

    final dialog = showDialog<void>(
      context: context,
      animationStyle: AppMotion.instantIfReduced(context),

      barrierDismissible: false,

      builder: (dialogContext) {
        progressNavigator = Navigator.of(dialogContext);

        progressRoute = ModalRoute.of(dialogContext);

        return PopScope(
          canPop: false,

          child: _ScrapeProgressDialog(
            progress: progress,

            actressName: controller.actressName,

            onCancel: token.cancel,
          ),
        );
      },
    );

    await WidgetsBinding.instance.endOfFrame;

    WorksScrapeResult? result;

    Object? scrapeError;

    try {
      result = await executor(
        options,

        token,

        (value) => progress.value = value,
      );

      await controller.reloadWorks();
    } catch (error) {
      scrapeError = error;
    } finally {
      final route = progressRoute;

      if (route != null && route.isActive) {
        progressNavigator?.removeRoute(route);
      }

      await dialog;

      progress.dispose();
    }

    if (!mounted) {
      return;
    }

    final l10n = AppLocalizations.of(context);

    final completedResult = result;

    if (scrapeError != null || completedResult == null) {
      await _showScrapeResultDialog(l10n.scrapeFailed);

      return;
    }

    final cancelled = completedResult.cancelled;

    final notices = <String>[];
    if (!cancelled) {
      switch (completedResult.actressImageStatus) {
        case ActressImageSyncStatus.unavailable:
          notices.add(l10n.scrapeAvatarUnavailable);
        case ActressImageSyncStatus.downloadFailed:
        case ActressImageSyncStatus.databaseFailed:
          notices.add(l10n.scrapeAvatarFailed);
        case ActressImageSyncStatus.notRequested:
        case ActressImageSyncStatus.kept:
        case ActressImageSyncStatus.replaced:
          break;
      }
    }

    final hasNoChanges =
        !cancelled &&
        completedResult.saved == 0 &&
        completedResult.excluded == 0 &&
        completedResult.failed == 0 &&
        completedResult.imageFailures.isEmpty;
    if (hasNoChanges) {
      notices.add(l10n.scrapeZeroResults);
    } else if (completedResult.partialSuccess && !cancelled) {
      notices.add(l10n.scrapePartial);
    }

    await _showScrapeResultDialog(
      notices.isEmpty ? null : notices.join(' '),
      result: completedResult,
    );
  }

  Future<void> _showScrapeResultDialog(
    String? notice, {
    WorksScrapeResult? result,
  }) async {
    if (!mounted) {
      return;
    }
    await showDialog<void>(
      context: context,
      animationStyle: AppMotion.instantIfReduced(context),
      barrierDismissible: false,
      builder: (dialogContext) => PopScope(
        canPop: false,
        child: _ScrapeResultDialog(notice: notice, result: result),
      ),
    );
  }

  Future<WorksScrapeResult> _defaultScrapeExecutor(
    WorkScrapeOptions options,
    WorksScrapeCancellationToken token,
    void Function(WorksScrapeProgress progress) onProgress,
  ) async {
    ScrapeSourceSettings sourceSettings;
    try {
      sourceSettings = ScrapeSourceSettings.decode(
        await widget.db.getSetting(scrapeSourceSettingsKey),
      );
    } catch (_) {
      sourceSettings = const ScrapeSourceSettings();
    }

    final requestedSourceIds = <ScrapeSourceId>{
      sourceSettings.actressDetailsSource,
      if (options.syncDetails ||
          options.replacesActressImageFor(ScrapeWorksGroup.japanese))
        ?sourceSettings.fallbackActressDetailsSource,
      ...ScrapeSourceRegistry.resolveWorksSources(sourceSettings.worksSources),
    };
    final categoryEvidenceSources = options.selectedCategories.isEmpty
        ? const <ScrapeSourceId>[]
        : ScrapeSourceRegistry.categoryEvidenceSources;
    requestedSourceIds.addAll(categoryEvidenceSources);
    if (options.scrapeAliases) {
      requestedSourceIds.add(sourceSettings.aliasSource);
    }
    final configuredSources = <ScrapeSourceId, ScrapeSource>{};
    final websiteAccess = WebsiteSessionManager.forDatabase(widget.db).forSite;
    HttpJavBusTransport? javBusTransport;
    HttpAvBaseTransport? avbaseTransport;
    AvBaseClient? avbaseClient;

    if (requestedSourceIds.contains(ScrapeSourceId.javbus)) {
      String? initialCookies;
      try {
        initialCookies = await widget.db.getSetting('javbus_cookies');
      } catch (_) {
        initialCookies = null;
      }
      javBusTransport = HttpJavBusTransport(
        initialCookieHeader: initialCookies,
        verificationHandler: _showJavBusVerification,
        websiteAccess: websiteAccess(WebsiteVerificationSite.javbus),
      );
      configuredSources[ScrapeSourceId.javbus] = JavBusScrapeSource(
        JavBusClient(transport: javBusTransport),
      );
    }
    if (requestedSourceIds.contains(ScrapeSourceId.avbase)) {
      avbaseTransport = HttpAvBaseTransport(
        websiteAccess: websiteAccess(WebsiteVerificationSite.avbase),
      );
      avbaseClient = AvBaseClient(transport: avbaseTransport);
      configuredSources[ScrapeSourceId.avbase] = AvBaseScrapeSource(
        avbaseClient,
      );
    }
    if (requestedSourceIds.contains(ScrapeSourceId.avwiki)) {
      final transport = HttpAvWikiTransport(
        websiteAccess: websiteAccess(WebsiteVerificationSite.avwiki),
      );
      final client = AvWikiClient(transport: transport);
      configuredSources[ScrapeSourceId.avwiki] = AvWikiScrapeSource(client);
    }

    final detailsImageDownloader =
        switch (sourceSettings.actressDetailsSource) {
          ScrapeSourceId.javbus => HttpActressImageDownloader(
            authenticatedTransport: javBusTransport,
          ),
          ScrapeSourceId.avbase ||
          ScrapeSourceId.avwiki => HttpActressImageDownloader(
            transport: HttpBinaryTransport(
              allowedHosts: const {'pics.dmm.co.jp'},
              maxBytes: 5 * 1024 * 1024,
            ),
          ),
          ScrapeSourceId.fc2db ||
          ScrapeSourceId.fc2cmadb ||
          ScrapeSourceId.perverzija ||
          ScrapeSourceId.adultEmbed ||
          ScrapeSourceId.stashdb => HttpActressImageDownloader(),
        };
    final service = WorksScrapeService(
      db: widget.db,
      sources: configuredSources,
      actressImageDownloader: detailsImageDownloader,
      categoryEvidenceSources: categoryEvidenceSources,
    );

    try {
      return await service.scrape(
        actressId: widget.actressId,

        actressName: controller.actressName,

        aliases: controller.actressAliases,
        options: options,
        sourceSettings: sourceSettings,
        cancellationToken: token,
        onProgress: onProgress,
      );
    } finally {
      if (javBusTransport != null && javBusTransport.cookieHeader.isNotEmpty) {
        try {
          await widget.db.setSetting(
            'javbus_cookies',
            javBusTransport.cookieHeader,
          );
        } catch (_) {
          // Cookie 儲存失敗不應遮蔽原始刮削結果。
        }
      }

      service.close();
    }
  }

  Future<Map<String, String>?> _showJavBusVerification(
    JavBusVerificationChallenge challenge,
  ) {
    if (!mounted) {
      return Future.value(null);
    }

    return showDialog<Map<String, String>>(
      context: context,
      animationStyle: AppMotion.instantIfReduced(context),

      barrierDismissible: false,

      builder: (context) => JavBusVerificationDialog(challenge: challenge),
    );
  }
}
