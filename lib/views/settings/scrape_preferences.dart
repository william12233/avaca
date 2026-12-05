part of '../settings_view.dart';

class _ScrapePreferencesSettingsBody extends StatefulWidget {
  const _ScrapePreferencesSettingsBody({
    required this.database,
    required this.tokens,
  });

  final AppDatabase database;
  final AppLayoutTokens tokens;

  @override
  State<_ScrapePreferencesSettingsBody> createState() =>
      _ScrapePreferencesSettingsBodyState();
}

class _ScrapePreferencesSettingsBodyState
    extends State<_ScrapePreferencesSettingsBody> {
  late final Future<WorkScrapeOptions> _optionsFuture;
  WorkScrapeOptions? _options;
  WorkScrapeOptions? _savedOptions;
  Future<void> _saveQueue = Future<void>.value();

  @override
  void initState() {
    super.initState();
    _optionsFuture = _loadOptions();
  }

  Future<WorkScrapeOptions> _loadOptions() async {
    try {
      return WorkScrapeOptions.decode(
        await widget.database.getSetting('works_scrape_options'),
      );
    } catch (_) {
      return const WorkScrapeOptions();
    }
  }

  void _update(WorkScrapeOptions Function(WorkScrapeOptions) change) {
    final next = change(_options!);
    setState(() => _options = next);
    _saveQueue = _saveQueue.then((_) async {
      try {
        await widget.database.setSetting('works_scrape_options', next.encode());
        _savedOptions = next;
      } catch (_) {
        if (!mounted || !identical(_options, next)) return;
        setState(() => _options = _savedOptions);
        AppSnackBar.showError(
          context,
          AppLocalizations.of(context).scrapeSourceSaveFailed,
        );
      }
    });
  }

  String _categoryLabel(
    AppLocalizations localizations,
    ScrapeWorkCategory category,
  ) {
    return switch (category) {
      ScrapeWorkCategory.single => localizations.scrapeCategorySingle,
      ScrapeWorkCategory.multi => localizations.scrapeCategoryMulti,
      ScrapeWorkCategory.photo => localizations.scrapeCategoryPhoto,
      ScrapeWorkCategory.retrospective =>
        localizations.scrapeCategoryRetrospective,
      ScrapeWorkCategory.vr => localizations.scrapeCategoryVr,
    };
  }

  Widget _categorySelector(
    AppLocalizations localizations,
    WorkScrapeOptions current,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppLayoutTokens.settingsOptionGap,
      children: [
        _settingsOptionTitle(
          context,
          title: localizations.scrapeWorkCategories,
          helpText:
              '${localizations.scrapeCategoryWhitelistDescription}\n'
              '${localizations.scrapeCategorySourceSupport}',
        ),
        SingleChildScrollView(
          key: const PageStorageKey('scrape-categories-horizontal'),
          scrollDirection: Axis.horizontal,
          child: Theme(
            data: theme.copyWith(canvasColor: Colors.transparent),
            child: Row(
              spacing: AppLayoutTokens.settingsOptionGap,
              children: [
                for (final category in ScrapeWorkCategory.values)
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      minWidth: widget.tokens.minimumInteractiveSize,
                    ),
                    child: FilterChip(
                      key: ValueKey('scrape-category-${category.storageValue}'),
                      label: Text(_categoryLabel(localizations, category)),
                      selected: current.selectedCategories.contains(category),
                      showCheckmark: false,
                      side: BorderSide.none,
                      backgroundColor: Colors.transparent,
                      padding: EdgeInsets.zero,
                      labelPadding: const EdgeInsets.symmetric(horizontal: 6),
                      selectedColor: colors.onSurface,
                      labelStyle: TextStyle(
                        color: current.selectedCategories.contains(category)
                            ? colors.surface
                            : colors.onSurface,
                      ),
                      onSelected: (_) => _update((latest) {
                        final next = latest.selectedCategories.toSet();
                        if (!next.remove(category)) next.add(category);
                        return latest.copyWith(
                          selectedCategories: List.unmodifiable(next),
                        );
                      }),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final tokens = widget.tokens;
    return FutureBuilder<WorkScrapeOptions>(
      future: _optionsFuture,
      builder: (context, snapshot) {
        final persisted = snapshot.data;
        if (persisted == null) {
          return const Center(child: CircularProgressIndicator());
        }
        _savedOptions ??= persisted;
        final current = _options ??= persisted;
        return ListView(
          key: const Key('settings-scrape-preferences'),
          padding: EdgeInsets.zero,
          children: [
            _settingsCard(
              context,
              color: Theme.of(context).colorScheme.surfaceContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: _scrapeDropdown(
                  context,
                  key: const Key('scrape-existing-data-policy'),
                  tokens: tokens,
                  title: localizations.scrapeExistingData,
                  value: current.fillMissingOnly,
                  items: [
                    DropdownMenuItem(
                      value: true,
                      child: Text(localizations.fillMissingOnly),
                    ),
                    DropdownMenuItem(
                      value: false,
                      child: Text(localizations.scrapeUpdateAll),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      _update(
                        (latest) => latest.copyWith(fillMissingOnly: value),
                      );
                    }
                  },
                ),
              ),
            ),
            for (final group in ScrapeWorksGroup.values) ...[
              const SizedBox(height: AppLayoutTokens.settingsOptionGap),
              _settingsExpansionCard(
                context: context,
                tokens: tokens,
                feedbackId: 'scrape-rules-${group.name}',
                title: _scrapeGroupLabel(localizations, group),
                minVerticalPadding: 0,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppLayoutTokens.settingsOptionGap,
                  children: [
                    if (group == ScrapeWorksGroup.japanese) ...[
                      _categorySelector(localizations, current),
                      SwitchListTile(
                        key: const Key('scrape-aliases-switch'),
                        contentPadding: EdgeInsets.zero,
                        minTileHeight: tokens.controlHeight,
                        minVerticalPadding: 0,
                        title: Text(localizations.scrapeAliases),
                        value: current.scrapeAliases,
                        onChanged: (value) => _update(
                          (latest) => latest.copyWith(scrapeAliases: value),
                        ),
                      ),
                    ],
                    SwitchListTile(
                      key: ValueKey(
                        'scrape-replace-actress-image-${group.name}',
                      ),
                      contentPadding: EdgeInsets.zero,
                      minTileHeight: tokens.controlHeight,
                      minVerticalPadding: 0,
                      title: Text(localizations.replaceActressImage),
                      value: current.replacesActressImageFor(group),
                      onChanged: (value) => _update(
                        (latest) => latest.copyWith(
                          replaceActressImageByGroup: {
                            ...latest.portraitPreferences,
                            group: value,
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
