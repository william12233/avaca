import 'package:flutter/material.dart';
import '../components/perverzija_credit.dart';
import 'package:avaca/l10n/app_localizations.dart';
import '../components/adaptive_page_layout.dart';
import '../components/actress_card.dart';
import '../components/app_glass_components.dart';
import '../components/app_scaffold.dart';
import '../components/local_work_image.dart';
import '../controllers/home_controller.dart';
import '../core/app_motion.dart';
import '../core/database.dart';
import '../core/layout.dart';

/// 首頁畫面。
///
/// 負責顯示收藏資料、搜尋列、篩選排序選單，以及導向新增、設定與詳細頁。
class HomeView extends StatefulWidget {
  const HomeView({super.key, required this.db});

  final AppDatabase db;

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  late final HomeController controller;
  late Future<List<Map<String, Object?>>> galleryFuture;

  final TextEditingController searchTextController = TextEditingController();
  final FocusNode searchFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    controller = HomeController(db: widget.db);
    galleryFuture = controller.getGalleryData();
  }

  @override
  void dispose() {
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
    refreshGallery();
  }

  Future<void> _openRandomWork() async {
    _dismissKeyboard();
    late final workFuture = widget.db.getRandomWork();
    await showDialog<void>(
      context: context,
      animationStyle: AppMotion.instantIfReduced(context),
      builder: (dialogContext) {
        final l10n = AppLocalizations.of(dialogContext);
        return appAlertDialog(
          dialogContext,
          title: Text(l10n.randomWork),
          scrollable: true,
          content: SizedBox(
            width: 320,
            child: FutureBuilder<Map<String, Object?>?>(
              future: workFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Text(l10n.loadFailed(snapshot.error.toString()));
                }
                final work = snapshot.data;
                if (work == null) {
                  return Text(l10n.noWorks);
                }
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: AspectRatio(
                        aspectRatio: 1.48,
                        child: LocalWorkImage(
                          path: work['card_image_path']?.toString() ?? '',
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      work['code'] as String,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(work['title'] as String),
                    if (PerverzijaCredit.isWork(work['code']))
                      const PerverzijaCredit(),
                  ],
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.close),
            ),
          ],
        );
      },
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
        Expanded(child: _buildGalleryFuture(tokens)),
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
            borderRadius: BorderRadius.circular(6),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: kMinInteractiveDimension,
              ),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: 1,
                heightFactor: 1,
                child: Text(l10n.appTitle),
              ),
            ),
          ),
        ),
      ),
      actions: [
        IconButton(
          tooltip: l10n.search,
          icon: const Icon(Icons.search),
          onPressed: toggleSearch,
        ),
        IconButton(
          tooltip: l10n.filterAndSort,
          icon: const Icon(Icons.tune),
          onPressed: openFilterSheet,
        ),
        PopupMenuButton<String>(
          key: const Key('home-add-menu'),
          tooltip: l10n.add,
          icon: const Icon(Icons.add),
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
        IconButton(
          tooltip: l10n.settings,
          icon: const Icon(Icons.settings),
          onPressed: goSettings,
        ),
      ],
    );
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

        return _buildGallery(data);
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
        borderRadius: BorderRadius.circular(30),
        child: InkWell(
          borderRadius: BorderRadius.circular(30),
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
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGallery(List<Map<String, Object?>> actressData) {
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
