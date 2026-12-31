import 'dart:async';

import 'package:flutter/material.dart';

import '../components/perverzija_credit.dart';

import 'package:avaca/l10n/app_localizations.dart';

import '../components/adaptive_page_layout.dart';
import '../components/actress_card.dart';
import '../components/frame_image.dart';
import '../components/local_work_image.dart';
import '../components/app_glass_components.dart';
import '../components/app_scaffold.dart';
import '../components/new_work_tracking_icon_button.dart';
import '../components/random_work_dialog.dart';
import '../controllers/home_controller.dart';
import '../controllers/settings_controller.dart';
import '../core/app_motion.dart';
import '../core/database.dart';
import '../core/layout.dart';
import '../core/shapes.dart';
import '../models/actress_label.dart';
import '../models/global_search.dart';
import '../models/new_work_tracking.dart';
import '../services/new_work_tracking_controller.dart';
import 'new_work_inbox_view.dart';
import 'work_detail_view.dart';

/// 首頁畫面。
///
/// 負責顯示收藏資料、搜尋列、篩選排序選單，以及導向新增、設定與詳細頁。
class HomeView extends StatefulWidget {
  const HomeView({
    super.key,
    required this.db,
    this.settingsController,
    this.trackingController,
  });

  final AppDatabase db;
  final SettingsController? settingsController;

  /// Manual new-work tracking entry point. Null in previews/tests that do
  /// not exercise it, which hides the tracking icon.
  final NewWorkTrackingController? trackingController;

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  late final HomeController controller;
  late Future<List<Map<String, Object?>>> galleryFuture;

  final TextEditingController searchTextController = TextEditingController();
  final FocusNode searchFocusNode = FocusNode();

  Timer? _searchDebounce;
  String _activeSearchQuery = '';
  Future<GlobalSearchResults>? _searchFuture;

  @override
  void initState() {
    super.initState();
    controller = HomeController(db: widget.db);
    galleryFuture = controller.getGalleryData();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    searchTextController.dispose();
    searchFocusNode.dispose();
    super.dispose();
  }

  void refreshGallery() {
    setState(() {
      galleryFuture = controller.getGalleryData();
    });
  }

  Future<void> toggleSearch() async {
    final state = controller.toggleSearch();

    searchTextController.text = state.searchValue;
    if (!state.isOpen) {
      _searchDebounce?.cancel();
      _activeSearchQuery = '';
      _searchFuture = null;
    }

    setState(() {});

    if (state.isOpen) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      if (mounted) {
        searchFocusNode.requestFocus();
      }
    }

    if (state.refreshGallery) {
      refreshGallery();
    }
  }

  void onSearchChange(String value) {
    controller.changeSearch(value);
    _searchDebounce?.cancel();
    final query = value.trim();
    if (query.isEmpty) {
      setState(() {
        _activeSearchQuery = '';
        _searchFuture = null;
      });
      return;
    }
    // Rebuild for the clear button, then search once typing pauses.
    setState(() {});
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) _runSearch(query);
    });
  }

  void _runSearch(String query) {
    setState(() {
      _activeSearchQuery = query;
      _searchFuture = controller.searchCollection(query);
    });
  }

  void _clearSearch() {
    searchTextController.clear();
    onSearchChange('');
    searchFocusNode.requestFocus();
  }

  Future<void> _openSearchWork(WorkSearchHit work) async {
    _dismissKeyboard();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WorkDetailView(db: widget.db, workId: work.id),
      ),
    );
    if (!mounted) return;
    refreshGallery();
    if (_activeSearchQuery.isNotEmpty) _runSearch(_activeSearchQuery);
  }

  Future<void> _openRandomWork() async {
    _dismissKeyboard();
    final storedOnly = widget.settingsController?.randomWorkStoredOnly ?? false;
    final workFuture = widget.db.getRandomWork(storedOnly: storedOnly);
    await showDialog<void>(
      context: context,
      animationStyle: AppMotion.instantIfReduced(context),
      builder: (_) =>
          RandomWorkDialog(work: workFuture, storedOnly: storedOnly),
    );
  }

  Future<void> openFilterSheet() async {
    _dismissKeyboard();
    await showAppModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => _buildFilterSheet(),
    );
  }

  Future<void> goAdd() async {
    _dismissKeyboard();
    await controller.goAdd(context);
    if (mounted) {
      refreshGallery();
    }
  }

  Future<void> goSettings() async {
    _dismissKeyboard();
    await controller.goSettings(context);
    if (mounted) {
      refreshGallery();
    }
  }

  Future<void> goDetail(int actressId) async {
    _dismissKeyboard();
    await controller.goDetail(context, actressId);
    if (mounted) {
      refreshGallery();
      if (_activeSearchQuery.isNotEmpty) _runSearch(_activeSearchQuery);
    }
  }

  void _dismissKeyboard() {
    FocusManager.instance.primaryFocus?.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      appBar: _buildAppBar(),
      scrollUnderGlassToolbar: true,
      body: AdaptivePageLayout(
        padding: EdgeInsets.zero,
        compactBuilder: _buildHomeContent,
        expandedBuilder: _buildHomeContent,
      ),
    );
  }

  Widget _buildHomeContent(BuildContext context, AppLayoutTokens tokens) {
    return Column(
      children: [
        SizedBox(
          height: controller.isSearchOpen
              ? MediaQuery.paddingOf(context).top
              : 0,
        ),
        _buildSearchBar(tokens),
        Expanded(
          child: _activeSearchQuery.isEmpty
              ? _buildGalleryFuture(tokens)
              : _buildSearchResults(tokens),
        ),
      ],
    );
  }

  AppBar _buildAppBar() {
    final l10n = AppLocalizations.of(context);
    return AppBar(
      title: Tooltip(
        message: l10n.randomWork,
        child: Semantics(
          button: true,
          child: InkWell(
            onTap: _openRandomWork,
            borderRadius: BorderRadius.circular(AppShapeTokens.swatchRadius),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: kMinInteractiveDimension,
              ),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: 1,
                heightFactor: 1,
                child: Text(
                  l10n.appTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
        ),
      ),
      actions: [
        _appBarIconButton(
          tooltip: l10n.search,
          icon: Icons.search,
          onPressed: toggleSearch,
        ),
        if (widget.trackingController != null) _buildTrackingIcon(),
        _appBarIconButton(
          tooltip: l10n.filterAndSort,
          icon: Icons.tune,
          onPressed: openFilterSheet,
        ),
        PopupMenuButton<String>(
          key: const Key('home-add-menu'),
          tooltip: l10n.add,
          icon: const Icon(Icons.add, size: 22),
          iconSize: 22,
          padding: EdgeInsets.zero,
          // NOTE: PopupMenuButton.constraints sizes the popup menu itself,
          // not the button — constraining it to the 40dp icon slot squeezed
          // the menu items into a vertical strip. Size the button via style.
          style: const ButtonStyle(
            padding: WidgetStatePropertyAll(EdgeInsets.zero),
            minimumSize: WidgetStatePropertyAll(
              Size(
                NewWorkTrackingIconButton.slotSize,
                NewWorkTrackingIconButton.slotSize,
              ),
            ),
            maximumSize: WidgetStatePropertyAll(
              Size(
                NewWorkTrackingIconButton.slotSize,
                NewWorkTrackingIconButton.slotSize,
              ),
            ),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          onOpened: _dismissKeyboard,
          onSelected: (route) async {
            if (route == '/add') {
              await goAdd();
              return;
            }
            _dismissKeyboard();
            await Navigator.pushNamed(context, route);
            if (mounted) refreshGallery();
          },
          itemBuilder: (context) => [
            PopupMenuItem(value: '/add', child: Text(l10n.addTitle)),
            PopupMenuItem(
              value: '/fc2-lookup',
              child: Text(l10n.catalogFc2Lookup),
            ),
            PopupMenuItem(
              value: '/unidentified-works',
              child: Text(l10n.catalogUnidentified),
            ),
          ],
        ),
        _appBarIconButton(
          tooltip: l10n.settings,
          icon: Icons.settings,
          onPressed: goSettings,
        ),
      ],
    );
  }

  /// Tightened app-bar icon slot shared by the whole action row so the
  /// icons sit compactly without losing a comfortable tap target.
  Widget _appBarIconButton({
    required String tooltip,
    required IconData icon,
    required VoidCallback onPressed,
  }) {
    return IconButton(
      tooltip: tooltip,
      icon: Icon(icon, size: 22),
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(
        minWidth: NewWorkTrackingIconButton.slotSize,
        minHeight: NewWorkTrackingIconButton.slotSize,
        maxWidth: NewWorkTrackingIconButton.slotSize,
        maxHeight: NewWorkTrackingIconButton.slotSize,
      ),
      onPressed: onPressed,
    );
  }

  /// The manual new-work check lives as one small sync icon immediately
  /// right of search; the icon itself turns into a progress ring with
  /// the batch percentage while it runs in the background.
  Widget _buildTrackingIcon() {
    final tracking = widget.trackingController!;
    return ListenableBuilder(
      listenable: tracking,
      builder: (context, _) => NewWorkTrackingIconButton(
        batch: tracking.batch,
        unseenCount: tracking.unseenCount,
        onTap: () => unawaited(_onTrackingPrimaryTap()),
      ),
    );
  }

  Future<void> _onTrackingPrimaryTap() async {
    final tracking = widget.trackingController;
    if (tracking == null) return;
    _dismissKeyboard();
    switch (tracking.batch?.state) {
      case TrackingBatchState.running || TrackingBatchState.completed:
        await _openTrackingInbox();
      case TrackingBatchState.paused ||
          TrackingBatchState.rateLimited ||
          TrackingBatchState.failed:
        await tracking.resume();
      case TrackingBatchState.cancelled || null:
        await tracking.start();
    }
  }

  Future<void> _openTrackingInbox() async {
    final tracking = widget.trackingController;
    if (tracking == null) return;
    _dismissKeyboard();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NewWorkInboxView(db: widget.db, controller: tracking),
      ),
    );
    if (mounted) refreshGallery();
  }

  Widget _buildGalleryFuture(AppLayoutTokens tokens) {
    return FutureBuilder<List<Map<String, Object?>>>(
      future: galleryFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Text(
              AppLocalizations.of(
                context,
              ).loadFailed(snapshot.error.toString()),
            ),
          );
        }

        final data = snapshot.data ?? [];

        if (data.isEmpty) {
          return Center(child: Text(AppLocalizations.of(context).noData));
        }

        final settings = widget.settingsController;
        return settings == null
            ? _buildGallery(data)
            : ListenableBuilder(
                listenable: settings,
                builder: (context, _) => _buildGallery(data),
              );
      },
    );
  }

  Widget _buildSearchBar(AppLayoutTokens tokens) {
    final isOpen = controller.isSearchOpen;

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
          onTap: () {
            searchFocusNode.requestFocus();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                const Icon(Icons.search),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: searchTextController,
                    focusNode: searchFocusNode,
                    decoration: InputDecoration(
                      hintText: AppLocalizations.of(context).searchNameHint,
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
                    onChanged: onSearchChange,
                    onSubmitted: (value) {
                      _searchDebounce?.cancel();
                      final query = value.trim();
                      if (query.isNotEmpty) _runSearch(query);
                    },
                  ),
                ),
                if (searchTextController.text.isNotEmpty)
                  IconButton(
                    key: const Key('home-search-clear'),
                    tooltip: AppLocalizations.of(context).clearSearch,
                    icon: const Icon(Icons.close, size: 20),
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 36,
                      minHeight: 36,
                    ),
                    onPressed: _clearSearch,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSearchResults(AppLayoutTokens tokens) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder<GlobalSearchResults>(
      future: _searchFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text(l10n.loadFailedGeneric));
        }
        final results = snapshot.data;
        if (results == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (results.isEmpty) {
          return Center(child: Text(l10n.searchNoResults));
        }
        final list = ListView(
          key: const Key('home-search-results'),
          padding: EdgeInsets.fromLTRB(
            tokens.gridPadding.left,
            0,
            tokens.gridPadding.right,
            tokens.gridPadding.bottom,
          ),
          children: [
            if (results.actressCount > 0) ...[
              _searchSectionHeader(
                l10n.globalSearchActresses(results.actressCount),
              ),
              for (final hit in results.actresses) _actressSearchRow(hit),
              if (results.actressCount > results.actresses.length)
                _searchShowingFirst(results.actresses.length),
            ],
            if (results.workCount > 0) ...[
              _searchSectionHeader(l10n.globalSearchWorks(results.workCount)),
              for (final hit in results.works) _workSearchRow(hit),
              if (results.workCount > results.works.length)
                _searchShowingFirst(results.works.length),
            ],
          ],
        );
        if (tokens.isCompact) return list;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: list,
          ),
        );
      },
    );
  }

  Widget _searchSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 14, 8, 4),
      child: Text(
        title,
        style: Theme.of(
          context,
        ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _searchShowingFirst(int shown) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
      child: Text(
        AppLocalizations.of(context).searchShowingFirst(shown),
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }

  Widget _actressSearchRow(ActressSearchHit hit) {
    final subtitle = hit.matchedAlias ?? hit.matchedTag;
    final colorScheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(AppShapeTokens.defaultCardRadius);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('search-actress-${hit.id}'),
        borderRadius: radius,
        onTap: () => goDetail(hit.id),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(
                  AppShapeTokens.thumbnailRadius,
                ),
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: hit.imagePath != null && hit.imagePath!.isNotEmpty
                      ? FrameImage.file(
                          hit.imagePath!,
                          fit: BoxFit.cover,
                          alignment: avatarImageAlignment,
                          errorBuilder: (_, _, _) => ColoredBox(
                            color: colorScheme.surfaceContainerHighest,
                            child: Icon(
                              Icons.person_outline,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        )
                      : ColoredBox(
                          color: colorScheme.surfaceContainerHighest,
                          child: Icon(
                            Icons.person_outline,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hit.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _workSearchRow(WorkSearchHit hit) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(AppShapeTokens.defaultCardRadius);
    final meta = [
      hit.code,
      if (hit.releaseDate != null && hit.releaseDate!.isNotEmpty)
        hit.releaseDate!,
      if (hit.actressNames.isNotEmpty) hit.actressNames.join(', '),
    ].join(' · ');
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('search-work-${hit.id}'),
        borderRadius: radius,
        onTap: () => _openSearchWork(hit),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(
                  AppShapeTokens.thumbnailRadius,
                ),
                child: SizedBox(
                  width: 72,
                  height: 48,
                  child: LocalWorkImage(path: hit.coverImagePath ?? ''),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hit.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (hit.isStored) ...[
                const SizedBox(width: 8),
                Semantics(
                  label: l10n.workStorageSaved,
                  child: Icon(
                    Icons.bookmark,
                    size: 18,
                    color: colorScheme.primary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGallery(List<Map<String, Object?>> actressData) {
    final settings = widget.settingsController;
    final gallery = LayoutBuilder(
      builder: (context, constraints) {
        const double targetCardWidth = 120;
        const double spacing = 10;
        const double padding = 10;

        final usableWidth = constraints.maxWidth - padding * 2;
        final crossAxisCount = (usableWidth / (targetCardWidth + spacing))
            .floor()
            .clamp(3, 9);

        final itemWidth =
            (usableWidth - spacing * (crossAxisCount - 1)) / crossAxisCount;

        final childAspectRatio = _calculateCardAspectRatio(context, itemWidth);
        final toolbarInset = controller.isSearchOpen
            ? 0.0
            : MediaQuery.paddingOf(context).top;

        return GridView.builder(
          padding: EdgeInsets.fromLTRB(
            padding,
            padding + toolbarInset,
            padding,
            padding,
          ),
          itemCount: actressData.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: spacing,
            mainAxisSpacing: spacing,
            childAspectRatio: childAspectRatio,
          ),
          itemBuilder: (context, index) {
            final item = actressData[index];
            final actressId = _readActressId(item);
            final ratingSort = controller.currentSort.startsWith('rating_');

            return ActressCard(
              name: item['name']?.toString() ?? '',
              imgPath: item['img_path']?.toString(),
              rank: ratingSort ? index + 1 : null,
              ratingLabel: _ratingLabelFor(item),
              labelColors: settings?.actressLabelBorders == false
                  ? const []
                  : [
                      for (final label in ActressLabel.fromCard(
                        item['main_type']?.toString() ?? '',
                      ))
                        settings?.actressLabelColor(label) ??
                            label.defaultColor,
                    ],
              onTap: () => goDetail(actressId),
            );
          },
        );
      },
    );
    if (!actressData.any(
      (item) => PerverzijaCredit.isPortrait(item['img_path']),
    )) {
      return gallery;
    }
    return Column(
      children: [
        Expanded(child: gallery),
        const PerverzijaCredit(),
      ],
    );
  }

  int _readActressId(Map<String, Object?> item) {
    final id = item['id'];
    return id is int ? id : int.tryParse(id.toString()) ?? 0;
  }

  String? _ratingLabelFor(Map<String, Object?> item) {
    final value = switch (controller.currentSort) {
      'rating_face_desc' => item['rating_face'],
      'rating_chest_desc' => item['rating_chest'],
      'rating_body_desc' => item['rating_body'],
      'rating_charm_desc' => item['rating_charm'],
      'rating_average_desc' => item['rating_average'],
      _ => null,
    };
    if (value == null) return null;
    if (controller.currentSort == 'rating_average_desc' && value is num) {
      return value.toDouble().toStringAsFixed(1);
    }
    return value.toString();
  }

  double _calculateCardAspectRatio(BuildContext context, double width) {
    const double gap = 5;
    final nameHeight = MediaQuery.textScalerOf(context).scale(16);

    final height = width + gap + nameHeight;
    return width / height;
  }

  Widget _buildFilterSheet() {
    final filterOptions = controller.getFilterOptions();
    final allSortOptions = controller.getSortOptions();
    final sortOptions = allSortOptions
        .where((option) => !option.startsWith('rating_'))
        .toList(growable: false);
    final ratingSortOptions = allSortOptions
        .where((option) => option.startsWith('rating_'))
        .toList(growable: false);

    return StatefulBuilder(
      builder: (context, sheetSetState) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLocalizations.of(context).filterAndSort,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    AppLocalizations.of(context).filterSection,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  _buildOptions(
                    options: filterOptions,
                    selectedValue: controller.currentFilter,
                    labelBuilder: _filterLabel,
                    onSelected: controller.selectFilter,
                    sheetSetState: sheetSetState,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    AppLocalizations.of(context).sortSection,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  _buildOptions(
                    options: sortOptions,
                    selectedValue: controller.currentSort,
                    labelBuilder: _sortLabel,
                    onSelected: controller.changeSort,
                    sheetSetState: sheetSetState,
                  ),
                  const SizedBox(height: 4),
                  _buildRatingSortOptions(
                    options: ratingSortOptions,
                    selectedValue: controller.currentSort,
                    labelBuilder: _sortLabel,
                    onSelected: controller.changeSort,
                    sheetSetState: sheetSetState,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildRatingSortOptions({
    required List<String> options,
    required String selectedValue,
    required String Function(String value) labelBuilder,
    required void Function(String value) onSelected,
    required StateSetter sheetSetState,
  }) {
    final l10n = AppLocalizations.of(context);
    final isRatingSort = selectedValue.startsWith('rating_');
    return ExpansionTile(
      expansionAnimationStyle: AppMotion.instantIfReduced(context),
      key: const ValueKey('home-rating-sort-expansion'),
      shape: const Border(),
      collapsedShape: const Border(),
      tilePadding: EdgeInsets.zero,
      childrenPadding: EdgeInsets.zero,
      title: Text(l10n.rating),
      subtitle: isRatingSort ? Text(labelBuilder(selectedValue)) : null,
      children: [
        _buildOptions(
          options: options,
          selectedValue: selectedValue,
          labelBuilder: labelBuilder,
          onSelected: onSelected,
          sheetSetState: sheetSetState,
        ),
      ],
    );
  }

  Widget _buildOptions({
    required List<String> options,
    required String selectedValue,
    required String Function(String value) labelBuilder,
    required void Function(String value) onSelected,
    required StateSetter sheetSetState,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: options.map((text) {
        final selected = text == selectedValue;

        return ChoiceChip(
          label: Text(labelBuilder(text)),
          labelPadding: const EdgeInsets.symmetric(horizontal: 1),
          padding: const EdgeInsets.symmetric(horizontal: 2),
          visualDensity: const VisualDensity(horizontal: -4, vertical: -4),
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          showCheckmark: false,
          selectedColor: colorScheme.primary,
          backgroundColor: colorScheme.surfaceContainerHighest,
          side: BorderSide(
            color: selected ? colorScheme.primary : colorScheme.outline,
          ),
          labelStyle: TextStyle(
            fontSize: 12,
            color: selected ? colorScheme.onPrimary : colorScheme.onSurface,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
          selected: selected,
          onSelected: (_) {
            onSelected(text);
            sheetSetState(() {});
            refreshGallery();
          },
        );
      }).toList(),
    );
  }

  String _sortLabel(String key) {
    final l10n = AppLocalizations.of(context);
    return switch (key) {
      'created_desc' => l10n.sortCreatedDesc,
      'created_asc' => l10n.sortCreatedAsc,
      'modified_desc' => l10n.sortModifiedDesc,
      'modified_asc' => l10n.sortModifiedAsc,
      'age_asc' => l10n.sortAgeAsc,
      'age_desc' => l10n.sortAgeDesc,
      'rating_face_desc' => l10n.sortRatingFace,
      'rating_chest_desc' => l10n.sortRatingChest,
      'rating_body_desc' => l10n.sortRatingBody,
      'rating_charm_desc' => l10n.sortRatingCharm,
      'rating_average_desc' => l10n.sortRatingAverage,
      _ => key,
    };
  }

  String _filterLabel(String key) {
    final l10n = AppLocalizations.of(context);

    return switch (key) {
      'all' => l10n.filterAll,
      'censored' => l10n.attrCensored,
      'uncensored' => l10n.attrUncensored,
      'western' => l10n.attrWestern,
      'fc2' => l10n.attrFc2,
      'domestic' => l10n.attrDomestic,
      _ => key,
    };
  }
}
