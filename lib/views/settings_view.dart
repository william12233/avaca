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
import 'catalog_card_picker.dart';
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

AppLayoutTokens _settingsTokensForContext(BuildContext context) {
  return AppLayoutPolicy.resolve(
    BoxConstraints.tightFor(width: MediaQuery.sizeOf(context).width),
  );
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
            const SizedBox(height: 8),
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
            const SizedBox(height: 8),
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
            const SizedBox(height: 8),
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
            const SizedBox(height: 8),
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
        const SizedBox(height: 12),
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
        const SizedBox(height: 12),
        AppMotionControl(
          enabled: appearance.motionEnabled,
          tokens: tokens,
          onChanged: (enabled) => _saveAppearancePreference(
            context,
            () => controller.motionEnabledChanged(enabled),
          ),
        ),
      ],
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
        const SizedBox(height: 12),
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
            const SizedBox(height: 8),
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
            const SizedBox(height: 8),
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
        const SizedBox(height: 8),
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
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _settingsExpansionCard(
          tokens: tokens,
          context: context,
          feedbackId: 'scrape-sources',
          icon: Icons.source_outlined,
          title: localizations.scrapeSources,
          child: _buildScrapeSourcesSettings(context, shrinkWrap: true),
        ),
        const SizedBox(height: 12),
        _ScrapePreferencesSettingsBody(database: widget.db, tokens: tokens),
        const SizedBox(height: 8),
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
        const SizedBox(height: 8),
        _settingsExpansionCard(
          tokens: tokens,
          context: context,
          feedbackId: 'scrape-prefix-route-rules',
          icon: Icons.route_outlined,
          title: localizations.prefixRouteRulesTitle,
          helpText: localizations.prefixRouteRulesSubtitle,
          child: _buildPrefixRouteRulesSettings(context, shrinkWrap: true),
        ),
      ],
    );
  }

  Widget _buildScrapeSourcesSettings(
    BuildContext context, {
    bool shrinkWrap = false,
  }) {
    return _ScrapeSourcesSettingsBody(
      database: widget.db,
      connectionTester:
          widget.scrapeSourceConnectionTester ?? _checkScrapeSourceConnection,
      fc2ConnectionTester: widget.scrapeSourceConnectionTester == null
          ? _checkFc2Connection
          : null,
      westernConnectionTester: widget.scrapeSourceConnectionTester == null
          ? (source, onSample) =>
                _checkScrapeSourceConnection(source, onWesternSample: onSample)
          : null,
      shrinkWrap: shrinkWrap,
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
      const SizedBox(height: 8),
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
      childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      backgroundColor: fill,
      collapsedBackgroundColor: fill,
      shape: shape,
      collapsedShape: shape,
      clipBehavior: Clip.antiAlias,
      expansionAnimationStyle: AppMotion.expansionOf(context),
      leading: icon == null ? null : Icon(icon),
      title: _settingsTitle(context, title: title, helpText: helpText),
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
      childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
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
    return Column(
      children: controller.customColors.entries
          .map((entry) => _customColorTile(context, tokens, entry))
          .toList(),
    );
  }

  Widget _customColorTile(
    BuildContext context,
    AppLayoutTokens tokens,
    MapEntry<String, Color> entry,
  ) {
    return ListTile(
      minTileHeight: tokens.controlHeight,
      title: Text(_colorLabel(context, entry.key)),
      trailing: _colorPreview(entry.value),
      onTap: () => _openColorPicker(context, entry.key),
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

  Future<void> _openColorPicker(BuildContext context, String key) async {
    Color temp = controller.customColors[key]!;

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
            title: Text(
              AppLocalizations.of(
                context,
              ).adjustColorTitle(_colorLabel(context, key)),
            ),
            content: SingleChildScrollView(
              child: ColorPicker(
                pickerColor: temp,
                onColorChanged: (color) {
                  setDialogState(() => temp = color);
                },
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(AppLocalizations.of(context).cancel),
              ),
              FilledButton(
                onPressed: () async {
                  controller.customColors[key] = temp;
                  await controller.saveCustomTheme();
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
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

class _ScrapeSourcesSettingsBody extends StatefulWidget {
  const _ScrapeSourcesSettingsBody({
    required this.database,
    required this.connectionTester,
    this.fc2ConnectionTester,
    this.westernConnectionTester,
    this.shrinkWrap = false,
  });

  final AppDatabase database;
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
  final bool shrinkWrap;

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
  final _connectionStatuses = <ScrapeSourceId, _ScrapeSourceConnectionStatus>{
    for (final source in ScrapeSourceRegistry.connectionSources)
      source: _ScrapeSourceConnectionStatus.notTested,
  };
  bool _isTestingConnections = false;
  Fc2CommunitySamplesUnavailable? _fc2SamplesUnavailable;
  final _fc2Samples = <ScrapeSourceId, Fc2ConnectionSample>{};
  final _westernSamples = <ScrapeSourceId, WesternConnectionSample>{};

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
    if (results == null || results.attempts.isEmpty) {
      await _testFc2ProfileUrl();
      return;
    }
    final choice = await showDialog<Object>(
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
          ListTile(
            leading: const Icon(Icons.link),
            title: Text(AppLocalizations.of(context).catalogAddProfile),
            onTap: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (choice is Fc2CommunityWorksDenied) {
      await _testFc2Works(choice.performerId, (client) async {
        try {
          return await client.recheckCommunityWorks(choice);
        } on Fc2CommunityWorksDenied {
          throw results;
        }
      });
    } else if (choice == true) {
      await _testFc2ProfileUrl();
    }
  }

  Future<void> _testFc2ProfileUrl() async {
    final l10n = AppLocalizations.of(context);
    final input = await showCatalogTextDialog(
      context,
      title: l10n.catalogAddProfile,
      label: l10n.catalogProfileUrl,
      action: l10n.webAccessRetest,
    );
    if (!mounted || input == null) return;
    final profile = Fc2CatalogClient.readPerformerUrl(input);
    if (profile?.$1 != ScrapeSourceId.fc2cmadb) {
      AppSnackBar.showError(context, l10n.catalogProfileUrl);
      return;
    }
    final id = profile!.$2;
    await _testFc2Works(id, (client) => client.checkCommunityProfile(id));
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
    return FutureBuilder<ScrapeSourceSettings>(
      key: const PageStorageKey('scrape-source-settings-loader'),
      future: _settingsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Text(AppLocalizations.of(context).scrapeSourceSaveFailed),
          );
        }
        _settings ??= snapshot.data ?? const ScrapeSourceSettings();
        final settings = _settings!;
        final localizations = AppLocalizations.of(context);
        final tokens = _settingsTokensForContext(context);
        return ListView(
          key: const PageStorageKey('scrape-source-settings-scroll'),
          padding: EdgeInsets.zero,
          shrinkWrap: widget.shrinkWrap,
          physics: widget.shrinkWrap
              ? const NeverScrollableScrollPhysics()
              : null,
          children: [
            _connectionStatusSelector(context, tokens),
            const SizedBox(height: 12),
            _sourceSelector<ScrapeSourceId>(
              key: const PageStorageKey('scrape-actress-source'),
              tokens: tokens,
              title: localizations.scrapeSourceDetailsTitle,
              value: settings.actressDetailsSource,
              options: [
                (ScrapeSourceId.avwiki, localizations.scrapeSourceAvWiki),
                (ScrapeSourceId.avbase, localizations.scrapeSourceAvBase),
              ],
              onChanged: (value) =>
                  unawaited(_select(actressDetailsSource: value)),
            ),
            const SizedBox(height: 12),
            _worksSourceSelector(context, settings, tokens),
            const SizedBox(height: 12),
            _sourceSelector<ScrapeSourceId>(
              key: const PageStorageKey('scrape-alias-source'),
              tokens: tokens,
              title: localizations.scrapeSourceAliasTitle,
              value: settings.aliasSource,
              options: [
                (ScrapeSourceId.avwiki, localizations.scrapeSourceAvWiki),
                (ScrapeSourceId.avbase, localizations.scrapeSourceAvBase),
              ],
              onChanged: (value) => unawaited(_select(aliasSource: value)),
            ),
          ],
        );
      },
    );
  }

  Widget _connectionStatusSelector(
    BuildContext context,
    AppLayoutTokens tokens,
  ) {
    final localizations = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;

    return _settingsCard(
      context,
      color: colorScheme.surfaceContainer,
      child: ListTileTheme.merge(
        horizontalTitleGap: AppHelpTitleRow.gap,
        child: ExpansionTile(
          expansionAnimationStyle: AppMotion.instantIfReduced(context),
          key: const PageStorageKey('scrape-source-connection-status'),
          minTileHeight: tokens.controlHeight,
          title: _settingsOptionTitle(
            context,
            title: localizations.scrapeSourceConnectionTitle,
            helpText: localizations.scrapeSourceConnectionSubtitle,
          ),
          shape: const Border(),
          collapsedShape: const Border(),
          clipBehavior: Clip.antiAlias,
          children: [
            for (final source in ScrapeSourceRegistry.connectionSources)
              _connectionStatusTile(context, source, tokens),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: SizedBox(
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
            ),
          ],
        ),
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
    final canOpenPages =
        unavailable?.attempts.any((attempt) => attempt.canOpenBrowser) == true;
    final canTestProfile = source == ScrapeSourceId.fc2cmadb;
    final sample = _fc2Samples[source];
    final western = _westernSamples[source];
    String imageStatus(WesternImageCheck check) => switch (check.dimensions) {
      final size? => '${size.width} × ${size.height}',
      null =>
        check.failed
            ? localizations.catalogImageDownloadFailed
            : localizations.dataNotFound,
    };
    final (label, icon, color) = switch (status) {
      _ScrapeSourceConnectionStatus.notTested => (
        localizations.scrapeSourceNotTested,
        Icons.help_outline,
        Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      _ScrapeSourceConnectionStatus.testing => (
        localizations.scrapeSourceTesting,
        Icons.sync,
        Theme.of(context).colorScheme.primary,
      ),
      _ScrapeSourceConnectionStatus.connected => (
        localizations.scrapeSourceConnected,
        Icons.check_circle_outline,
        Theme.of(context).colorScheme.tertiary,
      ),
      _ScrapeSourceConnectionStatus.failed => (
        localizations.scrapeSourceConnectionFailed,
        Icons.error_outline,
        Theme.of(context).colorScheme.error,
      ),
      _ScrapeSourceConnectionStatus.verificationRequired => (
        localizations.scrapeSourceVerificationRequired,
        Icons.verified_user_outlined,
        Theme.of(context).colorScheme.primary,
      ),
      _ScrapeSourceConnectionStatus.blocked => (
        localizations.scrapeStatusBlocked,
        Icons.block_outlined,
        colorScheme.error,
      ),
      _ScrapeSourceConnectionStatus.sampledWorksUnavailable => (
        localizations.catalogFc2SampleFailed,
        Icons.block_outlined,
        colorScheme.error,
      ),
      _ScrapeSourceConnectionStatus.browserOnly => (
        localizations.catalogFc2BrowserOnly,
        Icons.language_outlined,
        colorScheme.primary,
      ),
      _ScrapeSourceConnectionStatus.rateLimited => (
        localizations.scrapeStatusRateLimited,
        Icons.schedule_outlined,
        colorScheme.error,
      ),
    };

    return ListTile(
      key: ValueKey('scrape-source-status-${source.name}'),
      minTileHeight: tokens.controlHeight,
      title: Text(_sourceLabel(localizations, source)),
      subtitle: western != null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label),
                if (western.cover case final cover?)
                  Text(localizations.catalogCoverCheck(imageStatus(cover))),
                Text(
                  localizations.catalogPortraitCheck(
                    imageStatus(western.portrait),
                  ),
                ),
              ],
            )
          : unavailable != null ||
                sample != null ||
                status == _ScrapeSourceConnectionStatus.browserOnly
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  unavailable != null ||
                          status == _ScrapeSourceConnectionStatus.browserOnly
                      ? label
                      : source == ScrapeSourceId.fc2cmadb &&
                            status == _ScrapeSourceConnectionStatus.connected
                      ? localizations.catalogFc2ListAvailable
                      : localizations.catalogFc2ListStatus(label),
                  style: TextStyle(color: color),
                ),
                if (sample != null)
                  Text(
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
              ],
            )
          : null,
      onTap: !_isTestingConnections && canTestProfile
          ? () => _showFc2SamplePages(unavailable)
          : null,
      trailing:
          canOpenPages ||
              (canTestProfile &&
                  (sample != null ||
                      status == _ScrapeSourceConnectionStatus.browserOnly))
          ? Icon(Icons.chevron_right, color: color)
          : sample != null || western != null
          ? Icon(icon, color: color)
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 20, color: color),
                const SizedBox(width: 6),
                Text(label, style: TextStyle(color: color)),
                if (canTestProfile) const Icon(Icons.chevron_right, size: 18),
              ],
            ),
    );
  }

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

  Widget _worksSourceSelector(
    BuildContext context,
    ScrapeSourceSettings settings,
    AppLayoutTokens tokens,
  ) {
    final localizations = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;

    return _settingsCard(
      context,
      color: colorScheme.surfaceContainer,
      child: ListTileTheme.merge(
        horizontalTitleGap: AppHelpTitleRow.gap,
        child: ExpansionTile(
          expansionAnimationStyle: AppMotion.instantIfReduced(context),
          key: const PageStorageKey('scrape-works-source'),
          minTileHeight: tokens.controlHeight,
          shape: const Border(),
          collapsedShape: const Border(),
          clipBehavior: Clip.antiAlias,
          title: _settingsOptionTitle(
            context,
            title: localizations.scrapeSourceWorksTitle,
            helpText: localizations.scrapeSourcePriorityHint,
          ),
          children: [
            for (final group in ScrapeWorksGroup.values)
              ..._worksGroup(context, settings, tokens, group),
          ],
        ),
      ),
    );
  }

  List<Widget> _worksGroup(
    BuildContext context,
    ScrapeSourceSettings settings,
    AppLayoutTokens tokens,
    ScrapeWorksGroup group,
  ) {
    final l10n = AppLocalizations.of(context);
    final selected = settings.worksSources
        .where(group.sources.contains)
        .toList();
    final title = switch (group) {
      ScrapeWorksGroup.japanese => l10n.catalogJapaneseSources,
      ScrapeWorksGroup.fc2 => l10n.attrFc2,
      ScrapeWorksGroup.western => l10n.attrWestern,
    };

    void save(List<ScrapeSourceId> sources) {
      unawaited(
        _select(
          worksSources: [
            for (final item in ScrapeWorksGroup.values)
              ...item == group
                  ? sources
                  : settings.worksSources.where(item.sources.contains),
          ],
        ),
      );
    }

    Widget label(ScrapeSourceId source) => Text(_sourceLabel(l10n, source));
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Text(title, style: Theme.of(context).textTheme.titleSmall),
        ),
      ),
      ReorderableListView.builder(
        key: PageStorageKey('scrape-works-source-order-${group.name}'),
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        buildDefaultDragHandles: false,
        itemCount: selected.length,
        onReorderItem: (oldIndex, newIndex) {
          final reordered = [...selected];
          reordered.insert(newIndex, reordered.removeAt(oldIndex));
          save(reordered);
        },
        itemBuilder: (context, index) {
          final source = selected[index];
          return CheckboxListTile(
            key: ValueKey('scrape-works-source-selected-${source.name}'),
            minTileHeight: tokens.controlHeight,
            value: true,
            controlAffinity: ListTileControlAffinity.leading,
            title: label(source),
            secondary: ReorderableDragStartListener(
              index: index,
              child: const Icon(Icons.drag_handle),
            ),
            onChanged: (_) =>
                save(selected.where((item) => item != source).toList()),
          );
        },
      ),
      for (final source in group.sources.where(
        (source) => !selected.contains(source),
      ))
        CheckboxListTile(
          key: ValueKey('scrape-works-source-available-${source.name}'),
          minTileHeight: tokens.controlHeight,
          value: false,
          controlAffinity: ListTileControlAffinity.leading,
          title: label(source),
          onChanged: (_) => save([...selected, source]),
        ),
    ];
  }

  Widget _sourceSelector<T>({
    required Key key,
    required AppLayoutTokens tokens,
    required String title,
    required T value,
    required List<(T, String)> options,
    required ValueChanged<T?> onChanged,
  }) {
    final colorScheme = Theme.of(context).colorScheme;

    return _settingsCard(
      context,
      color: colorScheme.surfaceContainer,
      child: ExpansionTile(
        expansionAnimationStyle: AppMotion.instantIfReduced(context),
        key: key,
        minTileHeight: tokens.controlHeight,
        shape: const Border(),
        collapsedShape: const Border(),
        clipBehavior: Clip.antiAlias,
        title: Text(title),
        children: [
          RadioGroup<T>(
            groupValue: value,
            onChanged: onChanged,
            child: Column(
              children: [
                for (final option in options)
                  RadioListTile<T>(
                    value: option.$1,
                    minTileHeight: tokens.controlHeight,
                    title: Text(option.$2),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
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
  WorkScrapeOptions? options;

  @override
  void initState() {
    super.initState();
    _optionsFuture = _loadOptions();
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<WorkScrapeOptions> _loadOptions() async {
    try {
      final loaded = WorkScrapeOptions.decode(
        await widget.database.getSetting('works_scrape_options'),
      );
      if (mounted) setState(() => options = loaded);
      return loaded;
    } catch (_) {
      const fallback = WorkScrapeOptions();
      if (mounted) setState(() => options = fallback);
      return fallback;
    }
  }

  Future<void> _update(WorkScrapeOptions next) async {
    if (!mounted) return;
    setState(() => options = next);
    try {
      await widget.database.setSetting('works_scrape_options', next.encode());
    } catch (_) {
      // Keep the in-memory preference usable when the settings store is busy.
    }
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
    final selected = current.selectedCategories.toSet();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _settingsOptionTitle(
          context,
          title: localizations.scrapeCategoryWhitelist,
          helpText: localizations.scrapeCategoryWhitelistDescription,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final category in ScrapeWorkCategory.values)
              FilterChip(
                key: ValueKey('scrape-category-${category.storageValue}'),
                label: Text(_categoryLabel(localizations, category)),
                selected: selected.contains(category),
                onSelected: (value) {
                  final next = [...selected];
                  if (value) {
                    next.add(category);
                  } else {
                    next.remove(category);
                  }
                  unawaited(
                    _update(
                      current.copyWith(
                        selectedCategories: List.unmodifiable(next),
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          localizations.scrapeCategorySourceSupport,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    return FutureBuilder<WorkScrapeOptions>(
      future: _optionsFuture,
      builder: (context, snapshot) {
        final current = options ?? snapshot.data;
        if (current == null) {
          return const Center(child: CircularProgressIndicator());
        }
        return _settingsCard(
          context,
          key: const Key('settings-scrape-preferences'),
          color: Theme.of(context).colorScheme.surfaceContainer,
          child: Padding(
            key: const Key('scrape-preferences-padding'),
            padding: const EdgeInsets.fromLTRB(8, 7, 8, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: widget.tokens.controlHeight,
                  child: AppDropdownField<bool>(
                    key: const Key('scrape-existing-data-policy'),
                    initialValue: current.fillMissingOnly,
                    isExpanded: true,
                    elevation: 3,
                    dropdownColor: Theme.of(
                      context,
                    ).colorScheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(
                      AppShapeTokens.popupMenuRadius,
                    ),
                    decoration: InputDecoration(
                      labelText: localizations.scrapeExistingData,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          AppShapeTokens.defaultCardRadius,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          AppShapeTokens.defaultCardRadius,
                        ),
                        borderSide: BorderSide(
                          color: Theme.of(context).colorScheme.outline,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          AppShapeTokens.defaultCardRadius,
                        ),
                        borderSide: BorderSide(
                          color: Theme.of(context).colorScheme.primary,
                          width: 2,
                        ),
                      ),
                      isDense: true,
                    ),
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
                        unawaited(
                          _update(current.copyWith(fillMissingOnly: value)),
                        );
                      }
                    },
                  ),
                ),
                const SizedBox(height: 12),
                _categorySelector(localizations, current),
                const SizedBox(height: 4),
                SwitchListTile(
                  key: const Key('scrape-aliases-switch'),
                  contentPadding: EdgeInsets.zero,
                  minTileHeight: widget.tokens.controlHeight,
                  minVerticalPadding: 0,
                  title: Text(localizations.scrapeAliases),
                  value: current.scrapeAliases,
                  onChanged: (value) => unawaited(
                    _update(current.copyWith(scrapeAliases: value)),
                  ),
                ),
                SwitchListTile(
                  key: const Key('scrape-replace-actress-image-switch'),
                  contentPadding: EdgeInsets.zero,
                  minTileHeight: widget.tokens.controlHeight,
                  minVerticalPadding: 0,
                  title: Text(localizations.replaceActressImage),
                  value: current.replaceActressImage,
                  onChanged: (value) => unawaited(
                    _update(current.copyWith(replaceActressImage: value)),
                  ),
                ),
              ],
            ),
          ),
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
