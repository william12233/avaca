import 'package:avaca/core/database.dart';
import 'package:avaca/l10n/app_localizations.dart';
import 'package:avaca/models/work_storage.dart';
import 'package:avaca/views/work_detail_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows all cast and only links to other confirmed local pages', (
    tester,
  ) async {
    final requestedRoutes = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh', 'TW'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        onGenerateRoute: (settings) {
          if (settings.name != null) {
            requestedRoutes.add(settings.name!);
          }
          return MaterialPageRoute<void>(
            builder: (_) => const SizedBox.shrink(),
          );
        },
        home: WorkDetailView(
          db: _WorkDetailDatabase(),
          workId: 7,
          currentActressId: 1,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('related-actresses-section')), findsOneWidget);
    expect(find.text('女優'), findsOneWidget);
    expect(find.text('當前女優'), findsOneWidget);
    expect(find.text('本地女優'), findsOneWidget);
    expect(find.text('別名女優'), findsOneWidget);
    expect(find.text('未建立頁面'), findsOneWidget);
    expect(find.widgetWithText(TextButton, '未建立頁面'), findsNothing);
    expect(find.widgetWithText(TextButton, '當前女優'), findsNothing);
    await tester.tap(find.text('當前女優'));
    await tester.pumpAndSettle();
    expect(requestedRoutes, isEmpty);

    await tester.tap(find.widgetWithText(TextButton, '本地女優'));
    await tester.pumpAndSettle();
    expect(requestedRoutes, ['/detail/2']);
  });

  testWidgets('shows FC2 seller, runtime and a single credited performer', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh', 'TW'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: WorkDetailView(
          db: _WorkDetailDatabase(singleFc2: true),
          workId: 7,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('女優'), findsOneWidget);
    expect(find.text('唯一出演女優'), findsOneWidget);
    expect(find.text('販賣者：發行商'), findsOneWidget);
    expect(find.text('收錄時間：120 分鐘'), findsOneWidget);
  });

  testWidgets('edits and shows the work storage record', (tester) async {
    final database = _WorkDetailDatabase();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh', 'TW'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: WorkDetailView(db: database, workId: 7),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('work-storage-action')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('work-storage-dialog')), findsOneWidget);
    expect(find.byKey(const Key('work-storage-saved-switch')), findsNothing);
    for (final option in WorkStorageOption.values) {
      expect(
        tester
            .widget<FilterChip>(
              find.byKey(Key('work-storage-option-${option.storageValue}')),
            )
            .selected,
        isFalse,
      );
    }

    await tester.tap(find.byKey(const Key('work-storage-option-cracked')));
    await tester.tap(find.byKey(const Key('work-storage-option-subtitles')));
    await tester.tap(find.byKey(const Key('work-storage-quality-4K')));
    await tester.tap(find.byKey(const Key('work-storage-frame-rate-30')));
    await tester.tap(find.byKey(const Key('work-storage-save')));
    await tester.pumpAndSettle();

    expect(
      database.savedStorage,
      const WorkStorageRecord(
        storageOptions: {
          WorkStorageOption.cracked,
          WorkStorageOption.subtitles,
        },
        quality: '4K',
        frameRate: 30,
      ),
    );
    expect(find.textContaining('4K/30'), findsOneWidget);
  });
}

class _WorkDetailDatabase extends AppDatabase {
  _WorkDetailDatabase({this.singleFc2 = false});

  final bool singleFc2;
  WorkStorageRecord? savedStorage;

  @override
  Future<void> updateWorkStorage({
    required int workId,
    required WorkStorageRecord record,
  }) async {
    savedStorage = record;
  }

  @override
  Future<Map<String, Object?>?> getWorkById(
    int workId, {
    int? currentActressId,
  }) async {
    return {
      'id': workId,
      'code': singleFc2 ? 'FC2-PPV-700' : 'MULTI-007',
      'title': '多人作品',
      'release_date': '2026-01-01',
      'duration_minutes': 120,
      'studio': '工作室',
      'publisher': '發行商',
      'series': '系列',
      'detail_image_path': '',
      'is_stored': 0,
      'storage_cracked': 0,
      'storage_original': 0,
      'storage_subtitles': 0,
      'storage_quality': null,
      'storage_frame_rate': null,
      'performers': singleFc2
          ? [
              {'name': '唯一出演女優', 'actress_id': null, 'source': 'fc2db'},
            ]
          : [
              {'name': '當前女優', 'actress_id': 1, 'source': 'javbus'},
              {'name': '本地女優', 'actress_id': 2, 'source': 'javbus'},
              {'name': '別名女優', 'actress_id': 3, 'source': 'javbus'},
              {'name': '未建立頁面', 'actress_id': null, 'source': 'javbus'},
            ],
    };
  }
}
