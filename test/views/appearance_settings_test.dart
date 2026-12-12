import 'dart:ui' as ui;

import 'package:avaca/components/actress_card.dart';
import 'package:avaca/components/app_glass_menus.dart';
import 'package:avaca/core/app_appearance.dart';
import 'package:avaca/core/app_motion.dart';
import 'package:avaca/core/config.dart';
import 'package:avaca/components/app_glass_surface.dart';
import 'package:avaca/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/ui_test_harness.dart';

const _glass = ValueKey('appearance-theme-frostedGlass');
const _standard = ValueKey('appearance-theme-standard');
const _themeTile = PageStorageKey('visual-theme');
const _appearanceTile = PageStorageKey('theme-mode');
const _motionControl = ValueKey('appearance-motion');
const _noMotionPreview = ValueKey('appearance-motion-false');
const _motionPreview = ValueKey('appearance-motion-true');

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({'app_locale': 'en'}));

  test(
    'frosted glass uses its own dark palette for every saved appearance',
    () {
      for (final mode in AppThemeMode.values) {
        for (final brightness in Brightness.values) {
          final glass = AppTheme.fromOptions(
            options: AppThemeOptions(
              mode: mode,
              oledBlack: true,
              customPalette: AppPalettes.dark.copyWith(primary: Colors.purple),
            ),
            systemBrightness: brightness,
            visualTheme: AppVisualTheme.frostedGlass,
          );
          expect(glass.extension<AppSurfaces>()!.glass, 1);
          expect(glass.brightness, Brightness.dark);
          expect(
            glass.scaffoldBackgroundColor,
            AppPalettes.frostedGlass.surface,
          );
          expect(glass.colorScheme.primary, AppPalettes.frostedGlass.primary);
        }
      }
    },
  );

  testWidgets('glass blurs painted content only within the panel', (
    tester,
  ) async {
    const boundary = ValueKey('glass-render-proof');
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Center(
          child: RepaintBoundary(
            key: boundary,
            child: SizedBox(
              width: 280,
              height: 220,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const Row(
                    children: [
                      Expanded(
                        child: ColoredBox(
                          color: Colors.black,
                          child: SizedBox.expand(),
                        ),
                      ),
                      Expanded(
                        child: ColoredBox(
                          color: Colors.white,
                          child: SizedBox.expand(),
                        ),
                      ),
                    ],
                  ),
                  const Positioned(
                    top: 72,
                    left: 30,
                    right: 30,
                    bottom: 28,
                    child: AppGlassSurface(
                      color: Colors.transparent,
                      surfaces: AppSurfaces(glass: 1),
                      borderRadius: BorderRadius.all(Radius.circular(12)),
                      child: SizedBox.expand(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final pixels = await _capture(tester, find.byKey(boundary));
    final rgba = pixels.$1;
    int red(int x, int y) => rgba[(y * pixels.$2 + x) * 4];
    expect(red(142, 50) - red(137, 50), greaterThan(220));
    expect(red(142, 119) - red(137, 119), lessThan(80));
    expect(red(137, 119) - red(105, 119), greaterThan(24));
    expect(red(173, 119) - red(142, 119), greaterThan(24));
  });

  testWidgets('glass popup and dropdown keep their selections', (tester) async {
    String? action;
    bool? selection;
    const menu = ValueKey('glass-menu');
    const field = ValueKey('glass-field');
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.fromPalette(
          AppPalettes.dark,
          visualTheme: AppVisualTheme.frostedGlass,
        ),
        home: Scaffold(
          appBar: AppBar(
            actions: [
              AppPopupMenuButton<String>(
                key: menu,
                icon: const Icon(Icons.more_vert),
                onSelected: (value) => action = value,
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit collection')),
                ],
              ),
            ],
          ),
          body: Center(
            child: SizedBox(
              width: 232,
              child: AppDropdownField<bool>(
                key: field,
                value: false,
                onChanged: (value) => selection = value,
                decoration: const InputDecoration(labelText: 'Source'),
                items: const [
                  DropdownMenuItem(value: false, child: Text('Automatic')),
                  DropdownMenuItem<bool>(
                    enabled: false,
                    child: Text('Unavailable'),
                  ),
                  DropdownMenuItem(value: true, child: Text('Manual')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(menu));
    await tester.pumpAndSettle();
    expect(
      tester.widget<BackdropFilter>(find.byType(BackdropFilter)).enabled,
      isTrue,
    );
    await tester.tap(find.text('Edit collection'));
    await tester.pumpAndSettle();
    expect(action, 'edit');
    expect(find.text('Edit collection'), findsNothing);

    final trigger = find.byKey(AppDropdownField.triggerKey);
    final panel = find.byKey(AppDropdownField.panelKey);
    await tester.tap(trigger);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<BackdropFilter>(
            find.descendant(of: panel, matching: find.byType(BackdropFilter)),
          )
          .enabled,
      isTrue,
    );
    final disabledOption = find.widgetWithText(ListTile, 'Unavailable');
    expect(tester.widget<ListTile>(disabledOption).enabled, isFalse);
    await tester.tap(disabledOption, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(selection, isNull);
    expect(panel, findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(panel, findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(selection, isTrue);
    expect(panel, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('glass covers the gallery, scrolling toolbar and filter sheet', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 420);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({
      'theme_mode': 'light',
      'visual_theme': 'frostedGlass',
      'motion_enabled': false,
    });
    await tester.pumpWidget(AvacaApp(db: GoldenFixtureDatabase()));
    await tester.pumpAndSettle();

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    final context = tester.element(find.byType(Scaffold));
    expect(
      scaffold.backgroundColor ?? Theme.of(context).scaffoldBackgroundColor,
      AppPalettes.frostedGlass.surface,
    );
    expect(scaffold.extendBodyBehindAppBar, isTrue);
    final toolbarBottom = tester.getBottomLeft(find.byType(AppBar)).dy;
    final firstCard = find.byType(ActressCard).first;
    expect(tester.getTopLeft(firstCard).dy, greaterThan(toolbarBottom));

    await tester.drag(find.byType(GridView), const Offset(0, -56));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(firstCard).dy, lessThan(toolbarBottom));
    expect(
      tester
          .widgetList<BackdropFilter>(
            find.descendant(
              of: firstCard,
              matching: find.byType(BackdropFilter),
            ),
          )
          .any((filter) => filter.enabled),
      isTrue,
    );
    await tester.tap(find.byTooltip('Filter & Sort'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widgetList<BackdropFilter>(
            find.descendant(
              of: find.byType(BottomSheet),
              matching: find.byType(BackdropFilter),
            ),
          )
          .any((filter) => filter.enabled),
      isTrue,
    );
  });

  testWidgets('two separate expanders and a theme that applies and persists', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'app_locale': 'en',
      'theme_mode': 'light',
      'pure_black': true,
    });
    final database = GoldenFixtureDatabase();
    await tester.pumpWidget(AvacaApp(db: database));
    await tester.pumpAndSettle();
    await _openAppearance(tester);

    expect(find.byKey(_themeTile), findsOneWidget);
    expect(find.byKey(_appearanceTile), findsOneWidget);
    expect(find.byKey(_motionControl), findsOneWidget);
    expect(find.byKey(_standard), findsNothing);
    expect(find.text('Custom Palette'), findsNothing);

    await tester.tap(find.byKey(_themeTile));
    await _advance(tester);
    expect(find.byKey(_standard), findsOneWidget);
    expect(find.text('Custom Palette'), findsNothing);
    await tester.tap(find.byKey(_appearanceTile));
    await _advance(tester);
    expect(find.text('Custom Palette'), findsOneWidget);
    expect(find.byKey(_standard), findsOneWidget);
    expect(find.byType(Divider), findsNothing);
    expect(_surfaces(tester).glass, 0);
    await tester.tap(find.byKey(_glass));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(_surfaces(tester).glass, allOf(greaterThan(0), lessThan(1)));
    await _advance(tester);
    expect(_surfaces(tester).glass, 1);
    final locked = find.byKey(const ValueKey('appearance-locked'));
    expect(tester.widget<ListTile>(locked).enabled, isFalse);
    expect(
      find.text('Frosted Glass uses a fixed dark appearance.'),
      findsOneWidget,
    );
    expect(find.text('Custom Palette'), findsNothing);
    await tester.tap(locked);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await _advance(tester);
    expect(find.byKey(_appearanceTile), findsNothing);
    expect(find.byKey(_motionControl), findsOneWidget);
    expect(
      Theme.of(tester.element(find.byType(AppBar).last)).appBarTheme.shape,
      isNull,
    );
    expect(
      tester
          .widgetList<BackdropFilter>(find.byType(BackdropFilter))
          .where((f) => f.enabled)
          .length,
      greaterThan(2),
    );

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(_surfaces(tester).glass, 1);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(AvacaApp(db: database));
    await tester.pumpAndSettle();
    expect(_surfaces(tester).glass, 1);
    await _openAppearance(tester);
    expect(locked, findsOneWidget);
    await tester.tap(find.byKey(_themeTile));
    await _advance(tester);
    await tester.tap(find.byKey(_standard));
    await _advance(tester);
    expect(_surfaces(tester).glass, 0);
    expect(find.byKey(_appearanceTile), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('theme_mode'), 'light');
    expect(prefs.getBool('pure_black'), isTrue);
  });

  testWidgets(
    'motion previews compare both transitions and save the selection',
    (tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      addTearDown(
        () => tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        ),
      );
      final database = GoldenFixtureDatabase();
      await tester.pumpWidget(AvacaApp(db: database));
      await tester.pumpAndSettle();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await _openAppearance(tester);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();

      final instant = find.byKey(_noMotionPreview);
      final smooth = find.byKey(_motionPreview);
      Finder picture(Finder choice) =>
          find.descendant(of: choice, matching: find.byType(RepaintBoundary));
      final instantStart = await _frameHash(tester, picture(instant));
      final smoothStart = await _frameHash(tester, picture(smooth));
      await tester.pump(const Duration(milliseconds: 660));
      expect(await _frameHash(tester, picture(instant)), instantStart);
      expect(await _frameHash(tester, picture(smooth)), isNot(smoothStart));
      await tester.pump(const Duration(milliseconds: 200));
      expect(await _frameHash(tester, picture(instant)), isNot(instantStart));

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      final paused = await _frameHash(tester, picture(smooth));
      await tester.pump(const Duration(seconds: 1));
      expect(await _frameHash(tester, picture(smooth)), paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

      await tester.tap(instant);
      await _advance(tester);
      expect(tester.widget<Semantics>(instant).properties.selected, isTrue);
      expect(tester.widget<Semantics>(smooth).properties.selected, isFalse);
      expect(AppMotion.enabledOf(tester.element(smooth)), isFalse);
      expect(_currentRoute(tester).reverseTransitionDuration, Duration.zero);
      expect(
        tester
            .widget<ExpansionTile>(find.byKey(_appearanceTile))
            .expansionAnimationStyle,
        AnimationStyle.noAnimation,
      );

      await tester.tap(smooth);
      await _advance(tester);
      expect(tester.widget<Semantics>(smooth).properties.selected, isTrue);
      expect(AppMotion.enabledOf(tester.element(smooth)), isTrue);
      await tester.tap(instant);
      await _advance(tester);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(AvacaApp(db: database));
      await tester.pumpAndSettle();
      await _openAppearance(tester);
      expect(tester.widget<Semantics>(instant).properties.selected, isTrue);
      expect(_currentRoute(tester).transitionDuration, Duration.zero);

      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Filter & Sort'));
      await tester.pump();
      final sheet = tester.element(find.byType(BottomSheet));
      expect(ModalRoute.of(sheet)?.transitionDuration, Duration.zero);
    },
  );

  testWidgets('system reduction and keyboard on a narrow scaled viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 650);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    await tester.pumpWidget(AvacaApp(db: GoldenFixtureDatabase()));
    await tester.pumpAndSettle();
    await _openAppearance(tester);

    expect(find.text('Your system is set to reduce motion'), findsOneWidget);
    final smooth = find.byKey(_motionPreview);
    expect(tester.widget<Semantics>(smooth).properties.selected, isTrue);
    expect(_currentRoute(tester).transitionDuration, Duration.zero);
    final picture = find.descendant(
      of: smooth,
      matching: find.byType(RepaintBoundary),
    );
    final still = await _frameHash(tester, picture);
    await tester.pump(const Duration(seconds: 1));
    expect(await _frameHash(tester, picture), still);
    await tester.tap(find.byKey(_noMotionPreview));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Semantics>(find.byKey(_noMotionPreview))
          .properties
          .selected,
      isTrue,
    );
    await tester.tap(find.byKey(_themeTile));
    await tester.pumpAndSettle();
    final card = tester.element(find.byKey(_glass));
    for (var count = 0; count < 10; count++) {
      final focused = FocusManager.instance.primaryFocus?.context as Element?;
      var withinCard = false;
      focused?.visitAncestorElements((ancestor) {
        withinCard = ancestor == card;
        return !withinCard;
      });
      if (withinCard) break;
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(_surfaces(tester).glass, 1);
    expect(tester.takeException(), isNull);
  });
}

Future<(Uint8List, int)> _capture(WidgetTester tester, Finder finder) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(finder);
  return (await tester.runAsync(() async {
    final image = await boundary.toImage();
    try {
      final rgba = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      return (rgba.buffer.asUint8List(), image.width);
    } finally {
      image.dispose();
    }
  }))!;
}

Future<int> _frameHash(WidgetTester tester, Finder finder) async =>
    Object.hashAll((await _capture(tester, finder)).$1);

Future<void> _openAppearance(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Settings'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Theme & Appearance'));
  await _advance(tester);
}

Future<void> _advance(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump();
}

AppSurfaces _surfaces(WidgetTester tester) =>
    AppSurfaces.of(tester.element(find.byType(AppBar).last));

ModalRoute<dynamic> _currentRoute(WidgetTester tester) =>
    ModalRoute.of(tester.element(find.byKey(_motionPreview)))!;
