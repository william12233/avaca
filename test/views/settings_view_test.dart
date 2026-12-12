import 'package:avaca/components/app_glass_menus.dart';
import 'package:avaca/components/app_glass_surface.dart';
import 'package:avaca/core/config.dart';
import 'package:avaca/core/database.dart';
import 'package:avaca/core/layout.dart';
import 'package:avaca/core/app_motion.dart';
import 'package:avaca/core/shapes.dart';
import 'package:avaca/l10n/app_localizations.dart';
import 'package:avaca/models/scrape_job.dart';
import 'package:avaca/models/scrape_source_settings.dart';
import 'package:avaca/models/scrape_work_category.dart';
import 'package:avaca/models/work_scrape_options.dart';
import 'package:avaca/services/catalog/confirmed_catalog_source.dart';
import 'package:avaca/services/catalog/fc2_source.dart';
import 'package:avaca/services/javbus/prefix_route_repository.dart';
import 'package:avaca/services/javbus/javbus_verification.dart';
import 'package:avaca/services/javbus/work_image_route_resolver.dart';
import 'package:avaca/services/scrape_job_coordinator.dart';
import 'package:avaca/services/scrape_job_repository.dart';
import 'package:avaca/views/settings_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'motion_enabled': false,
      'theme_mode': 'system',
      'pure_black': true,
      'app_locale': 'en',
    });
  });

  testWidgets('settings root shows categories but hides their details', (
    tester,
  ) async {
    await _pumpSettings(tester);

    expect(find.text('Theme & Appearance'), findsOneWidget);
    expect(find.text('Interface'), findsOneWidget);
    expect(find.text('Scrape settings'), findsOneWidget);
    expect(find.text('Data management'), findsOneWidget);
    expect(find.text('System & About'), findsOneWidget);
    expect(find.byIcon(Icons.palette_outlined), findsOneWidget);
    expect(find.byIcon(Icons.language), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right), findsNothing);
    _expectBorderlessCategoryCard(tester, 'Theme & Appearance');
    _expectBorderlessCategoryCard(tester, 'Interface');
    _expectBorderlessCategoryCard(tester, 'Data management');
    _expectBorderlessCategoryCard(tester, 'System & About');
    expect(find.text('Appearance'), findsNothing);
    expect(find.text('Language'), findsNothing);
    expect(find.text('Pure Black AMOLED'), findsNothing);
  });

  testWidgets('settings back button aligns with the app bar title', (
    tester,
  ) async {
    await _pumpSettings(tester);
    await tester.tap(find.text('Theme & Appearance'));
    await tester.pumpAndSettle();

    final backRect = tester.getRect(find.byIcon(Icons.arrow_back));
    final titleRect = tester.getRect(
      find.widgetWithText(AppBar, 'Theme & Appearance'),
    );
    expect(backRect.center.dy, closeTo(titleRect.center.dy, 0.5));
  });

  testWidgets('data management keeps transfer and health actions together', (
    tester,
  ) async {
    await _pumpSettings(tester);

    await tester.tap(find.text('Data management'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Data management'), findsOneWidget);
    expect(find.text('Export data'), findsOneWidget);
    expect(find.text('Import data'), findsOneWidget);
    expect(find.text('Data health'), findsOneWidget);
    expect(find.text('Scrape jobs'), findsNothing);

    final exportHelp = find.byTooltip(
      'Choose a destination for a complete ZIP backup.',
    );
    expect(exportHelp, findsNothing);
    final exportArrow = find.descendant(
      of: find.byKey(const PageStorageKey('data-transfer-export')),
      matching: find.byIcon(Icons.expand_more),
    );
    final importArrow = find.descendant(
      of: find.byKey(const ValueKey('data-transfer-import')),
      matching: find.byIcon(Icons.chevron_right),
    );
    expect(tester.getCenter(exportArrow).dx, tester.getCenter(importArrow).dx);
    expect(
      tester.getTopLeft(find.text('Export data')).dx,
      tester.getTopLeft(find.text('Import data')).dx,
    );
    expect(
      tester.getTopLeft(find.text('Export data')).dx,
      tester.getTopLeft(find.text('Data health')).dx,
    );
    expect(find.byIcon(Icons.file_upload_outlined), findsNothing);
    expect(find.byIcon(Icons.file_download_outlined), findsNothing);
  });

  testWidgets('system and about expands GitHub and feedback links inline', (
    tester,
  ) async {
    final openedUrls = <Uri>[];

    await _pumpSettings(
      tester,
      externalUrlLauncher: (uri) async {
        openedUrls.add(uri);
        return true;
      },
    );

    await tester.tap(find.text('System & About'));
    await tester.pumpAndSettle();

    final settingsTileHeight = AppLayoutPolicy.resolve(
      BoxConstraints.tight(tester.view.physicalSize),
    ).controlHeight;
    expect(find.text('About'), findsOneWidget);
    expect(find.byIcon(Icons.info_outline), findsNothing);
    expect(
      tester
          .getSize(find.byKey(const PageStorageKey('system-software-update')))
          .height,
      settingsTileHeight,
    );
    expect(
      tester.getSize(find.byKey(const PageStorageKey('system-about'))).height,
      settingsTileHeight,
    );

    await tester.tap(find.text('About'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'System & About'), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'About'), findsNothing);
    expect(find.text('github'), findsOneWidget);
    expect(find.text('Feedback'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right), findsNWidgets(2));
    expect(find.byIcon(Icons.open_in_new), findsNothing);

    await tester.tap(find.text('github'));
    await tester.pump();
    await tester.tap(find.text('Feedback'));
    await tester.pump();

    expect(openedUrls, [
      Uri.parse('https://github.com/william12233/avaca'),
      Uri.parse('https://github.com/william12233/avaca/issues'),
    ]);
  });

  testWidgets('scrape jobs card opens the job page directly', (tester) async {
    await _pumpSettings(tester, withScrapeJobs: true);
    await tester.tap(find.text('Scrape settings'));
    await tester.pumpAndSettle();

    final jobsCard = find.byKey(const ValueKey('scrape-jobs'));
    await tester.ensureVisible(jobsCard);
    await tester.pumpAndSettle();
    expect(find.byKey(const PageStorageKey('scrape-jobs')), findsNothing);

    await tester.tap(jobsCard);
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Scrape jobs'), findsOneWidget);
    expect(find.text('There are no scrape jobs yet.'), findsOneWidget);
  });

  testWidgets('scrape settings expands Prefix route rules inline', (
    tester,
  ) async {
    await _pumpSettings(tester);

    await tester.tap(find.text('Scrape settings'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Prefix route rules'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Prefix route rules'), findsOneWidget);
    await tester.tap(find.text('Prefix route rules'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Scrape settings'), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'Prefix route rules'), findsNothing);
    expect(find.text('0 learned Prefix rules'), findsOneWidget);
    expect(find.byKey(const ValueKey('prefix-route-import')), findsOneWidget);
    expect(find.byKey(const ValueKey('prefix-route-export')), findsOneWidget);
    expect(
      find.text('No Prefix route rules have been learned yet.'),
      findsOneWidget,
    );
  });

  testWidgets('Prefix route detail supports a manual override', (tester) async {
    await _pumpSettings(tester);
    final database = tester
        .state<_SettingsHarnessState>(find.byType(_SettingsHarness))
        .database;
    final repository = PrefixRouteRepository.forDatabase(database);
    await repository.recordSuccess(
      prefix: 'SONE',
      family: WorkImageNormalizationFamily.dmmStandard,
    );

    await tester.tap(find.text('Scrape settings'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Prefix route rules'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Prefix route rules'));
    await tester.pumpAndSettle();
    final sone = find.text('SONE');
    await tester.ensureVisible(sone);
    await tester.pumpAndSettle();
    await tester.tap(sone);
    await tester.pumpAndSettle();

    expect(find.text('Known candidates'), findsOneWidget);
    expect(find.text('Manual override'), findsOneWidget);

    final trigger = find.byKey(AppDropdownField.triggerKey);
    await tester.ensureVisible(trigger);
    await tester.pumpAndSettle();
    await tester.tap(trigger);
    await tester.pumpAndSettle();
    final manualOption = find.widgetWithText(ListTile, 'MGStage Prestige');
    await tester.ensureVisible(manualOption);
    await tester.pumpAndSettle();
    await tester.tap(manualOption);
    await tester.pumpAndSettle();

    expect(
      repository.ruleFor('sone')?.manualOverride,
      WorkImageNormalizationFamily.mgstagePrestige,
    );
    expect(
      repository
          .ruleFor('sone')
          ?.candidates
          .firstWhere(
            (candidate) =>
                candidate.family == WorkImageNormalizationFamily.dmmStandard,
          )
          .successCount,
      1,
    );

    await tester.ensureVisible(trigger);
    await tester.pumpAndSettle();
    await tester.tap(trigger);
    await tester.pumpAndSettle();
    final automatic = find
        .descendant(
          of: find.byKey(AppDropdownField.panelKey),
          matching: find.byType(ListTile),
        )
        .first;
    await tester.ensureVisible(automatic);
    await tester.pumpAndSettle();
    await tester.tap(automatic);
    await tester.pumpAndSettle();
    expect(repository.ruleFor('sone')?.manualOverride, isNull);
  });

  testWidgets('scrape sources persist detail and supported work selections', (
    tester,
  ) async {
    await _pumpSettings(tester);

    await tester.tap(find.text('Scrape settings'));
    await tester.pumpAndSettle();

    await _openScrapeSettingsPage(tester, 'Scrape source websites');
    expect(find.byType(ExpansionTile), findsNWidgets(3));
    expect(find.byType(CheckboxListTile), findsNothing);
    expect(find.text('Actress details source'), findsNothing);
    _expectBorderlessExpansionTile(tester, 'Japanese');
    await _openScrapeSettingsPage(tester, 'Japanese');
    expect(find.text('Actress details source'), findsOneWidget);
    expect(find.text('Actress aliases source'), findsOneWidget);
    expect(find.text('Fallback: AvBase'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('scrape-actress-source')));
    await tester.pumpAndSettle();
    final avBaseOption = find.descendant(
      of: find.byKey(AppDropdownField.panelKey),
      matching: find.widgetWithText(ListTile, 'AvBase'),
    );
    await tester.ensureVisible(avBaseOption);
    await tester.pumpAndSettle();
    await tester.tap(avBaseOption);
    await tester.pumpAndSettle();
    expect(find.text('Fallback: AV-Wiki'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('scrape-alias-source')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(avBaseOption);
    await tester.pumpAndSettle();
    await tester.tap(avBaseOption);
    await tester.pumpAndSettle();

    final categoryFallback = find.text('Category fallback');
    expect(categoryFallback, findsNWidgets(3));
    expect(
      tester
          .widget<CheckboxListTile>(
            find.widgetWithText(CheckboxListTile, 'JavBus'),
          )
          .value,
      isTrue,
    );
    final availableAvBase = find.byKey(
      const ValueKey('scrape-works-source-available-avbase'),
    );
    expect(
      find.descendant(of: availableAvBase, matching: categoryFallback),
      findsOneWidget,
    );
    final javbus = find.byKey(
      const ValueKey('scrape-works-source-selected-javbus'),
    );
    expect(
      tester.getRect(availableAvBase).top - tester.getRect(javbus).bottom,
      AppLayoutTokens.settingsOptionGap,
    );
    await tester.ensureVisible(availableAvBase);
    await tester.pumpAndSettle();
    await tester.tap(availableAvBase);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.drag_handle), findsNWidgets(2));
    final selectedAvBase = find.byKey(
      const ValueKey('scrape-works-source-selected-avbase'),
    );
    expect(
      find.descendant(of: selectedAvBase, matching: categoryFallback),
      findsOneWidget,
    );
    await tester.ensureVisible(selectedAvBase);
    await tester.pumpAndSettle();
    await tester.drag(
      find.descendant(
        of: selectedAvBase,
        matching: find.byIcon(Icons.drag_handle),
      ),
      const Offset(0, -180),
    );
    await tester.pumpAndSettle();
    final availableAvWiki = find.byKey(
      const ValueKey('scrape-works-source-available-avwiki'),
    );
    await tester.ensureVisible(availableAvWiki);
    await tester.pumpAndSettle();
    await tester.tap(availableAvWiki);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('scrape-works-source-selected-avwiki')),
      findsOneWidget,
    );

    final database = tester
        .state<_SettingsHarnessState>(find.byType(_SettingsHarness))
        .database;
    final settings = ScrapeSourceSettings.decodePreferences(
      await database.getSetting(scrapeSourceSettingsKey),
    );
    expect(settings.actressDetailsSource, ScrapeSourceId.avbase);
    expect(settings.worksSources, [
      ScrapeSourceId.avbase,
      ScrapeSourceId.javbus,
      ScrapeSourceId.avwiki,
      ScrapeSourceId.fc2db,
      ScrapeSourceId.perverzija,
    ]);
    expect(settings.aliasSource, ScrapeSourceId.avbase);

    // Reopening the category must read the latest persisted pair rather than
    // restoring either source's default.
    await tester.pageBack();
    await tester.pumpAndSettle();
    await _openScrapeSettingsPage(tester, 'Scrape source websites');
    expect(find.byType(CheckboxListTile), findsNothing);
    await _openScrapeSettingsPage(tester, 'Japanese');
    expect(find.text('Fallback: AV-Wiki'), findsOneWidget);
    final aliasDropdown = find.byKey(const ValueKey('scrape-alias-source'));
    expect(
      tester.widget<AppDropdownField<ScrapeSourceId>>(aliasDropdown).value,
      ScrapeSourceId.avbase,
    );
    expect(find.widgetWithText(CheckboxListTile, 'JavBus'), findsOneWidget);

    final reopenedSettings = ScrapeSourceSettings.decodePreferences(
      await database.getSetting(scrapeSourceSettingsKey),
    );
    expect(reopenedSettings.actressDetailsSource, ScrapeSourceId.avbase);
    expect(reopenedSettings.worksSources, [
      ScrapeSourceId.avbase,
      ScrapeSourceId.javbus,
      ScrapeSourceId.avwiki,
      ScrapeSourceId.fc2db,
      ScrapeSourceId.perverzija,
    ]);
    expect(reopenedSettings.aliasSource, ScrapeSourceId.avbase);
  });

  testWidgets('scrape source connections can be retested and verified', (
    tester,
  ) async {
    final testedSources = <ScrapeSourceId>[];

    await _pumpSettings(
      tester,
      scrapeSourceConnectionTester: (source) async {
        testedSources.add(source);
        switch (source) {
          case ScrapeSourceId.javbus:
            throw const JavBusVerificationCancelledException();
          case ScrapeSourceId.fc2db:
            throw const Fc2DbAgeConfirmationRequired();
          case ScrapeSourceId.fc2cmadb:
            throw const CatalogSourceException(
              ScrapeSourceId.fc2cmadb,
              'Profile blocked.',
              status: 403,
            );
          case ScrapeSourceId.stashdb:
            fail('Retired source must not be tested.');
          case ScrapeSourceId.avbase:
          case ScrapeSourceId.avwiki:
          case ScrapeSourceId.perverzija:
          case ScrapeSourceId.adultEmbed:
            return;
        }
      },
    );

    await tester.tap(find.text('Scrape settings'));
    await tester.pumpAndSettle();
    final connections = find.byKey(
      const PageStorageKey('scrape-source-connection-status'),
    );
    expect(find.text('Not tested'), findsNothing);
    await tester.ensureVisible(connections);
    await tester.pumpAndSettle();
    await tester.tap(connections);
    await tester.pumpAndSettle();
    _expectBorderlessExpansionTile(tester, 'Scrape source connections');

    expect(
      find.byKey(const ValueKey('scrape-source-status-javbus')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('scrape-source-status-avbase')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('scrape-source-status-avwiki')),
      findsOneWidget,
    );
    expect(find.text('Not tested'), findsNWidgets(7));
    final javbusRow = find.byKey(const ValueKey('scrape-source-status-javbus'));
    final avbaseRow = find.byKey(const ValueKey('scrape-source-status-avbase'));
    final javbus = find.descendant(
      of: javbusRow,
      matching: find.text('JavBus'),
    );
    final javbusState = find.descendant(
      of: javbusRow,
      matching: find.text('Not tested'),
    );
    expect(
      tester.getRect(javbus).right,
      lessThan(tester.getRect(javbusState).right),
    );
    expect(
      tester.getRect(javbusRow).top - tester.getRect(avbaseRow).bottom,
      AppLayoutTokens.settingsOptionGap,
    );
    expect(find.text('Portrait supplement'), findsOneWidget);

    final retest = find.byKey(const ValueKey('scrape-source-retest-button'));
    await tester.ensureVisible(retest);
    await tester.pumpAndSettle();
    await tester.tap(retest);
    await tester.pumpAndSettle();

    expect(testedSources, [
      ScrapeSourceId.avwiki,
      ScrapeSourceId.avbase,
      ScrapeSourceId.javbus,
      ScrapeSourceId.fc2db,
      ScrapeSourceId.fc2cmadb,
      ScrapeSourceId.perverzija,
      ScrapeSourceId.adultEmbed,
    ]);
    expect(find.text('Connected'), findsNWidgets(4));
    expect(find.text('Verification required'), findsNWidgets(2));
    expect(find.text('Page blocked'), findsOneWidget);
    final community = find.byKey(
      const ValueKey('scrape-source-status-fc2cmadb'),
    );
    expect(tester.widget<ListTile>(community).onTap, isNull);
    expect(find.text('Add a profile from another source'), findsNothing);
    expect(find.text('StashDB'), findsNothing);
  });

  testWidgets(
    'global scrape category preferences persist outside the Works action',
    (tester) async {
      await _pumpSettings(tester);

      await tester.tap(find.text('Scrape settings'));
      await tester.pumpAndSettle();
      await _openScrapeSettingsPage(tester, 'Collection category filter');
      await _openScrapeSettingsPage(tester, 'Japanese');

      final preferences = find.byKey(const Key('settings-scrape-preferences'));
      await tester.ensureVisible(preferences);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('scrape-existing-data-policy')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('scrape-category-single')), findsOneWidget);
      expect(find.byKey(const Key('scrape-category-vr')), findsOneWidget);

      final policyArrow = find.descendant(
        of: find.byKey(const Key('scrape-existing-data-policy')),
        matching: find.byIcon(Icons.keyboard_arrow_down),
      );
      final japaneseArrow = find.descendant(
        of: find.byKey(const PageStorageKey('scrape-rules-japanese')),
        matching: find.byIcon(Icons.expand_more),
      );
      final aliasToggle = find.descendant(
        of: find.byKey(const Key('scrape-aliases-switch')),
        matching: find.byType(Switch),
      );
      expect(
        tester.getCenter(policyArrow).dx,
        tester.getCenter(japaneseArrow).dx,
      );
      expect(
        tester.getCenter(aliasToggle).dx,
        tester.getCenter(japaneseArrow).dx,
      );

      await tester.tap(find.byKey(const Key('scrape-category-single')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('scrape-category-vr')));
      await tester.pumpAndSettle();

      final database = tester
          .state<_SettingsHarnessState>(find.byType(_SettingsHarness))
          .database;
      final options = WorkScrapeOptions.decode(
        await database.getSetting('works_scrape_options'),
      );
      expect(options.selectedCategories, [
        ScrapeWorkCategory.single,
        ScrapeWorkCategory.vr,
      ]);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await _openScrapeSettingsPage(tester, 'Collection category filter');
      expect(find.byType(FilterChip), findsNothing);
      await _openScrapeSettingsPage(tester, 'Japanese');

      final single = find.byKey(const Key('scrape-category-single'));
      final vr = find.byKey(const Key('scrape-category-vr'));
      expect(tester.widget<FilterChip>(single).selected, isTrue);
      expect(tester.widget<FilterChip>(vr).selected, isTrue);
      await tester.tap(single);
      await tester.tap(vr);
      await tester.pumpAndSettle();
      expect(tester.widget<FilterChip>(single).selected, isFalse);
      expect(tester.widget<FilterChip>(vr).selected, isFalse);
      expect(
        WorkScrapeOptions.decode(
          await database.getSetting('works_scrape_options'),
        ).selectedCategories,
        isEmpty,
      );
    },
  );

  testWidgets('portrait options migrate and save independently by group', (
    tester,
  ) async {
    await _pumpSettings(tester);
    final database = tester
        .state<_SettingsHarnessState>(find.byType(_SettingsHarness))
        .database;
    await database.setSetting(
      'works_scrape_options',
      const WorkScrapeOptions(replaceActressImage: true).encode(),
    );
    await _openScrapeSettingsPage(tester, 'Scrape settings');
    await _openScrapeSettingsPage(tester, 'Collection category filter');
    expect(find.byType(ExpansionTile), findsNWidgets(3));
    expect(find.byType(SwitchListTile), findsNothing);

    final fc2 = find.byKey(const ValueKey('scrape-replace-actress-image-fc2'));
    await _openScrapeSettingsPage(tester, 'FC2');
    expect(tester.widget<SwitchListTile>(fc2).value, isTrue);
    expect(find.byType(FilterChip), findsNothing);
    await tester.tap(fc2);
    await tester.pumpAndSettle();
    expect(
      WorkScrapeOptions.decode(
        await database.getSetting('works_scrape_options'),
      ).replaceActressImageByGroup,
      {
        ScrapeWorksGroup.japanese: true,
        ScrapeWorksGroup.fc2: false,
        ScrapeWorksGroup.western: true,
      },
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
    await _openScrapeSettingsPage(tester, 'Collection category filter');
    expect(fc2, findsNothing);
    await _openScrapeSettingsPage(tester, 'FC2');
    expect(tester.widget<SwitchListTile>(fc2).value, isFalse);
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'category chips invert the theme colors in ${brightness.name}',
      (tester) async {
        tester.binding.platformDispatcher.platformBrightnessTestValue =
            brightness;
        addTearDown(
          tester.binding.platformDispatcher.clearPlatformBrightnessTestValue,
        );
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 720);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        await _pumpSettings(tester, textScaler: const TextScaler.linear(1.25));

        await tester.tap(find.text('Scrape settings'));
        await tester.pumpAndSettle();
        await _openScrapeSettingsPage(tester, 'Collection category filter');
        await _openScrapeSettingsPage(tester, 'Japanese');
        final single = find.byKey(const Key('scrape-category-single'));
        final colors = Theme.of(tester.element(single)).colorScheme;
        expect(colors.brightness, brightness);
        expect(
          tester.widget<FilterChip>(single).labelStyle?.color,
          colors.onSurface,
        );

        await tester.tap(single);
        await tester.pumpAndSettle();
        final selected = tester.widget<FilterChip>(single);
        expect(selected.selected, isTrue);
        expect(selected.showCheckmark, isFalse);
        expect(selected.side, BorderSide.none);
        final vr = find.byKey(const Key('scrape-category-vr'));
        expect(tester.getCenter(single).dy, tester.getCenter(vr).dy);
        expect(selected.selectedColor, colors.onSurface);
        expect(selected.labelStyle?.color, colors.surface);
        await tester.ensureVisible(vr);
        await tester.pumpAndSettle();
        await tester.tap(vr);
        await tester.pumpAndSettle();
        expect(tester.widget<FilterChip>(vr).selected, isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('category filter explains what it saves inline', (tester) async {
    await _pumpSettings(tester);

    await tester.tap(find.text('Scrape settings'));
    await tester.pumpAndSettle();
    await _openScrapeSettingsPage(tester, 'Collection category filter');
    await _openScrapeSettingsPage(tester, 'Japanese');

    final category = find.byKey(const Key('scrape-category-single'));
    await tester.ensureVisible(category);
    await tester.pumpAndSettle();

    expect(
      find.textContaining(
        'Exclude a work if any confirmed category is unchecked.',
      ),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.help_outline), findsNothing);
  });

  testWidgets('scrape policy opens below its field and saves its choice', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 520));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await _pumpSettings(tester, textScaler: const TextScaler.linear(1.5));

    await _openScrapeSettingsPage(tester, 'Scrape settings');
    await _openScrapeSettingsPage(tester, 'Collection category filter');

    final trigger = find.byKey(AppDropdownField.triggerKey);
    final panel = find.byKey(AppDropdownField.panelKey);
    final japanese = find.byKey(const PageStorageKey('scrape-rules-japanese'));
    final initialTrigger = tester.getRect(trigger);
    final initialJapanese = tester.getRect(japanese);

    await tester.tap(trigger);
    await tester.pumpAndSettle();

    final panelRect = tester.getRect(panel);
    expect(tester.getRect(trigger), initialTrigger);
    expect(panelRect.top - initialTrigger.bottom, 8);
    expect(panelRect.left - initialTrigger.left, 8);
    expect(initialTrigger.right - panelRect.right, 8);
    expect(tester.getRect(japanese).top, greaterThan(panelRect.bottom));
    expect(tester.getRect(japanese).top, greaterThan(initialJapanese.top));
    expect(
      tester.widget<AppGlassSurface>(panel).borderRadius,
      BorderRadius.circular(AppShapeTokens.popupMenuRadius),
    );
    expect(
      find.descendant(of: panel, matching: find.byIcon(Icons.check)),
      findsOneWidget,
    );

    final updateAll = find.widgetWithText(ListTile, 'Update existing data');
    await tester.ensureVisible(updateAll);
    await tester.pumpAndSettle();
    await tester.tap(updateAll);
    await tester.pumpAndSettle();

    expect(panel, findsNothing);
    expect(
      find.descendant(of: trigger, matching: find.text('Update existing data')),
      findsOneWidget,
    );
    final database = tester
        .state<_SettingsHarnessState>(find.byType(_SettingsHarness))
        .database;
    expect(
      WorkScrapeOptions.decode(
        await database.getSetting('works_scrape_options'),
      ).fillMissingOnly,
      isFalse,
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
    await _openScrapeSettingsPage(tester, 'Collection category filter');
    expect(find.text('Update existing data'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'scrape preferences expose category chips instead of legacy rules',
    (tester) async {
      await _pumpSettings(tester);

      await tester.tap(find.text('Scrape settings'));
      await tester.pumpAndSettle();
      await _openScrapeSettingsPage(tester, 'Collection category filter');
      await _openScrapeSettingsPage(tester, 'Japanese');

      expect(find.byKey(const Key('scrape-category-single')), findsOneWidget);
      expect(find.byKey(const Key('scrape-category-multi')), findsOneWidget);
      expect(find.byKey(const Key('scrape-category-photo')), findsOneWidget);
      expect(
        find.byKey(const Key('scrape-category-retrospective')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('scrape-category-vr')), findsOneWidget);
      expect(find.byKey(const Key('scrape-advanced-rules')), findsNothing);
      expect(find.byKey(const Key('scrape-exact-allow-input')), findsNothing);
      expect(find.byKey(const Key('scrape-exact-deny-input')), findsNothing);
    },
  );

  testWidgets('all visible settings text uses the bundled variable font', (
    tester,
  ) async {
    await _pumpSettings(tester);

    for (final element in find.byType(Text).evaluate()) {
      final text = element.widget as Text;
      final inheritedStyle = DefaultTextStyle.of(element).style;
      final effectiveStyle = inheritedStyle.merge(text.style);

      expect(
        effectiveStyle.fontFamily,
        'NotoSansCjkTcVariable',
        reason: 'Missing bundled font on "${text.data}"',
      );
      expect(
        effectiveStyle.fontWeight?.value,
        greaterThanOrEqualTo(FontWeight.w300.value),
        reason: 'Text is lighter than w300 on "${text.data}"',
      );
    }
  });

  testWidgets(
    'system dark nests AMOLED under Dark without changing the selected mode',
    (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      await _pumpSettings(tester);
      await tester.tap(find.text('Theme & Appearance'));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(AppBar, 'Theme & Appearance'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back), findsOneWidget);
      expect(find.text('Appearance'), findsOneWidget);
      _expectBorderlessExpansionTile(tester, 'Appearance');
      expect(find.text('Follow System'), findsNothing);
      expect(find.text('Dark'), findsNothing);
      expect(find.text('Pure Black AMOLED'), findsNothing);

      await tester.tap(find.text('Appearance'));
      await tester.pumpAndSettle();

      expect(find.text('Follow System'), findsOneWidget);
      expect(find.text('Light'), findsOneWidget);
      expect(find.text('Dark'), findsOneWidget);
      expect(find.text('Custom Palette'), findsOneWidget);
      final darkOption = find.byKey(const PageStorageKey('theme-option-dark'));
      expect(darkOption, findsOneWidget);
      _expectSecondaryExpansionTile(tester, darkOption);
      expect(find.text('Pure Black AMOLED'), findsNothing);

      final preferences = await SharedPreferences.getInstance();
      expect(preferences.getString('theme_mode'), 'system');

      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();

      expect(find.text('Pure Black AMOLED'), findsOneWidget);
      expect(preferences.getString('theme_mode'), 'system');

      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();

      expect(find.text('Pure Black AMOLED'), findsNothing);
      final darkRadio = find.descendant(
        of: darkOption,
        matching: find.byType(Radio<String>),
      );
      expect(darkRadio, findsOneWidget);

      await tester.tap(darkRadio);
      await tester.pumpAndSettle();

      expect(preferences.getString('theme_mode'), 'dark');
      expect(find.text('Pure Black AMOLED'), findsNothing);

      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();

      expect(find.text('Pure Black AMOLED'), findsOneWidget);
      expect(find.byType(Divider), findsNothing);
    },
  );

  testWidgets(
    'system light promotes Dark from a radio option after it is selected',
    (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      await _pumpSettings(tester);
      await tester.tap(find.text('Theme & Appearance'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Appearance'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const PageStorageKey('theme-option-dark')),
        findsNothing,
      );
      final darkRadio = find.widgetWithText(RadioListTile<String>, 'Dark');
      expect(darkRadio, findsOneWidget);
      expect(find.text('Pure Black AMOLED'), findsNothing);

      await tester.tap(darkRadio);
      await tester.pumpAndSettle();

      final darkOption = find.byKey(const PageStorageKey('theme-option-dark'));
      expect(darkOption, findsOneWidget);
      _expectSecondaryExpansionTile(tester, darkOption);
      expect(find.text('Pure Black AMOLED'), findsNothing);
      expect(find.byType(Divider), findsNothing);
    },
  );

  testWidgets(
    'custom mode in platform dark keeps Dark a radio and hides AMOLED',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'motion_enabled': false,
        'theme_mode': 'custom',
        'pure_black': true,
        'app_locale': 'en',
      });
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      await _pumpSettings(tester);
      await tester.tap(find.text('Theme & Appearance'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Appearance'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const PageStorageKey('theme-option-custom')),
        findsOneWidget,
      );
      expect(
        find.byKey(const PageStorageKey('theme-option-dark')),
        findsNothing,
      );
      expect(
        find.widgetWithText(RadioListTile<String>, 'Dark'),
        findsOneWidget,
      );
      expect(find.text('Pure Black AMOLED'), findsNothing);
    },
  );

  testWidgets('fixed dark AMOLED copy excludes custom theme', (tester) async {
    SharedPreferences.setMockInitialValues({
      'motion_enabled': false,
      'theme_mode': 'dark',
      'pure_black': true,
      'app_locale': 'en',
    });

    await _pumpSettings(tester);
    await tester.tap(find.text('Theme & Appearance'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const PageStorageKey('theme-option-dark')));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Only works in dark mode'), findsNothing);
    expect(find.text('Only works in dark mode'), findsOneWidget);
    expect(find.textContaining('/ custom theme'), findsNothing);
  });

  testWidgets('selecting Custom promotes it into a collapsed color submenu', (
    tester,
  ) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    await _pumpSettings(tester);
    await tester.tap(find.text('Theme & Appearance'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const PageStorageKey('theme-option-custom')),
      findsNothing,
    );
    final customRadio = find.widgetWithText(
      RadioListTile<String>,
      'Custom Palette',
    );
    expect(customRadio, findsOneWidget);

    await tester.ensureVisible(customRadio);
    await tester.pumpAndSettle();
    await tester.tap(customRadio);
    await tester.pumpAndSettle();

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('theme_mode'), 'custom');
    final customOption = find.byKey(
      const PageStorageKey('theme-option-custom'),
    );
    expect(customOption, findsOneWidget);
    _expectSecondaryExpansionTile(tester, customOption);
    expect(find.text('Background'), findsNothing);

    await tester.ensureVisible(customOption);
    await tester.pumpAndSettle();
    await tester.tap(customOption);
    await tester.pumpAndSettle();

    expect(find.text('Background'), findsOneWidget);
    expect(find.text('Primary Accent'), findsOneWidget);
  });

  testWidgets('interface category expands all language choices', (
    tester,
  ) async {
    await _pumpSettings(tester);

    await tester.tap(find.text('Interface'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Interface'), findsOneWidget);
    expect(find.text('Language'), findsOneWidget);
    _expectBorderlessExpansionTile(tester, 'Language');
    expect(find.text('Follow System'), findsNothing);
    expect(find.text('Traditional Chinese (Taiwan)'), findsNothing);
    expect(find.text('Simplified Chinese'), findsNothing);
    expect(find.text('Japanese'), findsNothing);
    expect(find.text('English'), findsNothing);

    await tester.tap(find.text('Language'));
    await tester.pumpAndSettle();

    expect(find.text('Follow System'), findsOneWidget);
    expect(find.text('Traditional Chinese (Taiwan)'), findsOneWidget);
    expect(find.text('Simplified Chinese'), findsOneWidget);
    expect(find.text('Japanese'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);

    await tester.tap(find.text('Traditional Chinese (Taiwan)'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, '介面'), findsOneWidget);
    expect(find.text('語言'), findsOneWidget);
  });

  testWidgets('interface category exposes works page size choices', (
    tester,
  ) async {
    await _pumpSettings(tester);

    await tester.tap(find.text('Interface'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -240));
    await tester.pumpAndSettle();
    expect(find.text('Works page size'), findsOneWidget);

    await tester.tap(find.byKey(const PageStorageKey('works-page-size')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const PageStorageKey('works-page-size-option-small')),
      findsOneWidget,
    );
    expect(
      find.byKey(const PageStorageKey('works-page-size-option-large')),
      findsOneWidget,
    );
    expect(find.text('Small'), findsOneWidget);
    expect(find.text('Large'), findsOneWidget);

    await tester.tap(
      find.byKey(const PageStorageKey('works-page-size-option-large')),
    );
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('works_page_size'), 'large');
  });

  testWidgets('AMOLED is hidden in effective light mode', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    await _pumpSettings(tester);
    await tester.tap(find.text('Theme & Appearance'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();

    expect(find.text('Pure Black AMOLED'), findsNothing);
    expect(find.byKey(const PageStorageKey('theme-option-dark')), findsNothing);
  });

  testWidgets(
    'AMOLED follows effective system darkness and preserves its preference',
    (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      await _pumpSettings(tester);
      await tester.tap(find.text('Theme & Appearance'));
      await tester.pumpAndSettle();

      expect(find.text('Pure Black AMOLED'), findsNothing);

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();

      await tester.tap(find.text('Appearance'));
      await tester.pumpAndSettle();

      final darkOption = find.byKey(const PageStorageKey('theme-option-dark'));
      expect(darkOption, findsOneWidget);
      expect(find.text('Pure Black AMOLED'), findsNothing);

      await tester.tap(darkOption);
      await tester.pumpAndSettle();

      expect(find.text('Pure Black AMOLED'), findsOneWidget);
      final pureBlackSwitch = tester.widget<SwitchListTile>(
        find.widgetWithText(SwitchListTile, 'Pure Black AMOLED'),
      );
      expect(pureBlackSwitch.value, isTrue);
    },
  );

  testWidgets('custom theme nests the complete color editor under Custom', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'motion_enabled': false,
      'theme_mode': 'custom',
      'pure_black': false,
      'app_locale': 'en',
    });

    await _pumpSettings(tester);
    await tester.tap(find.text('Theme & Appearance'));
    await tester.pumpAndSettle();

    expect(find.text('Background'), findsNothing);
    expect(find.text('Primary Accent'), findsNothing);

    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();

    final customOption = find.byKey(
      const PageStorageKey('theme-option-custom'),
    );
    expect(customOption, findsOneWidget);
    _expectSecondaryExpansionTile(tester, customOption);
    expect(find.text('Background'), findsNothing);
    expect(find.text('Primary Accent'), findsNothing);

    await tester.ensureVisible(customOption);
    await tester.pumpAndSettle();
    await tester.tap(customOption);
    await tester.pumpAndSettle();

    expect(find.text('Background'), findsOneWidget);
    expect(find.text('Card Background'), findsOneWidget);
    expect(find.text('Primary Text'), findsOneWidget);
    expect(find.text('Secondary Text'), findsOneWidget);
    expect(find.text('Primary Accent'), findsOneWidget);
    expect(find.text('Text on Primary'), findsOneWidget);
    expect(find.text('Border / Divider'), findsOneWidget);
    expect(find.text('Snackbar Background'), findsOneWidget);
    expect(find.byType(Divider), findsNothing);
  });

  testWidgets('color dialog previews the selected color on its outline', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'motion_enabled': false,
      'theme_mode': 'custom',
      'pure_black': false,
      'app_locale': 'en',
    });

    await _pumpSettings(tester);
    await tester.tap(find.text('Theme & Appearance'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();
    final customOption = find.byKey(
      const PageStorageKey('theme-option-custom'),
    );
    await tester.ensureVisible(customOption);
    await tester.pumpAndSettle();
    await tester.tap(customOption);
    await tester.pumpAndSettle();
    final background = find.text('Background');
    await tester.ensureVisible(background);
    await tester.pumpAndSettle();
    await tester.tap(background);
    await tester.pumpAndSettle();

    _expectDialogOutline(tester, Colors.black);

    final colorPicker = tester.widget<ColorPicker>(find.byType(ColorPicker));
    colorPicker.onColorChanged(const Color(0xFF123456));
    await tester.pump();

    _expectDialogOutline(tester, const Color(0xFF123456));
  });

  testWidgets(
    'card label colors use the shared picker and persist only on Apply',
    (tester) async {
      await _pumpSettings(tester);
      await tester.tap(find.text('Theme & Appearance'));
      await tester.pumpAndSettle();
      final toggle = find.byKey(const ValueKey('actress-label-borders-switch'));
      expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
      final western = find.text('Western');
      await tester.ensureVisible(western);
      await tester.tap(western);
      await tester.pumpAndSettle();
      expect(find.text('Adjust Western label color'), findsOneWidget);
      _expectDialogOutline(tester, const Color(0xFF5FAEFF));

      const replacement = Color(0xFF123456);
      tester
          .widget<ColorPicker>(find.byType(ColorPicker))
          .onColorChanged(replacement);
      await tester.pump();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('actress_card_label_color_western'), isNull);

      await tester.tap(western);
      await tester.pumpAndSettle();
      tester
          .widget<ColorPicker>(find.byType(ColorPicker))
          .onColorChanged(replacement);
      await tester.pump();
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(find.byType(ColorPicker), findsNothing);
      expect(
        prefs.getInt('actress_card_label_color_western'),
        replacement.toARGB32(),
      );

      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(western, findsNothing);
      expect(prefs.getBool('actress_card_label_borders'), isFalse);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      await tester.ensureVisible(western);
      await tester.tap(western);
      await tester.pumpAndSettle();
      _expectDialogOutline(tester, replacement);
    },
  );

  testWidgets(
    'category press uses a transparent tile overlay and local feedback dot',
    (tester) async {
      await _pumpSettings(tester);

      final category = find.ancestor(
        of: find.text('Theme & Appearance'),
        matching: find.byType(Card),
      );
      final pressPosition = tester.getCenter(category) + const Offset(80, 0);
      final gesture = await tester.startGesture(pressPosition);
      await tester.pump();

      _expectTransparentPressedOverlay(tester, category);
      final feedbackDot = find.byKey(
        const ValueKey('settings-feedback-dot-category-theme-colors'),
      );
      _expectLocalFeedbackDot(tester, feedbackDot, pressPosition);

      await gesture.cancel();
      await tester.pump(const Duration(milliseconds: 40));
      expect(feedbackDot, findsOneWidget);
      await tester.pumpAndSettle();
      expect(feedbackDot, findsNothing);
    },
  );

  testWidgets(
    'nested setting press shares the transparent local feedback behavior',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'motion_enabled': false,
        'theme_mode': 'dark',
        'pure_black': false,
        'app_locale': 'en',
      });

      await _pumpSettings(tester);
      await tester.tap(find.text('Theme & Appearance'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Appearance'));
      await tester.pumpAndSettle();

      final darkOption = find.byKey(const PageStorageKey('theme-option-dark'));
      final pressPosition =
          tester.getTopLeft(darkOption) + const Offset(180, 28);
      final gesture = await tester.startGesture(pressPosition);
      await tester.pump();

      _expectTransparentPressedOverlay(tester, darkOption);
      final feedbackDot = find.byKey(
        const ValueKey('settings-feedback-dot-theme-mode'),
      );
      _expectLocalFeedbackDot(tester, feedbackDot, pressPosition);

      await gesture.up();
      await tester.pump(const Duration(milliseconds: 40));
      expect(feedbackDot, findsOneWidget);
      await tester.pumpAndSettle();
      expect(feedbackDot, findsNothing);
    },
  );

  testWidgets('custom settings remain scrollable on a narrow scaled viewport', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'motion_enabled': false,
      'theme_mode': 'custom',
      'pure_black': true,
      'app_locale': 'en',
    });
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 480);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await _pumpSettings(tester, textScaler: const TextScaler.linear(1.25));
    await tester.tap(find.text('Theme & Appearance'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();

    final customOption = find.byKey(
      const PageStorageKey('theme-option-custom'),
    );
    await tester.ensureVisible(customOption);
    await tester.pumpAndSettle();
    await tester.tap(customOption);
    await tester.pumpAndSettle();

    final outline = find.text('Border / Divider');
    await tester.ensureVisible(outline);
    await tester.pumpAndSettle();

    expect(outline, findsOneWidget);
    expect(find.text('Pure Black AMOLED'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

void _expectBorderlessCategoryCard(WidgetTester tester, String label) {
  final cardFinder = find.ancestor(
    of: find.text(label),
    matching: find.byType(Card),
  );

  expect(cardFinder, findsOneWidget);

  final card = tester.widget<Card>(cardFinder);
  final shape = card.shape;

  expect(shape, isA<RoundedRectangleBorder>());

  final roundedShape = shape! as RoundedRectangleBorder;
  expect(roundedShape.borderRadius, BorderRadius.circular(12));
  expect(roundedShape.side, BorderSide.none);
}

void _expectBorderlessExpansionTile(
  WidgetTester tester,
  String label, {
  ShapeBorder? expectedShape,
  bool expectAnimationStyle = true,
}) {
  final tileFinder = find.widgetWithText(ExpansionTile, label).first;

  expect(tileFinder, findsOneWidget);

  final tile = tester.widget<ExpansionTile>(tileFinder);
  expect(tile.leading, isNull);
  expect(tile.trailing, isNull);
  expect(tile.showTrailingIcon, isTrue);
  expect(tile.clipBehavior, Clip.antiAlias);
  if (expectedShape != null) {
    expect(tile.shape, expectedShape);
    expect(tile.collapsedShape, expectedShape);
  } else {
    expect(tile.shape, isA<RoundedRectangleBorder>());
    expect(tile.collapsedShape, isA<RoundedRectangleBorder>());
    expect((tile.shape! as RoundedRectangleBorder).side, BorderSide.none);
    expect(
      (tile.collapsedShape! as RoundedRectangleBorder).side,
      BorderSide.none,
    );
  }

  if (expectAnimationStyle) {
    final animationStyle = tile.expansionAnimationStyle;
    expect(animationStyle, isNotNull);
    expect(animationStyle!.duration, const Duration(milliseconds: 180));
    expect(animationStyle.curve, Curves.easeOutCubic);
    expect(animationStyle.reverseCurve, Curves.easeInCubic);
  }
}

void _expectSecondaryExpansionTile(WidgetTester tester, Finder tileFinder) {
  final tile = tester.widget<ExpansionTile>(tileFinder);

  expect(tile.leading, isNull);
  expect(
    find.descendant(of: tileFinder, matching: find.byType(Radio<String>)),
    findsOneWidget,
  );
  expect(tile.trailing, isNull);
  expect(tile.showTrailingIcon, isTrue);
  expect(tile.shape, const Border());
  expect(tile.collapsedShape, const Border());
  expect(tile.backgroundColor, Colors.transparent);
  expect(tile.collapsedBackgroundColor, Colors.transparent);

  final animationStyle = tile.expansionAnimationStyle;
  expect(animationStyle, isNotNull);
  expect(animationStyle!.duration, const Duration(milliseconds: 180));
}

void _expectDialogOutline(WidgetTester tester, Color expectedColor) {
  final dialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
  final shape = dialog.shape;

  expect(shape, isA<RoundedRectangleBorder>());

  final roundedShape = shape! as RoundedRectangleBorder;
  expect(
    roundedShape.borderRadius,
    BorderRadius.circular(AppShapeTokens.dialogRadius),
  );
  expect(roundedShape.side.width, 1);
  expect(roundedShape.side.color, expectedColor);
}

void _expectTransparentPressedOverlay(
  WidgetTester tester,
  Finder tappableRegion,
) {
  final inkWellFinder = find.descendant(
    of: tappableRegion,
    matching: find.byType(InkWell),
  );
  expect(inkWellFinder, findsOneWidget);

  final inkWell = tester.widget<InkWell>(inkWellFinder);
  final theme = Theme.of(tester.element(inkWellFinder));
  expect(
    inkWell.overlayColor?.resolve({WidgetState.pressed}) ??
        theme.highlightColor,
    Colors.transparent,
  );
  expect(theme.splashFactory, NoSplash.splashFactory);
  expect(theme.splashColor, Colors.transparent);
}

void _expectLocalFeedbackDot(
  WidgetTester tester,
  Finder feedbackDot,
  Offset pressPosition,
) {
  expect(feedbackDot, findsOneWidget);
  expect(tester.getCenter(feedbackDot).dx, closeTo(pressPosition.dx, 1));
  expect(tester.getCenter(feedbackDot).dy, closeTo(pressPosition.dy, 1));

  final size = tester.getSize(feedbackDot);
  expect(size.width, lessThanOrEqualTo(16));
  expect(size.height, size.width);

  final dot = tester.widget<DecoratedBox>(feedbackDot);
  final decoration = dot.decoration;
  expect(decoration, isA<BoxDecoration>());
  expect((decoration as BoxDecoration).shape, BoxShape.circle);
}

Future<void> _openScrapeSettingsPage(WidgetTester tester, String label) async {
  final entry = find.text(label);
  await tester.ensureVisible(entry);
  await tester.pumpAndSettle();
  await tester.tap(entry);
  await tester.pumpAndSettle();
}

Future<void> _pumpSettings(
  WidgetTester tester, {
  TextScaler textScaler = TextScaler.noScaling,
  ExternalUrlLauncher? externalUrlLauncher,
  ScrapeSourceConnectionTester? scrapeSourceConnectionTester,
  bool withScrapeJobs = false,
}) async {
  await tester.pumpWidget(
    _SettingsHarness(
      textScaler: textScaler,
      externalUrlLauncher: externalUrlLauncher,
      scrapeSourceConnectionTester: scrapeSourceConnectionTester,
      withScrapeJobs: withScrapeJobs,
    ),
  );
  await tester.pumpAndSettle();
}

class _SettingsHarness extends StatefulWidget {
  const _SettingsHarness({
    this.textScaler = TextScaler.noScaling,
    this.externalUrlLauncher,
    this.scrapeSourceConnectionTester,
    this.withScrapeJobs = false,
  });

  final TextScaler textScaler;
  final ExternalUrlLauncher? externalUrlLauncher;
  final ScrapeSourceConnectionTester? scrapeSourceConnectionTester;
  final bool withScrapeJobs;

  @override
  State<_SettingsHarness> createState() => _SettingsHarnessState();
}

class _SettingsHarnessState extends State<_SettingsHarness> {
  ThemeMode _themeMode = ThemeMode.system;
  Locale? _locale = const Locale('en');
  final database = _FakeAppDatabase();
  ScrapeJobCoordinator? _scrapeJobCoordinator;

  @override
  void initState() {
    super.initState();
    if (widget.withScrapeJobs) {
      _scrapeJobCoordinator = ScrapeJobCoordinator(
        db: database,
        repository: _EmptyScrapeJobRepository(db: database),
      );
    }
  }

  @override
  void dispose() {
    _scrapeJobCoordinator?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      locale: _locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: AppTheme.fromPalette(AppPalettes.light),
      darkTheme: AppTheme.fromPalette(AppPalettes.dark),
      themeMode: _themeMode,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: widget.textScaler),
        child: AppMotion(systemReduced: true, child: child!),
      ),
      home: SettingsView(
        db: database,
        onThemeChanged: (themeMode, _, _) {
          if (_themeMode == themeMode) return;
          setState(() => _themeMode = themeMode);
        },
        onLocaleChanged: (locale) {
          if (_locale == locale) return;
          setState(() => _locale = locale);
        },
        externalUrlLauncher: widget.externalUrlLauncher ?? (_) async => true,
        scrapeSourceConnectionTester: widget.scrapeSourceConnectionTester,
        scrapeJobCoordinator: _scrapeJobCoordinator,
      ),
    );
  }
}

class _FakeAppDatabase extends AppDatabase {
  final Map<String, String> _settings = {};

  @override
  Future<String?> getSetting(String key) async => _settings[key];

  @override
  Future<void> setSetting(String key, String value) async {
    _settings[key] = value;
  }
}

class _EmptyScrapeJobRepository extends ScrapeJobRepository {
  _EmptyScrapeJobRepository({required super.db});

  @override
  Future<List<ScrapeJob>> list({int? actressId, int limit = 100}) async =>
      const <ScrapeJob>[];
}
