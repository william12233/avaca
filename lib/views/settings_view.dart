import 'dart:async';
import 'dart:typed_data';

import 'package:avaca/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../components/frame_image.dart';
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

part 'settings/appearance.dart';
part 'settings/data.dart';
part 'settings/scrape.dart';
part 'settings/scrape_preferences.dart';
part 'settings/system.dart';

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
