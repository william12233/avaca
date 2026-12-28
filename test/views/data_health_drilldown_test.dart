import 'dart:io';

import 'package:avaca/core/app_motion.dart';
import 'package:avaca/core/database.dart';
import 'package:avaca/l10n/app_localizations.dart';
import 'package:avaca/models/data_health.dart';
import 'package:avaca/models/scrape_job.dart';
import 'package:avaca/models/scrape_source_settings.dart';
import 'package:avaca/models/work.dart';
import 'package:avaca/models/work_scrape_options.dart';
import 'package:avaca/services/scrape_job_coordinator.dart';
import 'package:avaca/views/data_health_issue_list_view.dart';
import 'package:avaca/views/data_health_view.dart';
import 'package:avaca/views/scrape_jobs_view.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _settleReal(WidgetTester tester) async {
  for (var i = 0; i < 40; i++) {
    if (i >= 4 && find.byType(CircularProgressIndicator).evaluate().isEmpty) {
      break;
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 250)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Widget _app(Widget home, {ThemeMode mode = ThemeMode.light}) {
  return MaterialApp(
    locale: const Locale('zh', 'TW'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    themeMode: mode,
    theme: ThemeData(pageTransitionsTheme: AppMotion.instantPageTransitions),
    darkTheme: ThemeData.dark(),
    home: home,
  );
}

void main() {
  sqfliteFfiInit();

  testWidgets('health tile drills to issue list, detail, and refreshes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    late Directory directory;
    late AppDatabase database;
    late int actressId;
    await tester.runAsync(() async {
      directory = await Directory.systemTemp.createTemp('avaca_health_ui_');
      database = AppDatabase.forTesting(
        baseDir: directory.path,
        databaseFactory: databaseFactoryFfi,
      );
      await database.init();
      await database.addActress(name: '健康女優');
      actressId =
          (await (await database.database).query('actresses')).single['id']
              as int;
      await database.upsertActressWork(
        actressId: actressId,
        work: const Work(code: 'HEALTH-001', title: '缺欄位作品'),
      );
    });
    addTearDown(() async {
      await database.close();
      if (directory.existsSync()) await directory.delete(recursive: true);
    });

    await tester.pumpWidget(_app(DataHealthView(db: database)));
    await _settleReal(tester);

    final metadataTile = find.byKey(
      const ValueKey('data-health-issue-tile-metadata'),
    );
    for (var i = 0; i < 4 && metadataTile.evaluate().isEmpty; i++) {
      await tester.drag(find.byType(ListView).first, const Offset(0, -300));
      await tester.pump();
    }
    expect(metadataTile, findsOneWidget);
    expect(
      find.descendant(of: metadataTile, matching: find.text('1')),
      findsOneWidget,
    );
    await tester.tap(metadataTile);
    await _settleReal(tester);

    expect(find.textContaining('HEALTH-001'), findsOneWidget);
    expect(find.textContaining('缺少：發行日期'), findsOneWidget);
    expect(find.textContaining('健康女優'), findsOneWidget);

    await tester.tap(find.textContaining('HEALTH-001'));
    await _settleReal(tester);
    // Work detail page (storage action only exists there).
    expect(find.byKey(const Key('work-storage-action')), findsOneWidget);
    expect(find.text('HEALTH-001'), findsWidgets);

    // A new issue appears while in detail; returning refreshes the list.
    await tester.runAsync(() async {
      await database.upsertActressWork(
        actressId: actressId,
        work: const Work(code: 'HEALTH-002', title: '第二部缺欄位'),
      );
    });
    await tester.binding.handlePopRoute();
    await tester.pump();
    await _settleReal(tester);
    expect(find.textContaining('HEALTH-001'), findsOneWidget);
    expect(find.textContaining('HEALTH-002'), findsOneWidget);

    // Returning to the health page refreshes its counts too.
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(seconds: 2));
    await _settleReal(tester);
    for (var i = 0; i < 4 && metadataTile.evaluate().isEmpty; i++) {
      await tester.drag(find.byType(ListView).first, const Offset(0, -300));
      await tester.pump();
    }
    expect(
      find.descendant(of: metadataTile, matching: find.text('2')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('jobs long press shows bottom delete bar and deletes job only', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    late Directory directory;
    late AppDatabase database;
    late ScrapeJobCoordinator coordinator;
    await tester.runAsync(() async {
      directory = await Directory.systemTemp.createTemp('avaca_jobs_ui_');
      database = AppDatabase.forTesting(
        baseDir: directory.path,
        databaseFactory: databaseFactoryFfi,
      );
      await database.init();
      await database.setSetting(
        'scrape_rules_last_checked_at',
        DateTime.now().toUtc().toIso8601String(),
      );
      await database.addActress(name: '刪除測試女優');
      final actressId =
          (await (await database.database).query('actresses')).single['id']
              as int;
      await database.upsertActressWork(
        actressId: actressId,
        work: const Work(code: 'KEEP-001', title: '保留作品'),
      );
      final sqlite = await database.database;
      await sqlite.insert('scrape_jobs', {
        'id': 'done-job',
        'actress_id': actressId,
        'actress_name_snapshot': '刪除測試女優',
        'state': 'succeeded',
        'phase': 'completed',
        'options_snapshot': '{}',
        'source_settings_snapshot': '{}',
        'rules_version_snapshot': 'builtin-1',
        'rules_snapshot': '{}',
        'created_at': DateTime.now().toUtc().toIso8601String(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
      await sqlite.insert('scrape_job_items', {
        'job_id': 'done-job',
        'canonical_code': 'KEEP-001',
        'state': 'succeeded',
        'stage': 'completed',
        'created_at': DateTime.now().toUtc().toIso8601String(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
      coordinator = _DeleteOnlyCoordinator(db: database);
    });
    addTearDown(() async {
      coordinator.dispose();
      await database.close();
      if (directory.existsSync()) await directory.delete(recursive: true);
    });

    await tester.pumpWidget(
      _app(ScrapeJobsView(db: database, coordinator: coordinator)),
    );
    await _settleReal(tester);
    expect(find.text('刪除測試女優'), findsOneWidget);
    expect(find.byKey(const Key('scrape-jobs-selection-bar')), findsNothing);

    // Right-click also enters selection with the bottom bar.
    await tester.tap(find.text('刪除測試女優'), buttons: kSecondaryMouseButton);
    await tester.pump();
    expect(find.byKey(const Key('scrape-jobs-selection-bar')), findsOneWidget);
    expect(find.byKey(const Key('scrape-jobs-delete-bar')), findsOneWidget);
    await tester.tap(find.byKey(const Key('scrape-jobs-selection-cancel')));
    await tester.pump();
    expect(find.byKey(const Key('scrape-jobs-selection-bar')), findsNothing);

    await tester.longPress(find.text('刪除測試女優'));
    await tester.pump();
    expect(find.byKey(const Key('scrape-jobs-selection-bar')), findsOneWidget);
    expect(find.text('已選取 1 項'), findsWidgets);

    await tester.tap(find.byKey(const Key('scrape-jobs-delete-bar')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('刪除選取的刮削工作？'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, '刪除'),
      ),
    );
    await _settleReal(tester);

    expect(find.text('刪除測試女優'), findsNothing);
    expect(find.text('目前沒有刮削工作。'), findsOneWidget);
    await tester.runAsync(() async {
      final sqlite = await database.database;
      expect(await sqlite.query('scrape_jobs'), isEmpty);
      expect(await sqlite.query('scrape_job_items'), isEmpty);
      // The collected work itself is untouched.
      expect(await database.getCollectedWork('KEEP-001'), isNotNull);
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets('active job delete is blocked from the bottom bar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    late Directory directory;
    late AppDatabase database;
    late ScrapeJobCoordinator coordinator;
    await tester.runAsync(() async {
      directory = await Directory.systemTemp.createTemp('avaca_jobs_active_');
      database = AppDatabase.forTesting(
        baseDir: directory.path,
        databaseFactory: databaseFactoryFfi,
      );
      await database.init();
      await database.addActress(name: '進行中女優');
      final actressId =
          (await (await database.database).query('actresses')).single['id']
              as int;
      await (await database.database).insert('scrape_jobs', {
        'id': 'active-job',
        'actress_id': actressId,
        'actress_name_snapshot': '進行中女優',
        'state': 'running',
        'phase': 'fetching_details',
        'options_snapshot': '{}',
        'source_settings_snapshot': '{}',
        'rules_version_snapshot': 'builtin-1',
        'rules_snapshot': '{}',
        'created_at': DateTime.now().toUtc().toIso8601String(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
      coordinator = ScrapeJobCoordinator(db: database);
    });
    addTearDown(() async {
      coordinator.dispose();
      await database.close();
      if (directory.existsSync()) await directory.delete(recursive: true);
    });

    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh', 'TW'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          themeMode: mode,
          darkTheme: ThemeData.dark(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.6)),
            child: child!,
          ),
          home: ScrapeJobsView(db: database, coordinator: coordinator),
        ),
      );
      await _settleReal(tester);
      await tester.longPress(find.text('進行中女優'));
      await tester.pump();
      expect(
        find.byKey(const Key('scrape-jobs-selection-bar')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const Key('scrape-jobs-selection-cancel')));
      await tester.pump();
    }

    await tester.longPress(find.text('進行中女優'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('scrape-jobs-delete-bar')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('進行中的刮削工作不能刪除'), findsOneWidget);
    await tester.runAsync(() async {
      expect(
        await (await database.database).query('scrape_jobs'),
        hasLength(1),
      );
    });
  });

  testWidgets('fill-missing queues linked works and skips unlinked', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    late Directory directory;
    late AppDatabase database;
    late _EnqueueCoordinator coordinator;
    await tester.runAsync(() async {
      directory = await Directory.systemTemp.createTemp('avaca_health_fill_');
      database = AppDatabase.forTesting(
        baseDir: directory.path,
        databaseFactory: databaseFactoryFfi,
      );
      await database.init();
      await database.addActress(name: '補抓女優');
      final sqlite = await database.database;
      final actressId = (await sqlite.query('actresses')).single['id'] as int;
      await sqlite.update(
        'actresses',
        {'main_type': '有碼'},
        where: 'id = ?',
        whereArgs: [actressId],
      );
      await database.upsertActressWork(
        actressId: actressId,
        work: const Work(code: 'FILL-001', title: '待補抓'),
      );
      await sqlite.insert('works', {
        'code': 'ORPHAN-002',
        'title': '未連結作品',
        'is_stored': 0,
      });
      coordinator = _EnqueueCoordinator(db: database);
    });
    addTearDown(() async {
      coordinator.dispose();
      await database.close();
      if (directory.existsSync()) await directory.delete(recursive: true);
    });

    await tester.pumpWidget(
      _app(
        DataHealthIssueListView(
          db: database,
          kind: DataHealthIssueKind.metadata,
          title: '缺少作品欄位',
          coordinator: coordinator,
        ),
      ),
    );
    await _settleReal(tester);
    expect(find.textContaining('FILL-001'), findsOneWidget);
    expect(find.textContaining('ORPHAN-002'), findsOneWidget);

    await tester.tap(find.byKey(const Key('data-health-fill-missing')));
    await _settleReal(tester);

    expect(coordinator.enqueuedCodes, [
      ['FILL-001'],
    ]);
    expect(find.textContaining('已排入補抓 1 部作品'), findsOneWidget);
    expect(find.textContaining('1 部未連結女優，已略過'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });
}

/// Deletes through the real repository without coordinator
/// initialization (rules refresh timers) in the widget test.
class _DeleteOnlyCoordinator extends ScrapeJobCoordinator {
  _DeleteOnlyCoordinator({required super.db});

  @override
  Future<void> deleteJobs(Iterable<String> ids) async {
    await repository.deleteTerminalJobs(ids);
    notifyListeners();
  }
}

class _EnqueueCoordinator extends ScrapeJobCoordinator {
  _EnqueueCoordinator({required super.db});

  final List<List<String>> enqueuedCodes = [];

  @override
  Future<ScrapeJob> enqueue({
    required int actressId,
    required String actressName,
    required WorkScrapeOptions options,
    required ScrapeSourceSettings sourceSettings,
    List<String> retryTargetCodes = const [],
    String catalogScopeSuffix = '',
  }) async {
    enqueuedCodes.add(List.of(retryTargetCodes));
    return ScrapeJob(
      id: 'fill-job',
      actressId: actressId,
      actressNameSnapshot: actressName,
      state: ScrapeJobState.queued,
      phase: ScrapeJobPhase.queued,
      optionsSnapshot: '{}',
      sourceSettingsSnapshot: '{}',
      rulesVersionSnapshot: 'test',
      rulesSnapshot: '{}',
    );
  }
}
