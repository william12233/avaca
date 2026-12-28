import 'package:avaca/core/database.dart';
import 'package:avaca/l10n/app_localizations.dart';
import 'package:avaca/models/work_scrape_options.dart';
import 'package:avaca/models/work_storage.dart';
import 'package:avaca/services/works_scrape_service.dart';
import 'package:avaca/views/works_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _BatchWorksDatabase extends AppDatabase {
  List<int>? batchIds;
  WorkStoragePatch? batchPatch;

  @override
  Future<Map<String, Object?>?> getActressById(int actressId) async => {
    'id': actressId,
    'name': '涼森れむ',
    'img_path': '',
    'main_type': '有碼',
  };

  @override
  Future<List<Map<String, Object?>>> getWorksForActress(int actressId) async =>
      const [
        {
          'id': 1,
          'code': 'ABF-367',
          'title': '第一部',
          'release_date': '2026-07-17',
          'card_image_path': '',
          'detail_image_path': '',
        },
        {
          'id': 2,
          'code': 'SONE-833',
          'title': '第二部',
          'release_date': '2026-06-20',
          'card_image_path': '',
          'detail_image_path': '',
        },
      ];

  @override
  Future<int> updateWorksStorageBatch({
    required List<int> workIds,
    required WorkStoragePatch patch,
  }) async {
    batchIds = workIds;
    batchPatch = patch;
    return workIds.length;
  }

  @override
  Future<String?> getSetting(String key) async => null;

  @override
  Future<void> setSetting(String key, String value) async {}
}

Future<void> _pump(
  WidgetTester tester, {
  required _BatchWorksDatabase database,
  Size size = const Size(390, 844),
  TextScaler textScaler = TextScaler.noScaling,
  ThemeMode themeMode = ThemeMode.light,
  Future<WorksScrapeResult> Function(
    WorkScrapeOptions options,
    WorksScrapeCancellationToken token,
    void Function(WorksScrapeProgress progress) onProgress,
  )?
  scrapeExecutor,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('zh', 'TW'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      themeMode: themeMode,
      darkTheme: ThemeData.dark(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: textScaler),
        child: child!,
      ),
      home: WorksView(
        db: database,
        actressId: 7,
        scrapeExecutor: scrapeExecutor,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _selectBoth(WidgetTester tester) async {
  await tester.longPress(find.byKey(const Key('work-card-1')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('work-card-2')));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('selection bar shows storage, fill, and delete actions', (
    tester,
  ) async {
    final database = _BatchWorksDatabase();
    await _pump(tester, database: database);
    await _selectBoth(tester);

    expect(find.text('已選 2 部'), findsOneWidget);
    expect(find.byKey(const Key('works-batch-storage-action')), findsOneWidget);
    expect(find.byKey(const Key('works-batch-fill-action')), findsOneWidget);
    expect(find.byKey(const Key('works-delete-action')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('selection bar fits 320dp at large text in both themes', (
    tester,
  ) async {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      final database = _BatchWorksDatabase();
      await _pump(
        tester,
        database: database,
        size: const Size(320, 640),
        textScaler: const TextScaler.linear(1.6),
        themeMode: mode,
      );
      await _selectBoth(tester);
      expect(
        find.byKey(const Key('works-batch-storage-action')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    }
  });

  testWidgets('batch storage dialog only sends changed fields', (tester) async {
    final database = _BatchWorksDatabase();
    await _pump(tester, database: database);
    await _selectBoth(tester);

    await tester.tap(find.byKey(const Key('works-batch-storage-action')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('works-batch-storage-dialog')), findsOneWidget);

    // Nothing changed yet: save is disabled.
    final save = tester.widget<FilledButton>(
      find.byKey(const Key('works-batch-storage-save')),
    );
    expect(save.onPressed, isNull);

    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('batch-storage-option-subtitles')),
        matching: find.text('有'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('batch-storage-quality-2K')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('works-batch-storage-save')));
    await tester.pumpAndSettle();

    expect(database.batchIds, unorderedEquals([1, 2]));
    final patch = database.batchPatch!;
    expect(patch.optionChanges, {WorkStorageOption.subtitles: true});
    expect(patch.qualityChanged, isTrue);
    expect(patch.quality, '2K');
    expect(patch.frameRateChanged, isFalse);
    expect(find.text('已更新 2 部作品的儲存記錄'), findsOneWidget);
    // Selection clears after a successful batch edit.
    expect(find.byKey(const Key('works-batch-storage-action')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('batch fill queues only the selected codes, fill-missing only', (
    tester,
  ) async {
    final database = _BatchWorksDatabase();
    WorkScrapeOptions? received;
    await _pump(
      tester,
      database: database,
      scrapeExecutor: (options, token, onProgress) async {
        received = options;
        return const WorksScrapeResult(
          saved: 2,
          excluded: 0,
          failed: 0,
          cancelled: false,
        );
      },
    );
    await _selectBoth(tester);

    await tester.tap(find.byKey(const Key('works-batch-fill-action')));
    await tester.pumpAndSettle();

    expect(received, isNotNull);
    expect(received!.retryWorkCodes, ['ABF-367', 'SONE-833']);
    expect(received!.fillMissingOnly, isTrue);
    expect(received!.syncDetails, isFalse);
    expect(received!.scrapeAliases, isFalse);
    expect(received!.selectedCategories, isEmpty);
    expect(tester.takeException(), isNull);
  });
}
