import 'package:avaca/core/app_appearance.dart';
import 'package:avaca/core/config.dart';
import 'package:avaca/core/database.dart';
import 'package:avaca/l10n/app_localizations.dart';
import 'package:avaca/views/detail_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _TrackingDatabase extends AppDatabase {
  bool? trackingEnabled;
  bool? savedValue;

  @override
  Future<int> getWorkCountForActress(int actressId) async => 0;

  @override
  Future<Map<String, Object?>?> getActressById(int actressId) async {
    return {
      'id': actressId,
      'name': '同步測試',
      'img_path': '',
      'main_type': '',
      'memo': '',
      'height': '',
      'weight': '',
      'bwh': '',
      'cup': '',
      'birth_date': null,
      'rating_face': null,
      'rating_chest': null,
      'rating_body': null,
      'rating_charm': null,
      if (trackingEnabled != null) 'tracking_enabled': trackingEnabled! ? 1 : 0,
    };
  }

  @override
  Future<bool> updateActressTrackingEnabled({
    required int actressId,
    required bool enabled,
  }) async {
    savedValue = enabled;
    trackingEnabled = enabled;
    return true;
  }
}

void main() {
  testWidgets('sync switch defaults on and persists toggling off', (
    tester,
  ) async {
    final database = _TrackingDatabase();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.fromPalette(AppPalettes.light),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('zh', 'TW'),
        home: DetailView(db: database, actressId: 1),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('新作檢查'), findsOneWidget);
    expect(find.text('退役可關閉'), findsNothing);
    final toggle = find.byKey(const Key('detail-tracking-switch'));
    expect(toggle, findsOneWidget);
    expect(tester.widget<Switch>(toggle).value, isTrue);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(database.savedValue, isFalse);
    expect(tester.widget<Switch>(toggle).value, isFalse);
  });

  for (final theme in AppVisualTheme.values) {
    for (final (size, textScale) in [
      (const Size(390, 844), 1.0),
      (const Size(320, 640), 1.0),
      (const Size(320, 640), 1.6),
    ]) {
      testWidgets(
        'three controls beside avatar are equal height and flush with '
        'the avatar at ${size.width}dp x$textScale in $theme',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            MediaQuery(
              data: MediaQueryData(
                size: size,
                textScaler: TextScaler.linear(textScale),
              ),
              child: MaterialApp(
                theme: AppTheme.fromPalette(
                  AppPalettes.light,
                  visualTheme: theme,
                ),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                locale: const Locale('zh', 'TW'),
                home: DetailView(db: _TrackingDatabase(), actressId: 1),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          final avatar = tester.getRect(
            find.byKey(const Key('detail-profile-image')),
          );
          final works = tester.getRect(
            find.byKey(const Key('detail-works-button')),
          );
          final rating = tester.getRect(
            find.byKey(const Key('detail-rating-button')),
          );
          final tracking = tester.getRect(
            find.byKey(const Key('detail-tracking-switch-row')),
          );

          expect(works.height, closeTo(rating.height, 1));
          expect(rating.height, closeTo(tracking.height, 1));
          expect(works.top, closeTo(avatar.top, 1));
          expect(tracking.bottom, closeTo(avatar.bottom, 1));
        },
      );
    }

    testWidgets('sync switch row fits 320dp at 1.6 text scale in $theme', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(1.6),
          ),
          child: MaterialApp(
            theme: AppTheme.fromPalette(AppPalettes.light, visualTheme: theme),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('zh', 'TW'),
            home: DetailView(db: _TrackingDatabase(), actressId: 1),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('新作檢查'), findsOneWidget);
      expect(find.byKey(const Key('detail-tracking-switch')), findsOneWidget);
    });
  }
}
