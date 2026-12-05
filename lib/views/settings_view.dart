import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:avaca/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/app_providers.dart';
import '../components/aligned_app_bar_back_button.dart';
import '../components/adaptive_page_layout.dart';
import '../components/app_appearance_controls.dart';
import '../components/app_glass_surface.dart';
import '../components/app_glass_components.dart';
import '../components/app_glass_menus.dart';
import '../components/app_help_tooltip.dart';
import '../components/app_scaffold.dart';
import '../components/app_snackbar.dart';
import '../components/javbus_verification_dialog.dart';
import '../controllers/data_transfer_controller.dart';
import '../controllers/prefix_route_file_transfer.dart';
import '../controllers/settings_controller.dart';
import '../controllers/software_update_controller.dart';
import '../core/app_appearance.dart';
import '../core/app_motion.dart';
import '../core/config.dart';
import '../core/database.dart';
import '../core/layout.dart';
import '../core/shapes.dart';
import '../models/actress_label.dart';
import '../models/data_transfer_models.dart';
import '../models/scrape_source_settings.dart';
import '../models/scrape_work_category.dart';
import '../models/work_scrape_options.dart';
import '../services/scrape_job_coordinator.dart';
import '../services/avbase/avbase_client.dart';
import '../services/avbase/avbase_transport.dart';
import '../services/avwiki/avwiki_client.dart';
import '../services/avwiki/avwiki_transport.dart';
import '../services/catalog/confirmed_catalog_source.dart';
import '../services/catalog/fc2_source.dart';
import '../services/catalog/public_western_catalog.dart';
import '../services/javbus/javbus_client.dart';
import '../services/javbus/javbus_verification.dart';
import '../services/javbus/prefix_route_repository.dart';
import '../services/scrape/scrape_source_registry.dart';
import '../services/website_session_manager.dart';
import '../services/website_verification.dart';
import 'software_update_view.dart';
import 'prefix_route_rules_view.dart';
import 'data_health_view.dart';
import 'scrape_jobs_view.dart';

typedef ExternalUrlLauncher = Future<bool> Function(Uri uri);
typedef ScrapeSourceConnectionTester =
    Future<void> Function(ScrapeSourceId source);

enum _ScrapeSourceConnectionStatus {
  notTested,
  testing,
  connected,
  failed,
  verificationRequired,
  blocked,
  sampledWorksUnavailable,
  browserOnly,
  rateLimited,
}

Future<bool> _launchExternalUrl(Uri uri) {
  return launchUrl(uri, mode: LaunchMode.externalApplication);
}

const _settingsPanelRadius = BorderRadius.all(
  Radius.circular(AppShapeTokens.defaultCardRadius),
);

Widget _settingsCard(
  BuildContext context, {
  Key? key,
  required Color color,
  required Widget child,
}) => AppGlassSurface(
  color: color,
  borderRadius: _settingsPanelRadius,
  grouped: true,
  child: Card(
    key: key,
    margin: EdgeInsets.zero,
    elevation: 0,
    clipBehavior: Clip.antiAlias,
    color: AppSurfaces.of(context).clearForGlass(color),
    shape: const RoundedRectangleBorder(borderRadius: _settingsPanelRadius),
    child: child,
  ),
);

Widget _settingsOptionTitle(
  BuildContext context, {
  required String title,
  String? helpText,
}) {
  if (helpText == null || helpText.isEmpty) {
    return Text(title);
  }
  return AppHelpTitleRow(title: Text(title), message: helpText);
}

Widget _settingsExpansionCard({
  required AppLayoutTokens tokens,
  required BuildContext context,
  required String feedbackId,
  IconData? icon,
  required String title,
  String? helpText,
  double? minVerticalPadding,
  required Widget child,
}) {
  final colorScheme = Theme.of(context).colorScheme;
  final color = colorScheme.surfaceContainerHighest;
  final fill = AppSurfaces.of(context).clearForGlass(color);
  const shape = RoundedRectangleBorder(borderRadius: _settingsPanelRadius);
  final hasHelp = helpText != null && helpText.isNotEmpty;
  final expansionTile = ExpansionTile(
    key: PageStorageKey(feedbackId),
    tilePadding: const EdgeInsets.symmetric(horizontal: 16),
    minTileHeight: tokens.controlHeight,
    childrenPadding: const EdgeInsets.fromLTRB(
      16,
      AppLayoutTokens.settingsOptionGap,
      16,
      AppLayoutTokens.settingsOptionGap,
    ),
    backgroundColor: fill,
    collapsedBackgroundColor: fill,
    shape: shape,
    collapsedShape: shape,
    clipBehavior: Clip.antiAlias,
    expansionAnimationStyle: AppMotion.expansionOf(context),
    leading: icon == null ? null : Icon(icon),
    title: _settingsOptionTitle(context, title: title, helpText: helpText),
    children: [child],
  );
  return _SettingsTapFeedback(
    id: feedbackId,
    child: AppGlassSurface(
      color: color,
      borderRadius: _settingsPanelRadius,
      grouped: true,
      child: hasHelp || minVerticalPadding != null
          ? ListTileTheme.merge(
              horizontalTitleGap: hasHelp ? AppHelpTitleRow.gap : null,
              minVerticalPadding: minVerticalPadding,
              child: expansionTile,
            )
          : expansionTile,
    ),
  );
}

class _SettingsInteractionTheme extends StatelessWidget {
  const _SettingsInteractionTheme({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final overlayColor = WidgetStateProperty.resolveWith<Color?>((states) {
      if (states.contains(WidgetState.pressed)) {
        return Colors.transparent;
      }
      if (states.contains(WidgetState.focused)) {
        return base.colorScheme.primary.withValues(alpha: 0.12);
      }
      if (states.contains(WidgetState.hovered)) {
        return base.colorScheme.primary.withValues(alpha: 0.08);
      }
      return null;
    });
    final minimumButtonSize = WidgetStatePropertyAll<Size>(const Size(0, 48));

    return Theme(
      data: base.copyWith(
        splashFactory: NoSplash.splashFactory,
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        textButtonTheme: TextButtonThemeData(
          style:
              base.textButtonTheme.style?.copyWith(
                overlayColor: overlayColor,
                minimumSize: minimumButtonSize,
              ) ??
              ButtonStyle(
                overlayColor: overlayColor,
                minimumSize: minimumButtonSize,
              ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style:
              base.filledButtonTheme.style?.copyWith(
                overlayColor: overlayColor,
                minimumSize: minimumButtonSize,
              ) ??
              ButtonStyle(
                overlayColor: overlayColor,
                minimumSize: minimumButtonSize,
              ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style:
              base.outlinedButtonTheme.style?.copyWith(
                overlayColor: overlayColor,
                minimumSize: minimumButtonSize,
              ) ??
              ButtonStyle(
                overlayColor: overlayColor,
                minimumSize: minimumButtonSize,
              ),
        ),
        iconButtonTheme: IconButtonThemeData(
          style:
              base.iconButtonTheme.style?.copyWith(
                overlayColor: overlayColor,
              ) ??
              ButtonStyle(overlayColor: overlayColor),
        ),
        radioTheme: base.radioTheme.copyWith(overlayColor: overlayColor),
        switchTheme: base.switchTheme.copyWith(overlayColor: overlayColor),
      ),
      child: child,
    );
  }
}

class _SettingsTapFeedback extends StatefulWidget {
  const _SettingsTapFeedback({required this.id, required this.child});

  final String id;
  final Widget child;

  @override
  State<_SettingsTapFeedback> createState() => _SettingsTapFeedbackState();
}

class _SettingsTapFeedbackState extends State<_SettingsTapFeedback> {
  static const double _dotSize = 12;
  static const Duration _fadeDuration = Duration(milliseconds: 120);

  Timer? _removalTimer;
  Offset? _position;
  bool _visible = false;

  @override
  void dispose() {
    _removalTimer?.cancel();
    super.dispose();
  }

  void _show(PointerDownEvent event) {
    _removalTimer?.cancel();
    setState(() {
      _position = event.localPosition;
      _visible = true;
    });
  }

  void _hide(PointerEvent event) {
    if (_position == null) return;

    setState(() => _visible = false);
    _removalTimer?.cancel();
    _removalTimer = Timer(_fadeDuration, () {
      if (!mounted) return;
      setState(() => _position = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final enabled = AppMotion.enabledOf(context);
    final position = enabled ? _position : null;

    return Listener(
      onPointerDown: enabled ? _show : null,
      onPointerUp: enabled ? _hide : null,
      onPointerCancel: enabled ? _hide : null,
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          widget.child,
          if (position != null)
            Positioned(
              left: position.dx - (_dotSize / 2),
              top: position.dy - (_dotSize / 2),
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: _visible ? 1 : 0,
                  duration: _fadeDuration,
                  curve: Curves.easeOut,
                  child: SizedBox.square(
                    dimension: _dotSize,
                    child: DecoratedBox(
                      key: ValueKey('settings-feedback-dot-${widget.id}'),
                      decoration: BoxDecoration(
                        color: Theme.of(
                          context,
                        ).colorScheme.primary.withValues(alpha: 0.28),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class SettingsView extends StatelessWidget {
  const SettingsView({
    super.key,
    required this.db,
    required this.onThemeChanged,
    required this.onLocaleChanged,
    this.settingsController,
    this.transferController,
    this.softwareUpdateController,
    this.prefixRouteFilePicker,
    this.externalUrlLauncher = _launchExternalUrl,
    this.scrapeSourceConnectionTester,
    this.scrapeJobCoordinator,
  });

  final AppDatabase db;
  final void Function(
    ThemeMode themeMode,
    bool isPureBlack,
    Map<String, Color>? customColors,
  )
  onThemeChanged;
  final void Function(Locale? locale) onLocaleChanged;
  final SettingsController? settingsController;
  final DataTransferController? transferController;
  final SoftwareUpdateController? softwareUpdateController;
  final PrefixRouteFilePicker? prefixRouteFilePicker;
  final ExternalUrlLauncher externalUrlLauncher;
  final ScrapeSourceConnectionTester? scrapeSourceConnectionTester;
  final ScrapeJobCoordinator? scrapeJobCoordinator;

  @override
  Widget build(BuildContext context) {
    final overrides = [
      appDatabaseProvider.overrideWithValue(db),
      if (settingsController != null)
        settingsControllerProvider.overrideWithValue(settingsController!),
      if (transferController != null)
        dataTransferControllerProvider.overrideWithValue(transferController!),
      if (softwareUpdateController != null)
        softwareUpdateControllerProvider.overrideWithValue(
          softwareUpdateController!,
        ),
    ];
    return ProviderScope(
      overrides: overrides,
      child: _SettingsViewContent(
        db: db,
        onThemeChanged: onThemeChanged,
        onLocaleChanged: onLocaleChanged,
        prefixRouteFilePicker: prefixRouteFilePicker,
        externalUrlLauncher: externalUrlLauncher,
        scrapeSourceConnectionTester: scrapeSourceConnectionTester,
        scrapeJobCoordinator: scrapeJobCoordinator,
      ),
    );
  }
}

class _SettingsViewContent extends ConsumerStatefulWidget {
  const _SettingsViewContent({
    required this.db,
    required this.onThemeChanged,
    required this.onLocaleChanged,
    this.prefixRouteFilePicker,
    required this.externalUrlLauncher,
    this.scrapeSourceConnectionTester,
    this.scrapeJobCoordinator,
  });

  final AppDatabase db;
  final void Function(
    ThemeMode themeMode,
    bool isPureBlack,
    Map<String, Color>? customColors,
  )
  onThemeChanged;
  final void Function(Locale? locale) onLocaleChanged;
  final PrefixRouteFilePicker? prefixRouteFilePicker;
  final ExternalUrlLauncher externalUrlLauncher;
  final ScrapeSourceConnectionTester? scrapeSourceConnectionTester;
  final ScrapeJobCoordinator? scrapeJobCoordinator;

  @override
  ConsumerState<_SettingsViewContent> createState() => _SettingsViewState();
}

class _SettingsViewState extends ConsumerState<_SettingsViewContent> {
  static const double _settingsCardRadius = AppShapeTokens.defaultCardRadius;
  static final Uri _githubUri = Uri.parse(
    'https://github.com/william12233/avaca',
  );
  static final Uri _issuesUri = Uri.parse(
    'https://github.com/william12233/avaca/issues',
  );
  bool _savingAppearancePreference = false;
  late final SettingsController controller;
  late final DataTransferController dataTransferController;
  late final SoftwareUpdateController updateController;

  @override
  void initState() {
    super.initState();
    controller = ref.read(settingsControllerProvider);
    dataTransferController = ref.read(dataTransferControllerProvider);
    updateController = ref.read(softwareUpdateControllerProvider);
    if (!controller.preferencesLoaded) controller.loadFromPrefs();
    controller.loadCustomTheme();
    controller.addListener(_onControllerChanged);
  }

  @override
  void dispose() {
    controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _onControllerChanged() {
    if (!mounted) return;
    widget.onThemeChanged(
      controller.themeMode,
      controller.isPureBlack,
      controller.isCustomTheme ? controller.customColors : null,
    );
    widget.onLocaleChanged(controller.appLocale);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return _SettingsInteractionTheme(
      child: AppScaffold(
        scrollUnderGlassToolbar: true,
        appBar: AppBar(
          title: Text(AppLocalizations.of(context).settings),
          leading: _SettingsTapFeedback(
            id: 'settings-back',
            child: AlignedAppBarBackButton(
              expandToToolbar: true,
              verticalOffset: 0,
              onPressed: () => Navigator.pop(context),
            ),
          ),
        ),
        body: AdaptivePageLayout(
          padding: EdgeInsets.zero,
          compactBuilder: _buildSettingsCategories,
          expandedBuilder: _buildSettingsCategories,
        ),
      ),
    );
  }

  Widget _buildSettingsCategories(
    BuildContext context,
    AppLayoutTokens tokens,
  ) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: tokens.isCompact
              ? double.infinity
              : tokens.settingsShortContentMaxWidth,
        ),
        child: ListView(
          padding: tokens.pagePadding.add(
            EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
          ),
          children: [
            _categoryCard(
              tokens: tokens,
              feedbackId: 'category-theme-colors',
              icon: Icons.palette_outlined,
              title: AppLocalizations.of(context).themeAndAppearance,
              onTap: () => _openCategory(
                titleBuilder: (context) =>
                    AppLocalizations.of(context).themeAndAppearance,
                bodyBuilder: _buildThemeAndAppearance,
                scrollUnderGlassToolbar: true,
              ),
            ),
            const SizedBox(height: AppLayoutTokens.settingsOptionGap),
            _categoryCard(
              tokens: tokens,
              feedbackId: 'category-interface',
              icon: Icons.language,
              title: AppLocalizations.of(context).interfaceSettings,
              onTap: () => _openCategory(
                titleBuilder: (context) =>
                    AppLocalizations.of(context).interfaceSettings,
                bodyBuilder: _buildInterfaceSettings,
              ),
            ),
            const SizedBox(height: AppLayoutTokens.settingsOptionGap),
            _categoryCard(
              tokens: tokens,
              feedbackId: 'category-scrape',
              icon: Icons.manage_search_outlined,
              title: AppLocalizations.of(context).scrapeSettings,
              onTap: () => _openCategory(
                titleBuilder: (context) =>
                    AppLocalizations.of(context).scrapeSettings,
                bodyBuilder: _buildScrapeSettings,
              ),
            ),
            const SizedBox(height: AppLayoutTokens.settingsOptionGap),
            _categoryCard(
              tokens: tokens,
              feedbackId: 'category-data-management',
              icon: Icons.storage_outlined,
              title: AppLocalizations.of(context).settingsDataManagementTitle,
              onTap: () => _openCategory(
                titleBuilder: (context) =>
                    AppLocalizations.of(context).settingsDataManagementTitle,
                bodyBuilder: _buildDataManagementSettings,
              ),
            ),
            const SizedBox(height: AppLayoutTokens.settingsOptionGap),
            _categoryCard(
              tokens: tokens,
              feedbackId: 'category-system-about',
              icon: Icons.settings_outlined,
              title: AppLocalizations.of(context).settingsSystemAndAboutTitle,
              onTap: () => _openCategory(
                titleBuilder: (context) =>
                    AppLocalizations.of(context).settingsSystemAndAboutTitle,
                bodyBuilder: _buildSystemAndAboutSettings,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _categoryCard({
    required AppLayoutTokens tokens,
    required String feedbackId,
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    final colorScheme = Theme.of(context).colorScheme;

    return _SettingsTapFeedback(
      id: feedbackId,
      child: _settingsCard(
        context,
        color: colorScheme.surfaceContainerHighest,
        child: ListTile(
          minTileHeight: tokens.controlHeight,
          leading: Icon(icon),
          title: Text(title),
          onTap: onTap,
        ),
      ),
    );
  }

  RoundedRectangleBorder _outlinedCardShape(
    BuildContext context, {
    double radius = _settingsCardRadius,
  }) {
    return RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(width: 1, color: Theme.of(context).colorScheme.outline),
    );
  }

  Future<void> _openCategory({
    required String Function(BuildContext context) titleBuilder,
    required Widget Function(BuildContext context, AppLayoutTokens tokens)
    bodyBuilder,
    bool scrollUnderGlassToolbar = false,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => _SettingsCategoryPage(
          controller: controller,
          titleBuilder: titleBuilder,
          bodyBuilder: bodyBuilder,
          scrollUnderGlassToolbar: scrollUnderGlassToolbar,
        ),
      ),
    );
  }

  Widget _buildThemeAndAppearance(
    BuildContext context,
    AppLayoutTokens tokens,
  ) {
    final l10n = AppLocalizations.of(context);
    final appearance = controller.appearance;
    final glass = appearance.visualTheme == AppVisualTheme.frostedGlass;
    final standardPalette = AppThemeResolver.resolve(
      options: AppThemeOptions(
        mode: switch (controller.themeModeString) {
          'light' => AppThemeMode.light,
          'dark' => AppThemeMode.dark,
          'custom' => AppThemeMode.custom,
          _ => AppThemeMode.system,
        },
        oledBlack: controller.isPureBlack,
        customPalette: controller.isCustomTheme
            ? AppPalettes.custom(controller.customColors)
            : null,
      ),
      systemBrightness: MediaQuery.platformBrightnessOf(context),
    );
    return ListView(
      padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
      children: [
        _settingsExpansionCard(
          context: context,
          tokens: tokens,
          feedbackId: 'visual-theme',
          title: l10n.visualTheme,
          child: AppThemeChoices(
            selected: appearance.visualTheme,
            standardPalette: standardPalette,
            tokens: tokens,
            onChanged: (theme) => _saveAppearancePreference(
              context,
              () => controller.visualThemeChanged(theme),
            ),
          ),
        ),
        const SizedBox(height: AppLayoutTokens.settingsOptionGap),
        if (glass)
          _settingsCard(
            context,
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: ListTile(
              key: const ValueKey('appearance-locked'),
              enabled: false,
              minTileHeight: tokens.controlHeight,
              title: Text(l10n.appearance),
              subtitle: Text(
                l10n.appearanceLockedForGlass,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              trailing: const Icon(Icons.lock_outline, size: 18),
            ),
          )
        else
          _themeModeSelector(context, tokens),
        const SizedBox(height: AppLayoutTokens.settingsOptionGap),
        AppMotionControl(
          enabled: appearance.motionEnabled,
          tokens: tokens,
          onChanged: (enabled) => _saveAppearancePreference(
            context,
            () => controller.motionEnabledChanged(enabled),
          ),
        ),
        const SizedBox(height: AppLayoutTokens.settingsOptionGap),
        _actressLabelBorderSettings(context, tokens),
      ],
    );
  }

  Widget _actressLabelBorderSettings(
    BuildContext context,
    AppLayoutTokens tokens,
  ) {
    final l10n = AppLocalizations.of(context);
    return _settingsCard(
      context,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Column(
        children: [
          SwitchListTile(
            key: const ValueKey('actress-label-borders-switch'),
            minTileHeight: tokens.controlHeight,
            title: Text(l10n.actressLabelBorders),
            value: controller.actressLabelBorders,
            onChanged: (enabled) => _saveAppearancePreference(
              context,
              () => controller.actressLabelBordersChanged(enabled),
            ),
          ),
          if (controller.actressLabelBorders)
            for (final label in ActressLabel.values)
              _colorTile(
                tokens,
                name: label.localizedName(l10n),
                color: controller.actressLabelColor(label),
                onTap: () => _openColorPicker(
                  context,
                  initialColor: controller.actressLabelColor(label),
                  title: l10n.actressLabelColorPickerTitle(
                    label.localizedName(l10n),
                  ),
                  save: (color) =>
                      controller.actressLabelColorChanged(label, color),
                ),
              ),
        ],
      ),
    );
  }

  Future<void> _saveAppearancePreference(
    BuildContext context,
    Future<bool> Function() save,
  ) async {
    if (_savingAppearancePreference) return;
    _savingAppearancePreference = true;
    var saved = false;
    try {
      saved = await save();
    } on Exception catch (error) {
      debugPrint('Appearance preference save failed: $error');
    } finally {
      _savingAppearancePreference = false;
    }
    if (!saved && context.mounted) {
      AppSnackBar.showError(
        context,
        AppLocalizations.of(context).appearanceSaveFailed,
      );
    }
  }

  Widget _buildInterfaceSettings(BuildContext context, AppLayoutTokens tokens) {
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _languageSelector(context, tokens),
        const SizedBox(height: AppLayoutTokens.settingsOptionGap),
        _worksPageSizeSelector(context, tokens),
      ],
    );
  }

  Widget _buildDataManagementSettings(
    BuildContext context,
    AppLayoutTokens tokens,
  ) {
    return ListenableBuilder(
      listenable: dataTransferController,
      builder: (context, _) {
        final localizations = AppLocalizations.of(context);
        final isBusy = dataTransferController.isBusy;
        final progressText = switch (dataTransferController.phase) {
          DataTransferPhase.preparing => localizations.dataTransferPreparing,
          DataTransferPhase.reviewingDuplicates =>
            localizations.dataTransferDuplicateProgress,
          DataTransferPhase.writing => localizations.dataTransferWriting,
          _ => null,
        };
        return ListView(
          padding: EdgeInsets.zero,
          children: [
            _settingsActionCard(
              tokens: tokens,
              context: context,
              feedbackId: 'data-transfer-export',
              icon: Icons.file_upload_outlined,
              title: localizations.dataTransferExportTitle,
              helpText: localizations.dataTransferExportSubtitle,
              statusText: isBusy ? progressText : null,
              enabled: !isBusy,
              trailing: isBusy ? const _TransferProgressIndicator() : null,
              onTap: _exportData,
            ),
            const SizedBox(height: AppLayoutTokens.settingsOptionGap),
            _settingsActionCard(
              tokens: tokens,
              context: context,
              feedbackId: 'data-transfer-import',
              icon: Icons.file_download_outlined,
              title: localizations.dataTransferImportTitle,
              helpText: localizations.dataTransferImportSubtitle,
              statusText: isBusy ? progressText : null,
              enabled: !isBusy,
              trailing: isBusy ? const _TransferProgressIndicator() : null,
              onTap: _importData,
            ),
            const SizedBox(height: AppLayoutTokens.settingsOptionGap),
            _settingsActionCard(
              tokens: tokens,
              context: context,
              feedbackId: 'data-health-entry',
              icon: Icons.monitor_heart_outlined,
              title: localizations.settingsDataHealthTitle,
              helpText: localizations.settingsDataHealthSubtitle,
              enabled: true,
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (_) => DataHealthView(db: widget.db),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSystemAndAboutSettings(
    BuildContext context,
    AppLayoutTokens tokens,
  ) {
    final localizations = AppLocalizations.of(context);
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _settingsExpansionCard(
          tokens: tokens,
          context: context,
          feedbackId: 'system-software-update',
          icon: Icons.system_update_alt_outlined,
          title: localizations.softwareUpdate,
          helpText: localizations.softwareUpdateDescription,
          minVerticalPadding: 0,
          child: SoftwareUpdateView(
            controller: updateController,
            shrinkWrap: true,
          ),
        ),
        const SizedBox(height: AppLayoutTokens.settingsOptionGap),
        _settingsExpansionCard(
          tokens: tokens,
          context: context,
          feedbackId: 'system-about',
          icon: Icons.info_outline,
          title: localizations.about,
          child: _buildAboutSettingsEmbedded(context, tokens),
        ),
      ],
    );
  }

  Widget _buildScrapeSettings(BuildContext context, AppLayoutTokens tokens) {
    final localizations = AppLocalizations.of(context);
    final sections = <Widget>[
      _settingsActionCard(
        tokens: tokens,
        context: context,
        feedbackId: 'scrape-sources-page',
        icon: Icons.language,
        title: localizations.scrapeSources,
        enabled: true,
        onTap: () => _openCategory(
          titleBuilder: (context) => AppLocalizations.of(context).scrapeSources,
          bodyBuilder: (context, tokens) =>
              _ScrapeSourcesSettingsBody(database: widget.db, tokens: tokens),
        ),
      ),
      _settingsActionCard(
        tokens: tokens,
        context: context,
        feedbackId: 'scrape-preferences-page',
        icon: Icons.filter_list,
        title: localizations.scrapeCategoryWhitelist,
        enabled: true,
        onTap: () => _openCategory(
          titleBuilder: (context) =>
              AppLocalizations.of(context).scrapeCategoryWhitelist,
          bodyBuilder: (context, tokens) => _ScrapePreferencesSettingsBody(
            database: widget.db,
            tokens: tokens,
          ),
        ),
      ),
      _buildScrapeConnectionSettings(tokens),
      _settingsExpansionCard(
        tokens: tokens,
        context: context,
        feedbackId: 'scrape-prefix-route-rules',
        icon: Icons.route_outlined,
        title: localizations.prefixRouteRulesTitle,
        helpText: localizations.prefixRouteRulesSubtitle,
        minVerticalPadding: 0,
        child: _buildPrefixRouteRulesSettings(context, shrinkWrap: true),
      ),
      _settingsActionCard(
        tokens: tokens,
        context: context,
        feedbackId: 'scrape-jobs',
        icon: Icons.queue_play_next_outlined,
        title: localizations.settingsScrapeJobsTitle,
        helpText: localizations.settingsScrapeJobsSubtitle,
        statusText: widget.scrapeJobCoordinator == null
            ? localizations.scrapeJobsEmpty
            : null,
        enabled: widget.scrapeJobCoordinator != null,
        onTap: () {
          final coordinator = widget.scrapeJobCoordinator;
          if (coordinator == null) return;
          Navigator.of(context).push<void>(
            MaterialPageRoute(
              builder: (_) =>
                  ScrapeJobsView(db: widget.db, coordinator: coordinator),
            ),
          );
        },
      ),
    ];
    return SizedBox.expand(
      child: SingleChildScrollView(
        key: const PageStorageKey('scrape-settings-scroll'),
        child: Column(
          spacing: AppLayoutTokens.settingsOptionGap,
          children: sections,
        ),
      ),
    );
  }

  Widget _buildScrapeConnectionSettings(AppLayoutTokens tokens) {
    return _ScrapeConnectionSettingsBody(
      database: widget.db,
      tokens: tokens,
      connectionTester:
          widget.scrapeSourceConnectionTester ?? _checkScrapeSourceConnection,
      fc2ConnectionTester: widget.scrapeSourceConnectionTester == null
          ? _checkFc2Connection
          : null,
      westernConnectionTester: widget.scrapeSourceConnectionTester == null
          ? (source, onSample) =>
                _checkScrapeSourceConnection(source, onWesternSample: onSample)
          : null,
    );
  }

  Widget _buildPrefixRouteRulesSettings(
    BuildContext context, {
    bool shrinkWrap = false,
  }) {
    return PrefixRouteRulesBody(
      database: widget.db,
      repository: PrefixRouteRepository.forDatabase(widget.db),
      filePicker: widget.prefixRouteFilePicker,
      shrinkWrap: shrinkWrap,
    );
  }

  Future<void> _checkScrapeSourceConnection(
    ScrapeSourceId source, {
    ValueChanged<WesternConnectionSample>? onWesternSample,
  }) async {
    final websiteAccess = WebsiteSessionManager.forDatabase(widget.db).forSite;
    switch (source) {
      case ScrapeSourceId.javbus:
        String? initialCookies;
        try {
          initialCookies = await widget.db.getSetting('javbus_cookies');
        } catch (_) {
          initialCookies = null;
        }

        final transport = HttpJavBusTransport(
          initialCookieHeader: initialCookies,
          verificationHandler: _showJavBusVerification,
          websiteAccess: websiteAccess(WebsiteVerificationSite.javbus),
        );
        final client = JavBusClient(transport: transport);
        try {
          await client.checkConnection();
        } finally {
          if (transport.cookieHeader.isNotEmpty) {
            try {
              await widget.db.setSetting(
                'javbus_cookies',
                transport.cookieHeader,
              );
            } catch (_) {
              // Cookie 儲存失敗不應遮蔽原始連線結果。
            }
          }
          client.close();
        }
      case ScrapeSourceId.avbase:
        final client = AvBaseClient(
          transport: HttpAvBaseTransport(
            websiteAccess: websiteAccess(WebsiteVerificationSite.avbase),
          ),
        );
        try {
          await client.checkConnection();
        } finally {
          client.close();
        }
      case ScrapeSourceId.avwiki:
        final client = AvWikiClient(
          transport: HttpAvWikiTransport(
            websiteAccess: websiteAccess(WebsiteVerificationSite.avwiki),
          ),
        );
        try {
          await client.checkConnection();
        } finally {
          client.close();
        }
      case ScrapeSourceId.fc2db:
      case ScrapeSourceId.fc2cmadb:
        await _checkFc2Connection(source, null);
      case ScrapeSourceId.perverzija:
      case ScrapeSourceId.adultEmbed:
        final client = PublicWesternCatalogClient(source);
        try {
          final sample = await client.checkConnection();
          onWesternSample?.call(sample);
        } finally {
          client.close();
        }
      case ScrapeSourceId.stashdb:
        throw ArgumentError.value(source, 'source');
    }
  }

  Future<bool> _checkFc2Connection(
    ScrapeSourceId source,
    ValueChanged<Fc2ConnectionSample>? onSample,
  ) async {
    final db = widget.db;
    final client = Fc2CatalogClient(
      websiteAccess: WebsiteSessionManager.forDatabase(db).forSite,
    );
    try {
      if (source == ScrapeSourceId.fc2db) {
        await client.checkConnection(source, onSample: onSample);
        return true;
      }
      final result = await client.checkCommunityConnection(
        preferredId: await db.getSetting(fc2CommunityConnectionPerformerKey),
        confirmedIds: await db.recentCatalogPerformerIds(source, limit: 3),
        onSample: onSample,
      );
      await db.setSetting(
        fc2CommunityConnectionPerformerKey,
        result.performerId,
      );
      return result.backgroundReadable;
    } finally {
      client.close();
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

  Widget _buildAboutSettingsEmbedded(
    BuildContext context,
    AppLayoutTokens tokens,
  ) {
    return Column(children: _aboutSettingsChildren(context, tokens));
  }

  List<Widget> _aboutSettingsChildren(
    BuildContext context,
    AppLayoutTokens tokens,
  ) {
    final localizations = AppLocalizations.of(context);
    return [
      _settingsActionCard(
        tokens: tokens,
        context: context,
        feedbackId: 'about-github',
        icon: Icons.code_outlined,
        title: localizations.github,
        enabled: true,
        trailing: const Icon(Icons.open_in_new),
        onTap: () => unawaited(_openExternalLink(_githubUri)),
      ),
      const SizedBox(height: AppLayoutTokens.settingsOptionGap),
      _settingsActionCard(
        tokens: tokens,
        context: context,
        feedbackId: 'about-feedback-suggestions',
        icon: Icons.feedback_outlined,
        title: localizations.feedbackSuggestions,
        enabled: true,
        trailing: const Icon(Icons.open_in_new),
        onTap: () => unawaited(_openExternalLink(_issuesUri)),
      ),
    ];
  }

  Future<void> _openExternalLink(Uri uri) async {
    await widget.externalUrlLauncher(uri);
  }

  Widget _settingsTitle(
    BuildContext context, {
    required String title,
    String? helpText,
  }) {
    return _settingsOptionTitle(context, title: title, helpText: helpText);
  }

  Widget _settingsActionCard({
    required AppLayoutTokens tokens,
    required BuildContext context,
    required String feedbackId,
    required IconData icon,
    required String title,
    String? helpText,
    String? statusText,
    required bool enabled,
    required VoidCallback onTap,
    Widget? trailing,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final hasHelp = helpText != null && helpText.isNotEmpty;
    return _SettingsTapFeedback(
      id: feedbackId,
      child: _settingsCard(
        context,
        color: colorScheme.surfaceContainerHighest,
        child: ListTile(
          key: ValueKey(feedbackId),
          enabled: enabled,
          minTileHeight: tokens.controlHeight,
          minVerticalPadding: 0,
          leading: Icon(icon),
          horizontalTitleGap: hasHelp ? AppHelpTitleRow.gap : null,
          title: _settingsTitle(context, title: title, helpText: helpText),
          subtitle: statusText == null ? null : Text(statusText),
          trailing: trailing ?? const Icon(Icons.chevron_right),
          onTap: enabled ? onTap : null,
        ),
      ),
    );
  }

  Future<void> _exportData() async {
    final result = await dataTransferController.exportData();
    if (!mounted || result.cancelled) return;
    final localizations = AppLocalizations.of(context);
    final skippedImages = result.summary?.skippedImages ?? 0;
    final message = result.error != null
        ? _dataTransferErrorMessage(localizations, result.error!.code)
        : skippedImages > 0
        ? localizations.dataTransferExportSuccessWithSkippedImages(
            skippedImages,
          )
        : localizations.dataTransferExportSuccess;
    _showDataTransferMessage(message, isError: result.error != null);
  }

  Future<void> _importData() async {
    final result = await dataTransferController.importData(
      resolveDuplicate: _showDuplicateChooser,
    );
    if (!mounted || result.cancelled) return;
    final localizations = AppLocalizations.of(context);
    final message = result.error != null
        ? _dataTransferErrorMessage(localizations, result.error!.code)
        : localizations.dataTransferImportSuccess;
    _showDataTransferMessage(message, isError: result.error != null);
  }

  Future<DataTransferDuplicateResolution?> _showDuplicateChooser(
    DataTransferDuplicateCandidate candidate,
  ) async {
    DataTransferDuplicateResolution? selected;
    return showDialog<DataTransferDuplicateResolution>(
      context: context,
      animationStyle: AppMotion.instantIfReduced(context),
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final localizations = AppLocalizations.of(context);
          return appAlertDialog(
            context,
            shape: _outlinedCardShape(context),
            title: Text(localizations.dataTransferDuplicateTitle),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(localizations.dataTransferDuplicateExplanation),
                    const SizedBox(height: 16),
                    RadioGroup<DataTransferDuplicateResolution>(
                      groupValue: selected,
                      onChanged: (value) =>
                          setDialogState(() => selected = value),
                      child: Column(
                        children: [
                          _duplicateChoice(
                            context: context,
                            value: DataTransferDuplicateResolution.keepExisting,
                            title: localizations.dataTransferKeepExisting,
                            name: candidate.existingName,
                            workCount: candidate.existingWorkCount,
                            image: _existingAvatar(candidate.existingImagePath),
                          ),
                          _duplicateChoice(
                            context: context,
                            value: DataTransferDuplicateResolution.useImported,
                            title: localizations.dataTransferUseImported,
                            name: candidate.imported.name,
                            workCount: candidate.importedWorkCount,
                            image: _importedAvatar(
                              candidate.importedAvatarBytes,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(localizations.cancel),
              ),
              FilledButton(
                onPressed: selected == null
                    ? null
                    : () => Navigator.pop(dialogContext, selected),
                child: Text(localizations.dataTransferContinue),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _duplicateChoice({
    required BuildContext context,
    required DataTransferDuplicateResolution value,
    required String title,
    required String name,
    required int workCount,
    required Widget image,
  }) {
    final localizations = AppLocalizations.of(context);
    return AppCard(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      color: Theme.of(context).colorScheme.surfaceContainer,
      shape: _outlinedCardShape(context),
      child: RadioListTile<DataTransferDuplicateResolution>(
        value: value,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        secondary: image,
        title: Text(title),
        subtitle: Text(
          '$name\n${localizations.dataTransferWorkCount(workCount)}',
        ),
      ),
    );
  }

  Widget _existingAvatar(String? imagePath) {
    if (imagePath == null || imagePath.trim().isEmpty) {
      return const _TransferAvatarPlaceholder();
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Image.file(
        File(imagePath),
        width: 64,
        height: 64,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const _TransferAvatarPlaceholder(),
      ),
    );
  }

  Widget _importedAvatar(Uint8List? bytes) {
    if (bytes == null || bytes.isEmpty) {
      return const _TransferAvatarPlaceholder();
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Image.memory(
        bytes,
        width: 64,
        height: 64,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const _TransferAvatarPlaceholder(),
      ),
    );
  }

  String _dataTransferErrorMessage(
    AppLocalizations localizations,
    String code,
  ) {
    return switch (code) {
      'archive_too_large' => localizations.dataTransferArchiveTooLarge,
      'unsafe_archive' => localizations.dataTransferUnsafeArchive,
      'corrupt_archive' => localizations.dataTransferCorruptArchive,
      'file_unreadable' => localizations.dataTransferFileUnreadable,
      'actor_name_conflict' => localizations.dataTransferActorNameConflict,
      'busy' => localizations.dataTransferBusy,
      _ => localizations.dataTransferFailed,
    };
  }

  void _showDataTransferMessage(String message, {required bool isError}) {
    if (isError) {
      AppSnackBar.showError(context, message);
    } else {
      AppSnackBar.showSuccess(context, message);
    }
  }

  Widget _themeModeSelector(BuildContext context, AppLayoutTokens tokens) {
    final current = controller.themeModeString;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return _settingsExpansionCard(
      context: context,
      tokens: tokens,
      feedbackId: 'theme-mode',
      title: AppLocalizations.of(context).appearance,
      child: RadioGroup<String>(
        groupValue: current,
        onChanged: (selected) async {
          if (selected != null) {
            await controller.themeModeChanged(selected);
          }
        },
        child: Column(
          spacing: AppLayoutTokens.settingsOptionGap,
          children: [
            _themeModeRadioOption(context, tokens, 'system'),
            _themeModeRadioOption(context, tokens, 'light'),
            if (isDark && !controller.isCustomTheme)
              _expandableThemeModeOption(
                context,
                tokens: tokens,
                key: const PageStorageKey('theme-option-dark'),
                value: 'dark',
                child: _pureBlackSwitch(context, tokens),
              )
            else
              _themeModeRadioOption(context, tokens, 'dark'),
            if (controller.isCustomTheme)
              _expandableThemeModeOption(
                context,
                tokens: tokens,
                key: const PageStorageKey('theme-option-custom'),
                value: 'custom',
                child: _customThemeEditor(context, tokens),
              )
            else
              _themeModeRadioOption(context, tokens, 'custom'),
          ],
        ),
      ),
    );
  }

  Widget _themeModeRadioOption(
    BuildContext context,
    AppLayoutTokens tokens,
    String value,
  ) {
    return RadioListTile<String>(
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      minTileHeight: tokens.controlHeight,
      title: Text(_themeModeLabel(context, value)),
      value: value,
    );
  }

  Widget _expandableThemeModeOption(
    BuildContext context, {
    required AppLayoutTokens tokens,
    required Key key,
    required String value,
    required Widget child,
  }) {
    return ExpansionTile(
      key: key,
      leading: Radio<String>(value: value),
      title: Text(_themeModeLabel(context, value)),
      tilePadding: const EdgeInsets.symmetric(horizontal: 8),
      minTileHeight: tokens.controlHeight,
      childrenPadding: const EdgeInsets.all(AppLayoutTokens.settingsOptionGap),
      backgroundColor: Colors.transparent,
      collapsedBackgroundColor: Colors.transparent,
      shape: const Border(),
      collapsedShape: const Border(),
      expansionAnimationStyle: AppMotion.expansionOf(context),
      children: [child],
    );
  }

  Widget _languageSelector(BuildContext context, AppLayoutTokens tokens) {
    final current = controller.localeString;
    return _settingsExpansionCard(
      context: context,
      tokens: tokens,
      feedbackId: 'language',
      title: AppLocalizations.of(context).language,
      child: RadioGroup<String>(
        groupValue: current,
        onChanged: (selected) async {
          if (selected != null) {
            await controller.languageChanged(selected);
          }
        },
        child: Column(
          spacing: AppLayoutTokens.settingsOptionGap,
          children: controller.getLocaleOptions().map((value) {
            return RadioListTile<String>(
              contentPadding: const EdgeInsets.symmetric(horizontal: 8),
              minTileHeight: tokens.controlHeight,
              title: Text(_localeLabel(context, value)),
              value: value,
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _worksPageSizeSelector(BuildContext context, AppLayoutTokens tokens) {
    final current = controller.worksPageSize;
    return _settingsExpansionCard(
      context: context,
      tokens: tokens,
      feedbackId: 'works-page-size',
      title: AppLocalizations.of(context).worksPageSize,
      child: RadioGroup<WorksPageSize>(
        groupValue: current,
        onChanged: (selected) async {
          if (selected != null) {
            await controller.worksPageSizeChanged(selected);
          }
        },
        child: Column(
          spacing: AppLayoutTokens.settingsOptionGap,
          children: [
            RadioListTile<WorksPageSize>(
              key: const PageStorageKey('works-page-size-option-small'),
              contentPadding: const EdgeInsets.symmetric(horizontal: 8),
              minTileHeight: tokens.controlHeight,
              title: Text(AppLocalizations.of(context).worksPageSizeSmall),
              value: WorksPageSize.small,
            ),
            RadioListTile<WorksPageSize>(
              key: const PageStorageKey('works-page-size-option-large'),
              contentPadding: const EdgeInsets.symmetric(horizontal: 8),
              minTileHeight: tokens.controlHeight,
              title: Text(AppLocalizations.of(context).worksPageSizeLarge),
              value: WorksPageSize.large,
            ),
          ],
        ),
      ),
    );
  }

  String _themeModeLabel(BuildContext context, String value) {
    return switch (value) {
      'system' => AppLocalizations.of(context).followSystem,
      'light' => AppLocalizations.of(context).lightTheme,
      'dark' => AppLocalizations.of(context).darkTheme,
      'custom' => AppLocalizations.of(context).customTheme,
      _ => value,
    };
  }

  String _localeLabel(BuildContext context, String value) {
    return switch (value) {
      'system' => AppLocalizations.of(context).followSystem,
      'zh_TW' => AppLocalizations.of(context).traditionalChineseTaiwan,
      'zh_CN' => AppLocalizations.of(context).simplifiedChinese,
      'ja_JP' => AppLocalizations.of(context).japanese,
      'en' => AppLocalizations.of(context).english,
      _ => value,
    };
  }

  Widget _pureBlackSwitch(BuildContext context, AppLayoutTokens tokens) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      minTileHeight: tokens.controlHeight,
      horizontalTitleGap: AppHelpTitleRow.gap,
      title: _settingsTitle(
        context,
        title: AppLocalizations.of(context).pureBlackAmoled,
        helpText: AppLocalizations.of(context).pureBlackOnlyDark,
      ),
      value: controller.isPureBlack,
      onChanged: (value) async {
        await controller.pureBlackChanged(value);
      },
    );
  }

  Widget _customThemeEditor(BuildContext context, AppLayoutTokens tokens) {
    final l10n = AppLocalizations.of(context);
    return Column(
      spacing: AppLayoutTokens.settingsOptionGap,
      children: [
        for (final entry in controller.customColors.entries)
          _colorTile(
            tokens,
            name: _colorLabel(context, entry.key),
            color: entry.value,
            onTap: () => _openColorPicker(
              context,
              initialColor: entry.value,
              title: l10n.adjustColorTitle(_colorLabel(context, entry.key)),
              save: (color) async {
                await controller.saveCustomTheme(
                  colors: {...controller.customColors, entry.key: color},
                );
                return true;
              },
            ),
          ),
      ],
    );
  }

  Widget _colorTile(
    AppLayoutTokens tokens, {
    required String name,
    required Color color,
    required VoidCallback onTap,
  }) {
    return ListTile(
      minTileHeight: tokens.controlHeight,
      title: Text(name),
      trailing: _colorPreview(color),
      onTap: onTap,
    );
  }

  Widget _colorPreview(Color color) {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.black26),
      ),
    );
  }

  String _colorLabel(BuildContext context, String key) {
    return switch (key) {
      'surface' => AppLocalizations.of(context).colorSurface,
      'surfaceContainer' => AppLocalizations.of(context).colorSurfaceContainer,
      'onSurface' => AppLocalizations.of(context).colorOnSurface,
      'onSurfaceVariant' => AppLocalizations.of(context).colorOnSurfaceVariant,
      'primary' => AppLocalizations.of(context).colorPrimary,
      'onPrimary' => AppLocalizations.of(context).colorOnPrimary,
      'outline' => AppLocalizations.of(context).colorOutline,
      'snackbarBackground' => AppLocalizations.of(
        context,
      ).colorSnackbarBackground,
      _ => key,
    };
  }

  Future<void> _openColorPicker(
    BuildContext context, {
    required Color initialColor,
    required String title,
    required Future<bool> Function(Color) save,
  }) async {
    var temp = initialColor;
    var saving = false;
    var failed = false;

    await showDialog<void>(
      context: context,
      animationStyle: AppMotion.instantIfReduced(context),
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => _SettingsTapFeedback(
          id: 'color-dialog',
          child: appAlertDialog(
            context,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(_settingsCardRadius),
              side: BorderSide(width: 1, color: temp),
            ),
            title: Text(title),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IgnorePointer(
                    ignoring: saving,
                    child: ColorPicker(
                      pickerColor: temp,
                      onColorChanged: (color) =>
                          setDialogState(() => temp = color),
                    ),
                  ),
                  if (failed)
                    Text(
                      AppLocalizations.of(context).appearanceSaveFailed,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(dialogContext),
                child: Text(AppLocalizations.of(context).cancel),
              ),
              FilledButton(
                onPressed: saving
                    ? null
                    : () async {
                        setDialogState(() {
                          saving = true;
                          failed = false;
                        });
                        var saved = false;
                        try {
                          saved = await save(temp);
                        } on Exception catch (error) {
                          debugPrint('Color preference save failed: $error');
                        }
                        if (!context.mounted) return;
                        if (saved) {
                          Navigator.pop(context);
                        } else {
                          setDialogState(() {
                            saving = false;
                            failed = true;
                          });
                        }
                      },
                child: Text(AppLocalizations.of(context).apply),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TransferProgressIndicator extends StatelessWidget {
  const _TransferProgressIndicator();

  @override
  Widget build(BuildContext context) {
    return const SizedBox.square(
      dimension: 22,
      child: CircularProgressIndicator(strokeWidth: 2),
    );
  }
}

class _ScrapeConnectionSettingsBody extends StatefulWidget {
  const _ScrapeConnectionSettingsBody({
    required this.database,
    required this.tokens,
    required this.connectionTester,
    this.fc2ConnectionTester,
    this.westernConnectionTester,
  });

  final AppDatabase database;
  final AppLayoutTokens tokens;
  final ScrapeSourceConnectionTester connectionTester;
  final Future<bool> Function(
    ScrapeSourceId,
    ValueChanged<Fc2ConnectionSample>,
  )?
  fc2ConnectionTester;
  final Future<void> Function(
    ScrapeSourceId,
    ValueChanged<WesternConnectionSample>,
  )?
  westernConnectionTester;

  @override
  State<_ScrapeConnectionSettingsBody> createState() =>
      _ScrapeConnectionSettingsBodyState();
}

class _ScrapeConnectionSettingsBodyState
    extends State<_ScrapeConnectionSettingsBody> {
  final _connectionStatuses = <ScrapeSourceId, _ScrapeSourceConnectionStatus>{
    for (final source in ScrapeSourceRegistry.connectionSources)
      source: _ScrapeSourceConnectionStatus.notTested,
  };
  bool _isTestingConnections = false;
  Fc2CommunitySamplesUnavailable? _fc2SamplesUnavailable;
  final _fc2Samples = <ScrapeSourceId, Fc2ConnectionSample>{};
  final _westernSamples = <ScrapeSourceId, WesternConnectionSample>{};

  Future<void> _testConnections() async {
    if (_isTestingConnections) {
      return;
    }

    setState(() {
      _isTestingConnections = true;
      _fc2Samples.clear();
      _westernSamples.clear();
      _fc2SamplesUnavailable = null;
      for (final source in _connectionStatuses.keys) {
        _connectionStatuses[source] = _ScrapeSourceConnectionStatus.testing;
      }
    });

    try {
      for (final source in ScrapeSourceRegistry.connectionSources) {
        if (!mounted) {
          return;
        }

        final testFc2 = widget.fc2ConnectionTester;
        final testWestern = widget.westernConnectionTester;
        await _testConnection(source, () async {
          if (source.isFc2 && testFc2 != null) {
            return testFc2(source, (sample) {
              if (mounted) setState(() => _fc2Samples[source] = sample);
            });
          }
          if ((source == perverzijaSource || source == adultEmbedSource) &&
              testWestern != null) {
            await testWestern(source, (sample) {
              if (mounted) setState(() => _westernSamples[source] = sample);
            });
          } else {
            await widget.connectionTester(source);
          }
          return true;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isTestingConnections = false);
      }
    }
  }

  Future<void> _testConnection(
    ScrapeSourceId source,
    Future<bool> Function() check,
  ) async {
    var status = _ScrapeSourceConnectionStatus.connected;
    Fc2CommunitySamplesUnavailable? unavailable;
    try {
      if (!await check()) status = _ScrapeSourceConnectionStatus.browserOnly;
    } on JavBusVerificationCancelledException {
      status = _ScrapeSourceConnectionStatus.verificationRequired;
    } on Fc2DbAgeConfirmationRequired {
      status = _ScrapeSourceConnectionStatus.verificationRequired;
    } on WebsiteVerificationRequiredException {
      status = _ScrapeSourceConnectionStatus.verificationRequired;
    } on Fc2CommunitySamplesUnavailable catch (error) {
      unavailable = error;
      status = error.verificationOffered
          ? _ScrapeSourceConnectionStatus.verificationRequired
          : _ScrapeSourceConnectionStatus.sampledWorksUnavailable;
    } on CatalogSourceException catch (error) {
      status = switch (error.status) {
        401 || 403 => _ScrapeSourceConnectionStatus.blocked,
        429 => _ScrapeSourceConnectionStatus.rateLimited,
        _ => _ScrapeSourceConnectionStatus.failed,
      };
    } on Object {
      status = _ScrapeSourceConnectionStatus.failed;
    }
    if (!mounted) return;
    setState(() {
      if (source == ScrapeSourceId.fc2cmadb) {
        _fc2SamplesUnavailable = unavailable;
      }
      _connectionStatuses[source] = status;
    });
  }

  Future<void> _showFc2SamplePages(
    Fc2CommunitySamplesUnavailable? results,
  ) async {
    if (_isTestingConnections) return;
    if (results == null || results.attempts.isEmpty) return;
    final choice = await showDialog<Fc2CommunityWorksDenied>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(AppLocalizations.of(context).catalogFc2SamplePages),
        children: [
          for (final attempt in results.attempts)
            ListTile(
              title: Text(attempt.uri.toString()),
              subtitle: Text('HTTP ${attempt.status}'),
              onTap: attempt.canOpenBrowser
                  ? () => Navigator.pop(context, attempt)
                  : null,
            ),
        ],
      ),
    );
    if (!mounted) return;
    if (choice != null) {
      await _testFc2Works(choice.performerId, (client) async {
        try {
          return await client.recheckCommunityWorks(choice);
        } on Fc2CommunityWorksDenied {
          throw results;
        }
      });
    }
  }

  Future<void> _testFc2Works(
    String performerId,
    Future<bool> Function(Fc2CatalogClient) check,
  ) async {
    if (_isTestingConnections) return;
    setState(() {
      _isTestingConnections = true;
      _connectionStatuses[ScrapeSourceId.fc2cmadb] =
          _ScrapeSourceConnectionStatus.testing;
    });
    final client = Fc2CatalogClient(
      websiteAccess: WebsiteSessionManager.forDatabase(widget.database).forSite,
    );
    try {
      await _testConnection(ScrapeSourceId.fc2cmadb, () async {
        final backgroundReadable = await check(client);
        await widget.database.setSetting(
          fc2CommunityConnectionPerformerKey,
          performerId,
        );
        return backgroundReadable;
      });
    } finally {
      client.close();
      if (mounted) setState(() => _isTestingConnections = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final tokens = widget.tokens;
    return _settingsExpansionCard(
      context: context,
      tokens: tokens,
      feedbackId: 'scrape-source-connection-status',
      title: localizations.scrapeSourceConnectionTitle,
      helpText: localizations.scrapeSourceConnectionSubtitle,
      minVerticalPadding: 0,
      child: Column(
        spacing: AppLayoutTokens.settingsOptionGap,
        children: [
          for (final source in ScrapeSourceRegistry.connectionSources)
            _connectionStatusTile(context, source, tokens),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const ValueKey('scrape-source-retest-button'),
              onPressed: _isTestingConnections ? null : _testConnections,
              icon: _isTestingConnections
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh),
              label: Text(
                _isTestingConnections
                    ? localizations.scrapeSourceTesting
                    : localizations.scrapeSourceRetest,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _connectionStatusTile(
    BuildContext context,
    ScrapeSourceId source,
    AppLayoutTokens tokens,
  ) {
    final localizations = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final status =
        _connectionStatuses[source] ?? _ScrapeSourceConnectionStatus.notTested;
    final unavailable = source == ScrapeSourceId.fc2cmadb
        ? _fc2SamplesUnavailable
        : null;
    final isCommunity = source == ScrapeSourceId.fc2cmadb;
    final canVerify =
        !_isTestingConnections &&
        unavailable?.attempts.any((attempt) => attempt.canOpenBrowser) == true;
    final sample = _fc2Samples[source];
    final western = _westernSamples[source];
    String imageStatus(WesternImageCheck check) => switch (check.dimensions) {
      final size? => '${size.width} × ${size.height}',
      null =>
        check.failed
            ? localizations.catalogImageDownloadFailed
            : localizations.dataNotFound,
    };
    final (label, color) = switch (status) {
      _ScrapeSourceConnectionStatus.notTested => (
        localizations.scrapeSourceNotTested,
        colorScheme.onSurfaceVariant,
      ),
      _ScrapeSourceConnectionStatus.testing => (
        localizations.scrapeSourceTesting,
        colorScheme.primary,
      ),
      _ScrapeSourceConnectionStatus.connected => (
        localizations.scrapeSourceConnected,
        colorScheme.tertiary,
      ),
      _ScrapeSourceConnectionStatus.failed => (
        localizations.scrapeSourceConnectionFailed,
        colorScheme.error,
      ),
      _ScrapeSourceConnectionStatus.verificationRequired => (
        localizations.scrapeSourceVerificationRequired,
        colorScheme.primary,
      ),
      _ScrapeSourceConnectionStatus.blocked => (
        localizations.scrapeStatusBlocked,
        colorScheme.error,
      ),
      _ScrapeSourceConnectionStatus.sampledWorksUnavailable => (
        localizations.catalogFc2SampleFailed,
        colorScheme.error,
      ),
      _ScrapeSourceConnectionStatus.browserOnly => (
        localizations.catalogFc2BrowserOnly,
        colorScheme.primary,
      ),
      _ScrapeSourceConnectionStatus.rateLimited => (
        localizations.scrapeStatusRateLimited,
        colorScheme.error,
      ),
    };
    final fc2StatusLabel =
        sample == null ||
            unavailable != null ||
            status == _ScrapeSourceConnectionStatus.browserOnly
        ? label
        : isCommunity && status == _ScrapeSourceConnectionStatus.connected
        ? localizations.catalogFc2ListAvailable
        : localizations.catalogFc2ListStatus(label);

    final name = _annotatedSourceLabel(
      context,
      _sourceLabel(localizations, source),
      note: source == ScrapeSourceId.adultEmbed
          ? localizations.scrapePortraitSupplementLabel
          : null,
    );
    final detailsStyle = Theme.of(context).textTheme.bodySmall;
    return ListTile(
      key: ValueKey('scrape-source-status-${source.name}'),
      minTileHeight: tokens.controlHeight,
      contentPadding: EdgeInsets.zero,
      minVerticalPadding: 0,
      title: Row(
        spacing: AppLayoutTokens.settingsOptionGap,
        children: [
          Expanded(flex: 2, child: name),
          Expanded(
            flex: 3,
            child: DefaultTextStyle.merge(
              style: detailsStyle,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    fc2StatusLabel,
                    textAlign: TextAlign.end,
                    style: TextStyle(color: color),
                  ),
                  if (sample != null)
                    Text(
                      textAlign: TextAlign.end,
                      localizations.catalogFc2ConnectionSample(
                        sample.singleWork
                            ? localizations.scrapeSourceConnected
                            : localizations.scrapeSourceConnectionFailed,
                        switch (sample.cover) {
                          final cover? => '${cover.width} × ${cover.height}',
                          null => localizations.dataNotFound,
                        },
                      ),
                    ),
                  if (western?.cover case final cover?)
                    Text(
                      localizations.catalogCoverCheck(imageStatus(cover)),
                      textAlign: TextAlign.end,
                    ),
                  if (western != null)
                    Text(
                      localizations.catalogPortraitCheck(
                        imageStatus(western.portrait),
                      ),
                      textAlign: TextAlign.end,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
      onTap: canVerify ? () => _showFc2SamplePages(unavailable) : null,
      trailing: canVerify ? const Icon(Icons.chevron_right) : null,
    );
  }
}

class _ScrapeSourcesSettingsBody extends StatefulWidget {
  const _ScrapeSourcesSettingsBody({
    required this.database,
    required this.tokens,
  });

  final AppDatabase database;
  final AppLayoutTokens tokens;

  @override
  State<_ScrapeSourcesSettingsBody> createState() =>
      _ScrapeSourcesSettingsBodyState();
}

class _ScrapeSourcesSettingsBodyState
    extends State<_ScrapeSourcesSettingsBody> {
  late final Future<ScrapeSourceSettings> _settingsFuture;
  ScrapeSourceSettings? _settings;
  Future<void> _saveQueue = Future<void>.value();
  int _selectionVersion = 0;

  @override
  void initState() {
    super.initState();
    // This state is created for each category visit, so reopening the page
    // always reads the latest persisted selection instead of reusing the
    // SettingsView state's initial Future.
    _settingsFuture = _loadScrapeSourceSettings();
  }

  Future<ScrapeSourceSettings> _loadScrapeSourceSettings() async {
    return ScrapeSourceSettings.decodePreferences(
      await widget.database.getSetting(scrapeSourceSettingsKey),
    );
  }

  Future<void> _select({
    ScrapeSourceId? actressDetailsSource,
    List<ScrapeSourceId>? worksSources,
    ScrapeSourceId? aliasSource,
  }) async {
    final current = _settings;
    if (current == null) {
      return;
    }
    final next = current.copyWith(
      actressDetailsSource: actressDetailsSource,
      worksSources: worksSources,
      aliasSource: aliasSource,
    );
    final version = ++_selectionVersion;
    setState(() => _settings = next);
    final save = _saveQueue.then<void>(
      (_) => widget.database.setSetting(
        scrapeSourceSettingsKey,
        next.encode(asPreferences: true),
      ),
    );
    _saveQueue = save.catchError((_) {});
    try {
      await save;
    } catch (_) {
      if (!mounted || version != _selectionVersion) {
        return;
      }
      final persisted = await _loadScrapeSourceSettings();
      if (!mounted || version != _selectionVersion) {
        return;
      }
      setState(() => _settings = persisted);
      AppSnackBar.showError(
        context,
        AppLocalizations.of(context).scrapeSourceSaveFailed,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = widget.tokens;
    return FutureBuilder<ScrapeSourceSettings>(
      future: _settingsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text(l10n.scrapeSourceSaveFailed));
        }
        final settings = _settings ??= snapshot.requireData;
        return ListView(
          padding: EdgeInsets.zero,
          children: [
            for (final group in ScrapeWorksGroup.values) ...[
              if (group != ScrapeWorksGroup.values.first)
                const SizedBox(height: AppLayoutTokens.settingsOptionGap),
              _settingsExpansionCard(
                tokens: tokens,
                context: context,
                feedbackId: 'scrape-sources-${group.name}',
                title: _scrapeGroupLabel(l10n, group),
                helpText: switch (group) {
                  ScrapeWorksGroup.japanese =>
                    '${l10n.scrapeSourcePriorityHint}\n${l10n.scrapeCategoryFallbackDescription}',
                  ScrapeWorksGroup.fc2 => l10n.scrapeSourcePriorityHint,
                  ScrapeWorksGroup.western => null,
                },
                minVerticalPadding: 0,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppLayoutTokens.settingsOptionGap,
                  children: [
                    _worksGroup(context, settings, tokens, group),
                    if (group == ScrapeWorksGroup.japanese)
                      ..._japaneseMetadataSources(context, settings, tokens),
                    if (group == ScrapeWorksGroup.western)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        minTileHeight: tokens.controlHeight,
                        minVerticalPadding: 0,
                        title: _annotatedSourceLabel(
                          context,
                          ScrapeSourceId.adultEmbed.catalogLabel!,
                          note: l10n.scrapePortraitSupplementLabel,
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

  List<Widget> _japaneseMetadataSources(
    BuildContext context,
    ScrapeSourceSettings settings,
    AppLayoutTokens tokens,
  ) {
    final l10n = AppLocalizations.of(context);
    final items = [
      for (final source in [ScrapeSourceId.avwiki, ScrapeSourceId.avbase])
        DropdownMenuItem(
          value: source,
          child: Text(_sourceLabel(l10n, source)),
        ),
    ];
    return [
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _scrapeDropdown(
            context,
            key: const ValueKey('scrape-actress-source'),
            tokens: tokens,
            title: l10n.scrapeSourceDetailsTitle,
            value: settings.actressDetailsSource,
            items: items,
            onChanged: (value) =>
                unawaited(_select(actressDetailsSource: value)),
          ),
          if (settings.fallbackActressDetailsSource case final fallback?)
            _scrapeNote(
              context,
              l10n.scrapeActressDetailsFallback(_sourceLabel(l10n, fallback)),
            ),
        ],
      ),
      _scrapeDropdown(
        context,
        key: const ValueKey('scrape-alias-source'),
        tokens: tokens,
        title: l10n.scrapeSourceAliasTitle,
        value: settings.aliasSource,
        items: items,
        onChanged: (value) => unawaited(_select(aliasSource: value)),
      ),
    ];
  }

  Widget _worksGroup(
    BuildContext context,
    ScrapeSourceSettings settings,
    AppLayoutTokens tokens,
    ScrapeWorksGroup group,
  ) {
    final l10n = AppLocalizations.of(context);
    final selected = settings.worksSources
        .where(group.sources.contains)
        .toList();
    final sources = [
      ...selected,
      ...group.sources.where((source) => !selected.contains(source)),
    ];

    void save(List<ScrapeSourceId> selection) {
      final latest = _settings ?? settings;
      unawaited(
        _select(
          worksSources: [
            for (final item in ScrapeWorksGroup.values)
              ...item == group
                  ? selection
                  : latest.worksSources.where(item.sources.contains),
          ],
        ),
      );
    }

    return ReorderableListView.builder(
      key: PageStorageKey('scrape-works-source-order-${group.name}'),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      itemCount: sources.length,
      onReorderItem: (oldIndex, newIndex) {
        final reordered = [...selected];
        final newPosition = newIndex.clamp(0, selected.length - 1);
        reordered.insert(newPosition, reordered.removeAt(oldIndex));
        save(reordered);
      },
      itemBuilder: (context, index) {
        final source = sources[index];
        final checked = index < selected.length;
        return Padding(
          key: ValueKey('scrape-work-source-row-${source.name}'),
          padding: EdgeInsets.only(
            bottom: index == sources.length - 1
                ? 0
                : AppLayoutTokens.settingsOptionGap,
          ),
          child: CheckboxListTile(
            key: ValueKey(
              'scrape-works-source-${checked ? 'selected' : 'available'}-${source.name}',
            ),
            contentPadding: EdgeInsets.zero,
            minTileHeight: tokens.controlHeight,
            minVerticalPadding: 0,
            value: checked,
            controlAffinity: ListTileControlAffinity.leading,
            title: _annotatedSourceLabel(
              context,
              _sourceLabel(l10n, source),
              note:
                  ScrapeSourceRegistry.categoryEvidenceSources.contains(source)
                  ? l10n.scrapeCategoryFallbackLabel
                  : null,
            ),
            secondary: checked && selected.length > 1
                ? ReorderableDragStartListener(
                    index: index,
                    child: const Icon(Icons.drag_handle),
                  )
                : null,
            onChanged: (_) {
              final latest = (_settings ?? settings).worksSources
                  .where(group.sources.contains)
                  .toList();
              if (!latest.remove(source)) latest.add(source);
              save(latest);
            },
          ),
        );
      },
    );
  }
}

String _scrapeGroupLabel(AppLocalizations l10n, ScrapeWorksGroup group) =>
    switch (group) {
      ScrapeWorksGroup.japanese => l10n.catalogJapaneseSources,
      ScrapeWorksGroup.fc2 => l10n.attrFc2,
      ScrapeWorksGroup.western => l10n.attrWestern,
    };

String _sourceLabel(AppLocalizations localizations, ScrapeSourceId source) {
  return switch (source) {
    ScrapeSourceId.javbus => localizations.scrapeSourceJavBus,
    ScrapeSourceId.avbase => localizations.scrapeSourceAvBase,
    ScrapeSourceId.avwiki => localizations.scrapeSourceAvWiki,
    ScrapeSourceId.fc2db ||
    ScrapeSourceId.fc2cmadb ||
    ScrapeSourceId.perverzija ||
    ScrapeSourceId.adultEmbed ||
    ScrapeSourceId.stashdb => source.catalogLabel!,
  };
}

Widget _annotatedSourceLabel(
  BuildContext context,
  String label, {
  String? note,
}) {
  if (note == null) return Text(label);
  return Wrap(
    spacing: 8,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [Text(label), _scrapeNote(context, note)],
  );
}

Widget _scrapeNote(BuildContext context, String label) {
  final theme = Theme.of(context);
  return Text(
    label,
    style: theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    ),
  );
}

Widget _scrapeDropdown<T>(
  BuildContext context, {
  required Key key,
  required AppLayoutTokens tokens,
  required String title,
  required T value,
  required List<DropdownMenuItem<T>> items,
  required ValueChanged<T?> onChanged,
}) {
  return ConstrainedBox(
    key: key,
    constraints: BoxConstraints(minHeight: tokens.controlHeight),
    child: AppDropdownField<T>(
      initialValue: value,
      isExpanded: true,
      dropdownColor: Theme.of(context).colorScheme.surfaceContainer,
      borderRadius: BorderRadius.circular(AppShapeTokens.popupMenuRadius),
      decoration: InputDecoration(
        labelText: title,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      items: items,
      onChanged: onChanged,
    ),
  );
}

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

class _TransferAvatarPlaceholder extends StatelessWidget {
  const _TransferAvatarPlaceholder();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Theme.of(context).colorScheme.outline),
      ),
      child: const SizedBox(
        width: 64,
        height: 64,
        child: Icon(Icons.person_outline),
      ),
    );
  }
}

class _SettingsCategoryPage extends StatelessWidget {
  const _SettingsCategoryPage({
    required this.controller,
    required this.titleBuilder,
    required this.bodyBuilder,
    this.scrollUnderGlassToolbar = false,
  });

  final SettingsController controller;
  final String Function(BuildContext context) titleBuilder;
  final Widget Function(BuildContext context, AppLayoutTokens tokens)
  bodyBuilder;
  final bool scrollUnderGlassToolbar;

  @override
  Widget build(BuildContext context) {
    return _SettingsInteractionTheme(
      child: AppScaffold(
        scrollUnderGlassToolbar: scrollUnderGlassToolbar,
        appBar: AppBar(
          title: Text(titleBuilder(context)),
          leading: _SettingsTapFeedback(
            id: 'category-back',
            child: AlignedAppBarBackButton(
              expandToToolbar: true,
              verticalOffset: 0,
              onPressed: () => Navigator.pop(context),
            ),
          ),
        ),
        body: AdaptivePageLayout(
          padding: EdgeInsets.zero,
          compactBuilder: (context, tokens) =>
              _buildCategoryBody(context, tokens),
          expandedBuilder: (context, tokens) =>
              _buildCategoryBody(context, tokens),
        ),
      ),
    );
  }

  Widget _buildCategoryBody(BuildContext context, AppLayoutTokens tokens) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: tokens.isCompact
              ? double.infinity
              : tokens.settingsShortContentMaxWidth,
        ),
        child: Padding(
          padding: tokens.pagePadding,
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, _) => bodyBuilder(context, tokens),
          ),
        ),
      ),
    );
  }
}
