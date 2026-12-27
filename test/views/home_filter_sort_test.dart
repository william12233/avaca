import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:avaca/components/frame_image.dart';
import 'package:avaca/components/actress_card.dart';
import 'package:avaca/controllers/settings_controller.dart';
import 'package:avaca/core/app_appearance.dart';
import 'package:avaca/core/config.dart';
import 'package:avaca/core/database.dart';
import 'package:avaca/l10n/app_localizations.dart';
import 'package:avaca/main.dart';
import 'package:avaca/models/actress_label.dart';
import 'package:avaca/models/global_search.dart';
import 'package:avaca/views/home_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';

class _RecordingHomeDatabase extends AppDatabase {
  final List<({String filter, String sort})> queries = [];
  final randomWorkQueries = <bool>[];
  Future<Map<String, Object?>?> Function()? randomWork;
  List<Map<String, Object?>> cards = const [
    {'id': 1, 'name': '測試女優', 'img_path': null},
  ];

  @override
  Future<List<Map<String, Object?>>> getAllActresses({
    String searchKeyword = '',
    String filterType = '全部',
    String sortBy = '新增時間 (新到舊)',
  }) async {
    queries.add((filter: filterType, sort: sortBy));
    if (searchKeyword.isNotEmpty) return [];
    return cards;
  }

  @override
  Future<GlobalSearchResults> searchCollection(
    String query, {
    int limitPerSection = 50,
  }) async {
    return GlobalSearchResults.empty;
  }

  @override
  Future<Map<String, Object?>?> getRandomWork({bool storedOnly = false}) async {
    randomWorkQueries.add(storedOnly);
    return randomWork?.call();
  }

  @override
  Future<String?> getSetting(String key) async => null;
}

void main() {
  for (final theme in AppVisualTheme.values) {
    testWidgets('draws connected segments in edit order in $theme', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 520);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      SharedPreferences.setMockInitialValues({});
      final database = _RecordingHomeDatabase()
        ..cards = const [
          {
            'id': 1,
            'name': '多標籤',
            'main_type': 'fc2, 無修正, 欧美, Censored, 国内, FC2, legacy',
          },
          {'id': 2, 'name': '單標籤', 'main_type': '国产'},
          {'id': 3, 'name': '無標籤', 'main_type': ''},
        ];
      final settings = SettingsController(db: database);
      addTearDown(settings.dispose);
      await settings.loadFromPrefs();
      await tester.pumpWidget(
        _homeApp(database, settings: settings, visualTheme: theme),
      );
      await tester.pumpAndSettle();

      List<Color> colors(String name) => tester
          .widget<ActressCard>(
            find.ancestor(
              of: find.text(name),
              matching: find.byType(ActressCard),
            ),
          )
          .labelColors;
      final editOrder = ActressLabel.values
          .map((label) => label.defaultColor)
          .toList();
      expect(colors('多標籤'), editOrder);
      expect(colors('單標籤'), [ActressLabel.domestic.defaultColor]);
      expect(colors('無標籤'), isEmpty);
      final painters = find.descendant(
        of: find.ancestor(
          of: find.text('多標籤'),
          matching: find.byType(ActressCard),
        ),
        matching: find.byWidgetPredicate(
          (widget) => widget is CustomPaint && widget.foregroundPainter != null,
        ),
      );
      final border = tester.widget<CustomPaint>(painters.first);
      final size = tester.getSize(painters.first);
      expect(size.width, lessThan(100));
      const corner = 1 + 42 / math.pi;
      void expectSegments(Size cardSize, double length) {
        final pattern = paints
          ..arc(
            rect: Rect.fromCircle(
              center: const Offset(corner, corner),
              radius: corner - 1,
            ),
            startAngle: math.pi,
            sweepAngle: math.pi / 2,
            color: editOrder.first,
            strokeWidth: 2,
            style: PaintingStyle.stroke,
          );
        for (var i = 1; i < editOrder.length; i++) {
          pattern.rect(
            rect: Rect.fromLTRB(
              corner + (i - 1) * length,
              0,
              corner + i * length,
              2,
            ),
            color: editOrder[i],
          );
        }
        expect(
          (Canvas canvas) => border.foregroundPainter!.paint(canvas, cardSize),
          pattern,
        );
      }

      expectSegments(size, (size.width - corner - 12) / 4);
      expectSegments(const Size(160, 170), 21);

      await tester.tap(find.text('多標籤'));
      await tester.pumpAndSettle();
      expect(find.text('Card 1'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      final galleryQueries = database.queries.length;
      const customColor = Color(0xFF123456);
      expect(await settings.actressLabelBordersChanged(false), isTrue);
      await tester.pumpAndSettle();
      expect(colors('多標籤'), isEmpty);
      expect(
        await settings.actressLabelColorChanged(ActressLabel.fc2, customColor),
        isTrue,
      );
      expect(await settings.actressLabelBordersChanged(true), isTrue);
      await tester.pumpAndSettle();
      expect(colors('多標籤')[ActressLabel.fc2.index], customColor);
      expect(database.queries.length, galleryQueries);
      await settings.actressLabelBordersChanged(false);

      final restored = SettingsController(db: database);
      addTearDown(restored.dispose);
      await restored.loadFromPrefs();
      expect(restored.actressLabelBorders, isFalse);
      expect(restored.actressLabelColor(ActressLabel.fc2), customColor);
      expect(
        restored.actressLabelColor(ActressLabel.western),
        ActressLabel.western.defaultColor,
      );
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('filter and sort choices apply immediately and stay open', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final database = _RecordingHomeDatabase();
    await tester.pumpWidget(_homeApp(database));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();

    expect(find.byType(ChoiceChip), findsNWidgets(12));
    expect(
      tester
          .widgetList<ChoiceChip>(find.byType(ChoiceChip))
          .every((chip) => chip.showCheckmark == false),
      isTrue,
    );
    expect(find.text('套用設定'), findsNothing);

    final beforeFilter = database.queries.length;
    await tester.tap(find.text('有碼'));
    await tester.pumpAndSettle();
    expect(database.queries.length, beforeFilter + 1);
    expect(database.queries.last.filter, '有碼');
    expect(find.byType(BottomSheet), findsOneWidget);

    final beforeModifiedSort = database.queries.length;
    await tester.tap(find.text('修改時間（舊到新）'));
    await tester.pumpAndSettle();
    expect(database.queries.length, beforeModifiedSort + 1);
    expect(database.queries.last.sort, '修改時間 (舊到新)');
    expect(find.byType(BottomSheet), findsOneWidget);

    final beforeAgeSort = database.queries.length;
    await tester.tap(find.text('年齡（低到高）'));
    await tester.pumpAndSettle();
    expect(database.queries.length, beforeAgeSort + 1);
    expect(database.queries.last.sort, '年齡 (低到高)');
    expect(find.byType(BottomSheet), findsOneWidget);
  });

  testWidgets('compact Chinese filter choices fit one portrait row', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(_homeApp(_RecordingHomeDatabase()));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();

    final chips = find.byType(ChoiceChip);
    final filterTops = List.generate(
      6,
      (index) => tester.getTopLeft(chips.at(index)).dy,
    );
    expect(filterTops.toSet(), hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('rating sorts live in a collapsed group with selected summary', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final database = _RecordingHomeDatabase();
    await tester.pumpWidget(_homeApp(database));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();

    final ratingGroup = find.byKey(
      const ValueKey('home-rating-sort-expansion'),
    );
    expect(ratingGroup, findsOneWidget);
    final tile = tester.widget<ExpansionTile>(ratingGroup);
    expect(tile.shape, const Border());
    expect(tile.collapsedShape, const Border());
    expect(find.byType(ChoiceChip), findsNWidgets(12));
    expect(find.text('臉部評價（高到低）'), findsNothing);

    await tester.tap(ratingGroup);
    await tester.pumpAndSettle();
    expect(find.byType(ChoiceChip), findsNWidgets(17));
    await tester.tap(find.text('臉部評價（高到低）'));
    await tester.pumpAndSettle();

    expect(database.queries.last.sort, 'rating_face_desc');
    await tester.tap(ratingGroup);
    await tester.pumpAndSettle();
    expect(find.text('臉部評價（高到低）'), findsOneWidget);
    expect(find.byType(ChoiceChip), findsNWidgets(12));
  });

  testWidgets('AVACA draws from the catalog even with an empty gallery', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 520);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final database = _RecordingHomeDatabase();
    final thumbnail = FileImage(File('assets/icon.png').absolute);
    final directory = Directory.systemTemp.createTempSync('avaca-random-work-');
    addTearDown(() => directory.deleteSync(recursive: true));
    final detail = FileImage(
      File('${directory.path}/detail.png')
        ..writeAsBytesSync(img.encodePng(img.Image(width: 4, height: 3))),
    );
    final longTitle = List.filled(30, '作品長標題').join(' ');
    database.randomWork = () async => {
      'code': 'TEST-001',
      'title': longTitle,
      'card_image_path': thumbnail.file.path,
      'detail_image_path': detail.file.path,
    };
    await tester.pumpWidget(_homeApp(database));
    await tester.pumpAndSettle();
    final appTitle = find.text('AVACA');
    await tester.runAsync(() async {
      await precacheImage(thumbnail, tester.element(appTitle));
      await precacheImage(detail, tester.element(appTitle));
    });

    await tester.tap(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();
    await tester.tap(find.text('有碼'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('搜尋'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '無結果');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('測試女優'), findsNothing);
    expect(find.text('找不到符合的女優或作品'), findsOneWidget);
    expect(database.queries.last.filter, '有碼');
    expect(database.randomWorkQueries, isEmpty);

    await tester.tap(appTitle);
    await tester.pumpAndSettle();
    final dialog = find.byKey(const ValueKey('random-work-dialog'));
    expect(find.text('隨機作品'), findsNothing);
    final semantics = tester.ensureSemantics();
    try {
      await tester.pump();
      expect(find.bySemanticsLabel('隨機作品'), findsAtLeastNWidgets(1));
    } finally {
      semantics.dispose();
    }
    expect(find.text('TEST-001'), findsOneWidget);
    expect(find.text(longTitle), findsOneWidget);
    final backdrop = find.byKey(const ValueKey('random-work-background'));
    final foreground = find.byKey(const ValueKey('random-work-detail'));
    FrameImage imageFor(Finder layer) => tester.widget<FrameImage>(
      find.descendant(of: layer, matching: find.byType(FrameImage)),
    );
    expect(imageFor(backdrop).source, thumbnail);
    expect(imageFor(backdrop).fit, BoxFit.cover);
    expect(imageFor(foreground).source, detail);
    expect(imageFor(foreground).fit, BoxFit.contain);
    expect(
      tester.getRect(backdrop),
      tester.getRect(
        find.ancestor(of: backdrop, matching: find.byType(Stack)).first,
      ),
    );
    expect(
      tester
          .widget<Opacity>(
            find.ancestor(of: backdrop, matching: find.byType(Opacity)).first,
          )
          .opacity,
      0.18,
    );
    final scrollable = find.descendant(
      of: dialog,
      matching: find.byType(Scrollable),
    );
    expect(
      tester.state<ScrollableState>(scrollable).position.maxScrollExtent,
      greaterThan(0),
    );
    expect(database.randomWorkQueries, [false]);

    await tester.tap(find.text('關閉'));
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);

    database.randomWork = () async => {
      'code': 'TEST-002',
      'title': '只有封面的作品',
      'card_image_path': thumbnail.file.path,
      'detail_image_path': '/missing-test-detail.png',
    };
    await tester.tap(appTitle);
    await tester.pumpAndSettle();
    final fallback = find.descendant(
      of: foreground,
      matching: find.byWidgetPredicate(
        (widget) => widget is FrameImage && widget.source == thumbnail,
      ),
    );
    await _waitForImage(tester, fallback);
    expect(fallback, findsOneWidget);
    await tester.tap(find.text('關閉'));
    await tester.pumpAndSettle();

    database.randomWork = () async => {
      'code': 'TEST-003',
      'title': '沒有縮圖的作品',
      'card_image_path': '/missing-test-thumbnail.png',
    };
    await tester.tap(appTitle);
    await tester.pumpAndSettle();
    expect(find.text('TEST-003'), findsOneWidget);
    expect(find.text('沒有縮圖的作品'), findsOneWidget);
    final placeholder = find.byIcon(Icons.movie_outlined);
    await _waitForImage(tester, placeholder);
    expect(placeholder, findsOneWidget);
    expect(database.randomWorkQueries, [false, false, false]);
    expect(tester.takeException(), isNull);

    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);
  });

  testWidgets('random work dialog handles an empty catalog and a load error', (
    tester,
  ) async {
    final database = _RecordingHomeDatabase();
    await tester.pumpWidget(_homeApp(database));
    await tester.pumpAndSettle();

    await tester.tap(find.text('AVACA'));
    await tester.pumpAndSettle();
    expect(find.text('尚無作品'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('random-work-dialog')), findsNothing);

    final pendingWork = Completer<Map<String, Object?>?>();
    database.randomWork = () => pendingWork.future;
    await tester.tap(find.text('AVACA'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    pendingWork.completeError(StateError('測試錯誤'));
    await tester.pumpAndSettle();
    expect(find.textContaining('載入失敗'), findsOneWidget);
    expect(find.textContaining('測試錯誤'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('home title uses the chosen random work scope after restart', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'app_locale': 'zh_TW',
      'motion_enabled': false,
    });
    final database = _RecordingHomeDatabase();
    final appTitle = find.text('AVACA');

    Future<void> chooseScope(String label) async {
      await tester.tap(find.byTooltip('設定'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('介面'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('首頁隨機作品'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      for (var page = 0; page < 2; page++) {
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }
    }

    Future<void> expectEmptyDraw(String message) async {
      await tester.tap(appTitle);
      await tester.pumpAndSettle();
      expect(find.text(message), findsOneWidget);
      await tester.tap(find.text('關閉'));
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(AvacaApp(db: database));
    await tester.pumpAndSettle();
    await expectEmptyDraw('尚無作品');
    await chooseScope('僅已收藏作品');
    await expectEmptyDraw('目前沒有已收藏的作品');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(AvacaApp(db: database));
    await tester.pumpAndSettle();
    await expectEmptyDraw('目前沒有已收藏的作品');
    await chooseScope('全部作品');
    await expectEmptyDraw('尚無作品');

    expect(database.randomWorkQueries, [false, true, true, false]);
  });
}

Widget _homeApp(
  AppDatabase database, {
  SettingsController? settings,
  AppVisualTheme visualTheme = AppVisualTheme.standard,
}) {
  return MaterialApp(
    theme: AppTheme.fromPalette(AppPalettes.light, visualTheme: visualTheme),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('zh', 'TW'),
    routes: {
      '/detail/1': (_) =>
          Scaffold(appBar: AppBar(), body: const Text('Card 1')),
    },
    home: HomeView(db: database, settingsController: settings),
  );
}

Future<void> _waitForImage(WidgetTester tester, Finder finder) async {
  for (var attempt = 0; attempt < 100 && finder.evaluate().isEmpty; attempt++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await tester.pump(const Duration(milliseconds: 16));
  }
}
