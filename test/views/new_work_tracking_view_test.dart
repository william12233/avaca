import 'dart:io';

import 'package:avaca/components/new_work_tracking_button.dart';
import 'package:avaca/core/app_appearance.dart';
import 'package:avaca/core/config.dart';
import 'package:avaca/core/database.dart';
import 'package:avaca/l10n/app_localizations.dart';
import 'package:avaca/models/new_work_tracking.dart';
import 'package:avaca/models/work.dart';
import 'package:avaca/services/new_work_tracking_controller.dart';
import 'package:avaca/services/new_work_tracking_repository.dart';
import 'package:avaca/services/scrape_job_coordinator.dart';
import 'package:avaca/views/new_work_inbox_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

TrackingBatch _batch(
  TrackingBatchState state, {
  int settled = 0,
  int total = 50,
  int found = 0,
}) {
  final now = DateTime.utc(2026, 12, 27);
  return TrackingBatch(
    id: 'batch-1',
    state: state,
    totalCount: total,
    foundCount: found,
    createdAt: now,
    updatedAt: now,
    items: [
      for (var i = 0; i < total; i++)
        TrackingBatchItem(
          batchId: 'batch-1',
          actressId: i + 1,
          actressName: '女優$i',
          state: i < settled
              ? TrackingItemState.completed
              : TrackingItemState.pending,
          updatedAt: now,
        ),
    ],
  );
}

Widget _buttonApp(
  AppVisualTheme theme, {
  required TrackingBatch? batch,
  int unseen = 0,
  String? currentName,
  VoidCallback? onPrimary,
}) {
  return MaterialApp(
    theme: AppTheme.fromPalette(AppPalettes.light, visualTheme: theme),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('zh', 'TW'),
    home: Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: NewWorkTrackingButton(
          batch: batch,
          unseenCount: unseen,
          currentActressName: currentName,
          onPrimaryTap: onPrimary ?? () {},
          onInboxTap: () {},
          onRecheckTap: () {},
        ),
      ),
    ),
  );
}

/// Lets real database futures (sqflite ffi) complete inside a widget test.
Future<void> _settleReal(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
    await tester.pump();
  }
}

void main() {
  for (final theme in AppVisualTheme.values) {
    testWidgets('tracking button states in $theme', (tester) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // Idle with unseen badge.
      await tester.pumpWidget(_buttonApp(theme, batch: null, unseen: 3));
      await tester.pumpAndSettle();
      expect(find.text('檢查新作'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Running percentage with current actress.
      await tester.pumpWidget(
        _buttonApp(
          theme,
          batch: _batch(TrackingBatchState.running, settled: 18),
          currentName: '涼森れむ',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('36%（18/50）'), findsOneWidget);
      expect(find.textContaining('涼森れむ'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Paused resume.
      await tester.pumpWidget(
        _buttonApp(
          theme,
          batch: _batch(TrackingBatchState.paused, settled: 18),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('繼續檢查 36%（18/50）'), findsOneWidget);

      // Rate limited resume.
      await tester.pumpWidget(
        _buttonApp(
          theme,
          batch: _batch(TrackingBatchState.rateLimited, settled: 18),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('來源限流'), findsOneWidget);
      expect(find.textContaining('36%（18/50）'), findsOneWidget);

      // Done count.
      await tester.pumpWidget(
        _buttonApp(
          theme,
          batch: _batch(TrackingBatchState.completed, settled: 50, found: 7),
          unseen: 7,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('新作 7 部'), findsOneWidget);
      expect(find.byIcon(Icons.refresh), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('inbox lists new works and supports seen/dismiss', (
    tester,
  ) async {
    late AppDatabase db;
    late NewWorkTrackingRepository repository;
    late NewWorkTrackingController controller;
    late int actressId;
    await tester.runAsync(() async {
      sqfliteFfiInit();
      final directory = await Directory.systemTemp.createTemp(
        'avaca_tracking_ui_',
      );
      db = AppDatabase.forTesting(
        baseDir: directory.path,
        databaseFactory: databaseFactoryFfi,
      );
      await db.init();
      addTearDown(() async {
        await db.close();
        await directory.delete(recursive: true);
      });
      await db.addActress(name: '涼森れむ', mainType: '有碼', imgPath: '');
      actressId = (await db.getAllActresses()).single['id'] as int;
      await db.upsertActressWork(
        actressId: actressId,
        work: const Work(
          code: 'NEW-001',
          title: '新作標題',
          releaseDate: '2026-12-20',
        ),
      );
      repository = NewWorkTrackingRepository(db: db);
      final batch = await repository.createBatch([
        (actressId: actressId, actressName: '涼森れむ'),
        (actressId: 999, actressName: '跳過女優'),
      ]);
      await repository.updateItem(
        batch.items
            .firstWhere((item) => item.actressId == 999)
            .copyWith(
              state: TrackingItemState.skipped,
              reason: TrackingSkipReason.verification,
            ),
      );
      await repository.updateItem(
        batch.items
            .firstWhere((item) => item.actressId == actressId)
            .copyWith(state: TrackingItemState.completed, foundCount: 1),
      );
      await repository.updateBatch(
        batch.copyWith(state: TrackingBatchState.completed, foundCount: 1),
      );
      await repository.collectNewWorks(
        actressId: actressId,
        baselineCodes: const [],
        batchId: batch.id,
      );

      final coordinator = ScrapeJobCoordinator(db: db);
      controller = NewWorkTrackingController(
        db: db,
        coordinator: coordinator,
        repository: repository,
      );
      addTearDown(controller.dispose);
      await controller.initialize();
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.fromPalette(AppPalettes.light),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('zh', 'TW'),
        home: NewWorkInboxView(db: db, controller: controller),
      ),
    );
    await _settleReal(tester);

    expect(find.text('新作 1 部'), findsOneWidget);
    expect(find.text('NEW-001'), findsOneWidget);
    expect(find.text('新作標題'), findsOneWidget);
    expect(find.textContaining('涼森れむ · 2026-12-20'), findsOneWidget);
    expect(find.text('跳過的女優'), findsOneWidget);
    expect(find.text('需要來源驗證'), findsOneWidget);
    expect(find.textContaining('輕量檢查可能漏掉'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Mark seen removes the seen action but keeps the row.
    await tester.tap(find.byIcon(Icons.done));
    await _settleReal(tester);
    expect(find.byIcon(Icons.done), findsNothing);
    expect(find.text('NEW-001'), findsOneWidget);
    expect(controller.unseenCount, 0);

    // Dismiss removes the row and persists the ignore.
    await tester.tap(find.byIcon(Icons.block_outlined));
    await _settleReal(tester);
    expect(find.text('NEW-001'), findsNothing);
    expect(find.text('目前沒有新作'), findsOneWidget);
    final known = await tester.runAsync(
      () => repository.knownCodeKeys(actressId),
    );
    expect(known, contains('NEW-001'));
    expect(tester.takeException(), isNull);
  });
}
