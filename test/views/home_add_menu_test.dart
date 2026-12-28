import 'package:avaca/core/app_appearance.dart';
import 'package:avaca/core/config.dart';
import 'package:avaca/core/database.dart';
import 'package:avaca/l10n/app_localizations.dart';
import 'package:avaca/views/home_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _EmptyDatabase extends AppDatabase {
  @override
  Future<List<Map<String, Object?>>> getAllActresses({
    String searchKeyword = '',
    String filterType = '全部',
    String sortBy = '新增時間 (新到舊)',
  }) async => const [];

  @override
  Future<String?> getSetting(String key) async => null;
}

Widget _app(AppVisualTheme theme) {
  return MaterialApp(
    theme: AppTheme.fromPalette(AppPalettes.light, visualTheme: theme),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('zh', 'TW'),
    home: HomeView(db: _EmptyDatabase()),
  );
}

void main() {
  for (final theme in AppVisualTheme.values) {
    testWidgets(
      'add menu opens full-width items from the 40dp icon slot in $theme',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(1.3),
            ),
            child: _app(theme),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // The add entry is an icon in the same compact slot as its
        // neighbours, not a squeezed text button.
        final addButton = find.byKey(const Key('home-add-menu'));
        expect(addButton, findsOneWidget);
        expect(find.byIcon(Icons.add), findsOneWidget);
        expect(tester.getSize(addButton), const Size(40, 40));

        await tester.tap(addButton);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Regression: PopupMenuButton.constraints sizes the menu, so the
        // old 40dp cap wrapped item text vertically （新 over 增）. Items
        // must render on one line at natural menu width.
        for (final label in ['新增收藏', 'FC2 番號查詢', '未辨識作品']) {
          final item = find.ancestor(
            of: find.text(label),
            matching: find.byType(PopupMenuItem<String>),
          );
          expect(item, findsOneWidget, reason: label);
          final size = tester.getSize(item);
          expect(size.width, greaterThan(120), reason: '$label width');
          expect(size.height, lessThan(72), reason: '$label height');
        }
      },
    );
  }
}
