import 'package:avaca/core/app_appearance.dart';
import 'package:avaca/core/config.dart';
import 'package:avaca/core/database.dart';
import 'package:avaca/l10n/app_localizations.dart';
import 'package:avaca/models/global_search.dart';
import 'package:avaca/views/home_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SearchDatabase extends AppDatabase {
  final List<String> queries = [];

  @override
  Future<List<Map<String, Object?>>> getAllActresses({
    String searchKeyword = '',
    String filterType = '全部',
    String sortBy = '新增時間 (新到舊)',
  }) async {
    return const [
      {'id': 1, 'name': '畫廊女優', 'img_path': null, 'main_type': ''},
    ];
  }

  @override
  Future<GlobalSearchResults> searchCollection(
    String query, {
    int limitPerSection = 50,
  }) async {
    queries.add(query);
    if (query == '找不到') return GlobalSearchResults.empty;
    return const GlobalSearchResults(
      actresses: [ActressSearchHit(id: 1, name: '涼森れむ', matchedAlias: 'れむたん')],
      actressCount: 1,
      works: [
        WorkSearchHit(
          id: 7,
          code: 'ABC-123',
          title: '夏日物語',
          releaseDate: '2024-07-16',
          actressNames: ['涼森れむ'],
          isStored: true,
        ),
      ],
      workCount: 1,
    );
  }

  @override
  Future<Map<String, Object?>?> getWorkById(
    int workId, {
    int? currentActressId,
  }) async {
    return {
      'id': workId,
      'code': 'ABC-123',
      'title': '夏日物語',
      'release_date': '2024-07-16',
      'card_image_path': '',
      'detail_image_path': '',
      'is_stored': 1,
      'performers': const [],
      'related_performers': const [],
    };
  }

  @override
  Future<String?> getSetting(String key) async => null;
}

Widget _app(_SearchDatabase database, AppVisualTheme theme) {
  return MaterialApp(
    theme: AppTheme.fromPalette(AppPalettes.light, visualTheme: theme),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('zh', 'TW'),
    routes: {
      '/detail/1': (_) => Scaffold(appBar: AppBar(), body: const Text('女優詳細頁')),
    },
    home: HomeView(db: database),
  );
}

Future<void> _openSearchAndType(WidgetTester tester, String text) async {
  await tester.tap(find.widgetWithIcon(IconButton, Icons.search));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField), text);
}

void main() {
  for (final theme in AppVisualTheme.values) {
    testWidgets('grouped global search results and navigation in $theme', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final database = _SearchDatabase();
      await tester.pumpWidget(_app(database, theme));
      await tester.pumpAndSettle();
      expect(find.text('畫廊女優'), findsOneWidget);

      await _openSearchAndType(tester, 'abc123');
      // Debounced: no query until typing pauses.
      await tester.pump(const Duration(milliseconds: 100));
      expect(database.queries, isEmpty);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(database.queries, ['abc123']);

      expect(find.text('女優（1）'), findsOneWidget);
      expect(find.text('作品（1）'), findsOneWidget);
      expect(find.text('れむたん'), findsOneWidget);
      expect(find.text('夏日物語'), findsOneWidget);
      expect(find.textContaining('ABC-123'), findsOneWidget);
      expect(find.byIcon(Icons.bookmark), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Work row opens the existing work detail page.
      await tester.tap(find.byKey(const Key('search-work-7')));
      await tester.pumpAndSettle();
      expect(find.text('ABC-123'), findsWidgets);
      Navigator.of(tester.element(find.text('夏日物語').last)).pop();
      await tester.pumpAndSettle();

      // Actress row opens the existing detail page.
      await tester.tap(find.byKey(const Key('search-actress-1')));
      await tester.pumpAndSettle();
      expect(find.text('女優詳細頁'), findsOneWidget);
      Navigator.of(tester.element(find.text('女優詳細頁'))).pop();
      await tester.pumpAndSettle();

      // Clearing returns to the filter/sort gallery.
      await tester.tap(find.byKey(const Key('home-search-clear')));
      await tester.pumpAndSettle();
      expect(find.text('畫廊女優'), findsOneWidget);
      expect(find.byKey(const Key('home-search-results')), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('plain no-result state', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final database = _SearchDatabase();
    await tester.pumpWidget(_app(database, AppVisualTheme.standard));
    await tester.pumpAndSettle();

    await _openSearchAndType(tester, '找不到');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(find.text('找不到符合的女優或作品'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
