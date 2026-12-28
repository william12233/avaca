import 'dart:async';

import 'package:avaca/components/javbus_verification_dialog.dart';
import 'package:avaca/core/app_motion.dart';
import 'package:avaca/core/database.dart';
import 'package:avaca/core/shapes.dart';
import 'package:avaca/l10n/app_localizations.dart';
import 'package:avaca/models/scrape_job.dart';
import 'package:avaca/services/javbus/javbus_verification.dart';
import 'package:avaca/services/scrape_job_coordinator.dart';
import 'package:avaca/services/scrape_job_repository.dart';
import 'package:avaca/views/scrape_job_detail_view.dart';
import 'package:avaca/views/scrape_jobs_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'shows partial diagnostic and keeps a large checkpoint list scrollable',
    (tester) async {
      final db = AppDatabase();
      final job = ScrapeJob(
        id: 'ui-test-job',
        actressId: 1,
        actressNameSnapshot: '測試女優',
        state: ScrapeJobState.partial,
        phase: ScrapeJobPhase.completed,
        optionsSnapshot: '{"categoryWhitelist":["multi"]}',
        sourceSettingsSnapshot: '{}',
        rulesVersionSnapshot: 'builtin-1',
        rulesSnapshot: '{}',
        discoveredCount: 179,
        rawDiscoveredCount: 251,
        duplicateCount: 67,
        detailCompletedCount: 179,
        detailTotalCount: 179,
        processedCount: 31,
        savedCount: 30,
        reviewCount: 3,
        failedCount: 1,
        supplementalEvidenceCompletedCount: 42,
        supplementalEvidenceTotalCount: 69,
        lastError: '來源 javbus：partial\n作品 BAD-001：detailsUnavailable',
      );
      final now = DateTime.now().toUtc();
      final items = List<ScrapeJobItem>.generate(31, (index) {
        final failed = index == 30;
        final review = index == 29;
        return ScrapeJobItem(
          id: index + 1,
          jobId: job.id,
          canonicalCode: failed
              ? 'BAD-001'
              : review
              ? 'REVIEW-030'
              : 'OK-${index + 1}',
          state: failed
              ? ScrapeJobItemState.failed
              : review
              ? ScrapeJobItemState.review
              : ScrapeJobItemState.succeeded,
          stage: ScrapeJobPhase.completed,
          lastError: failed
              ? 'detailsUnavailable'
              : review
              ? 'category_reuse_suspected · 已檢查來源：JavBus、AV-Wiki'
              : null,
          createdAt: now,
          updatedAt: now,
        );
      });

      final repository = _FakeScrapeJobRepository(
        db: db,
        job: job,
        items: items,
      );
      final coordinator = ScrapeJobCoordinator(db: db, repository: repository);
      addTearDown(coordinator.dispose);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh', 'TW'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ScrapeJobDetailView(
            db: db,
            coordinator: coordinator,
            jobId: job.id,
          ),
        ),
      );
      await tester.pump();
      for (var index = 0; index < 12; index++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(find.byKey(const Key('scrape-job-diagnostic')), findsOneWidget);
      expect(find.textContaining('BAD-001'), findsWidgets);
      expect(find.textContaining('候選作品 179'), findsOneWidget);
      expect(find.textContaining('補充證據 42/69'), findsOneWidget);
      expect(find.textContaining('待檢視 3'), findsOneWidget);
      expect(find.text('重新判定待檢視'), findsOneWidget);
      expect(find.textContaining('取得 251'), findsNothing);
      expect(find.byKey(const Key('scrape-job-items-list')), findsOneWidget);
      final viewport = tester.getSize(
        find.byKey(const Key('scrape-job-items-viewport')),
      );
      expect(viewport.height, lessThanOrEqualTo(480));
      final filterChips = find.descendant(
        of: find.byKey(const Key('scrape-job-item-filters')),
        matching: find.byType(ChoiceChip),
      );
      expect(
        tester
            .widgetList<ChoiceChip>(filterChips)
            .map((chip) => chip.showCheckmark),
        everyElement(false),
      );
      final reviewFilter = find.byKey(
        const ValueKey('scrape-job-item-filter-review'),
      );
      await tester.tap(reviewFilter);
      await tester.pump();
      expect(tester.widget<ChoiceChip>(reviewFilter).selected, isTrue);
      expect(find.text('REVIEW-030'), findsOneWidget);
      expect(find.textContaining('疑似重用舊作內容'), findsOneWidget);
      expect(find.textContaining('已檢查來源：JavBus'), findsOneWidget);
      expect(find.text('OK-1'), findsNothing);
      await tester.tap(
        find.byKey(const ValueKey('scrape-job-item-filter-all')),
      );
    },
  );

  testWidgets('detail view ignores an out-of-order stale read', (tester) async {
    final db = AppDatabase();
    final staleRead = Completer<ScrapeJob?>();
    final oldJob = _job(id: 'old-job', name: '舊女優');
    final currentJob = _job(id: 'current-job', name: '新女優');
    final repository = _FakeScrapeJobRepository(
      db: db,
      job: currentJob,
      getResponses: [staleRead.future, Future.value(currentJob)],
    );
    final coordinator = ScrapeJobCoordinator(db: db, repository: repository);
    addTearDown(coordinator.dispose);

    await tester.pumpWidget(
      _testApp(
        ScrapeJobDetailView(
          db: db,
          coordinator: coordinator,
          jobId: currentJob.id,
        ),
      ),
    );
    await tester.pump();
    coordinator.notifyListeners();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('新女優'), findsOneWidget);
    staleRead.complete(oldJob);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('新女優'), findsOneWidget);
    expect(find.text('舊女優'), findsNothing);
  });

  testWidgets('installs a user-visible JavBus verification handler', (
    tester,
  ) async {
    final db = AppDatabase();
    final job = _job(id: 'verification-job', name: '驗證女優');
    final repository = _FakeScrapeJobRepository(db: db, job: job);
    final coordinator = ScrapeJobCoordinator(db: db, repository: repository);
    addTearDown(coordinator.dispose);

    await tester.pumpWidget(
      _testApp(
        ScrapeJobDetailView(db: db, coordinator: coordinator, jobId: job.id),
      ),
    );
    await tester.pump();

    final challenge = JavBusVerificationChallenge(
      submitUri: Uri.parse('https://www.javbus.com/verify'),
      hiddenFields: const {},
      submitFields: const {'submit': 'question'},
      questions: [
        JavBusVerificationQuestion(
          name: 'answer',
          prompt: 'Do you agree?',
          options: [
            JavBusVerificationOption(value: 'yes', label: 'Yes'),
            JavBusVerificationOption(value: 'no', label: 'No'),
          ],
        ),
      ],
    );

    final handler = coordinator.verificationHandler;
    expect(handler, isNotNull);
    final pending = handler!(challenge);
    await tester.pump();
    expect(find.byType(JavBusVerificationDialog), findsOneWidget);

    await tester.tap(find.text('Yes'));
    await tester.pump();
    await tester.tap(find.text('送出驗證'));
    await tester.pumpAndSettle();

    expect(await pending, {'answer': 'yes'});
  });

  testWidgets('shows a localized notification when a job action fails', (
    tester,
  ) async {
    final db = AppDatabase();
    final job = _job(id: 'running-job', name: '測試女優');
    final repository = _FakeScrapeJobRepository(db: db, job: job);
    final coordinator = _FailingPauseCoordinator(
      db: db,
      repository: repository,
    );
    addTearDown(coordinator.dispose);

    await tester.pumpWidget(
      _testApp(
        ScrapeJobDetailView(db: db, coordinator: coordinator, jobId: job.id),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('暫停'));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(SnackBar),
        matching: find.text('刮削工作操作失敗，請再試一次'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Internal pause error'), findsNothing);
    expect(
      tester
          .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, '暫停'))
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('jobs view ignores an out-of-order stale read', (tester) async {
    final db = AppDatabase();
    final staleRead = Completer<List<ScrapeJob>>();
    final oldJob = _job(id: 'old-job', name: '舊女優');
    final currentJob = _job(id: 'current-job', name: '新女優');
    final repository = _FakeScrapeJobRepository(
      db: db,
      job: currentJob,
      listResponses: [
        staleRead.future,
        Future.value([currentJob]),
      ],
    );
    final coordinator = ScrapeJobCoordinator(db: db, repository: repository);
    addTearDown(coordinator.dispose);

    await tester.pumpWidget(
      _testApp(ScrapeJobsView(db: db, coordinator: coordinator)),
    );
    await tester.pump();
    coordinator.notifyListeners();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('新女優'), findsOneWidget);
    staleRead.complete([oldJob]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('新女優'), findsOneWidget);
    expect(find.text('舊女優'), findsNothing);
  });

  testWidgets('long press selects a job and exposes the delete action', (
    tester,
  ) async {
    final db = AppDatabase();
    final job = _job(
      id: 'terminal-job',
      name: '可刪除女優',
      state: ScrapeJobState.succeeded,
    );
    final repository = _FakeScrapeJobRepository(db: db, job: job);
    final coordinator = ScrapeJobCoordinator(db: db, repository: repository);
    addTearDown(coordinator.dispose);

    await tester.pumpWidget(
      _testApp(ScrapeJobsView(db: db, coordinator: coordinator)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await tester.longPress(find.text('可刪除女優'));
    await tester.pump();

    expect(find.text('已選取 1 項'), findsWidgets);
    expect(find.byKey(const Key('scrape-jobs-selection-bar')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('scrape-jobs-delete-selected')),
      findsOneWidget,
    );
    final card = tester.widget<Card>(
      find.ancestor(of: find.text('可刪除女優'), matching: find.byType(Card)),
    );
    final shape = card.shape! as RoundedRectangleBorder;
    expect(card.clipBehavior, Clip.antiAlias);
    expect(
      shape.borderRadius,
      BorderRadius.circular(AppShapeTokens.expandedCardRadius),
    );
    expect(shape.side.width, 2);
    expect(
      shape.side.color,
      Theme.of(tester.element(find.byType(Card))).colorScheme.primary,
    );
    final tile = tester.widget<ListTile>(
      find.ancestor(of: find.text('可刪除女優'), matching: find.byType(ListTile)),
    );
    expect(tile.selected, isFalse);
    expect(tile.selectedTileColor, isNull);

    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('可刪除女優'), findsOneWidget);
    expect(find.text('已選取 1 項'), findsNothing);

    await tester.longPress(find.text('可刪除女優'));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pump();
    expect(find.text('可刪除女優'), findsOneWidget);
    expect(find.text('已選取 1 項'), findsNothing);
  });

  testWidgets('review item tap opens saved work detail and keeps filter', (
    tester,
  ) async {
    final db = _ItemWorkDatabase();
    final job = _job(id: 'review-job', name: '待檢視女優');
    final now = DateTime.now().toUtc();
    final items = [
      ScrapeJobItem(
        id: 1,
        jobId: job.id,
        canonicalCode: 'REVIEW-001',
        state: ScrapeJobItemState.review,
        stage: ScrapeJobPhase.completed,
        createdAt: now,
        updatedAt: now,
      ),
      ScrapeJobItem(
        id: 2,
        jobId: job.id,
        canonicalCode: 'UNSAVED-002',
        state: ScrapeJobItemState.review,
        stage: ScrapeJobPhase.completed,
        createdAt: now,
        updatedAt: now,
      ),
    ];
    final repository = _FakeScrapeJobRepository(db: db, job: job, items: items);
    final coordinator = ScrapeJobCoordinator(db: db, repository: repository);
    addTearDown(coordinator.dispose);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh', 'TW'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: ThemeData(
          pageTransitionsTheme: AppMotion.instantPageTransitions,
        ),
        home: ScrapeJobDetailView(
          db: db,
          coordinator: coordinator,
          jobId: job.id,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final reviewFilter = find.byKey(
      const ValueKey('scrape-job-item-filter-review'),
    );
    await tester.tap(reviewFilter);
    await tester.pumpAndSettle();
    expect(find.text('REVIEW-001'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('scrape-job-item-REVIEW-001')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('work-storage-action')), findsOneWidget);
    expect(find.text('REVIEW-001'), findsWidgets);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    // Filter chip selection and the filtered list survive the round trip.
    expect(tester.widget<ChoiceChip>(reviewFilter).selected, isTrue);
    expect(find.text('REVIEW-001'), findsOneWidget);
    expect(find.text('UNSAVED-002'), findsOneWidget);

    // A candidate that was never saved shows a plain message, no detail.
    await tester.tap(find.byKey(const ValueKey('scrape-job-item-UNSAVED-002')));
    await tester.pumpAndSettle();
    expect(find.text('這部作品尚未儲存，無法查看詳情'), findsOneWidget);
    expect(find.byKey(const Key('work-storage-action')), findsNothing);
    await tester.pump(const Duration(seconds: 5));
  });
}

Widget _testApp(Widget child) {
  return MaterialApp(
    locale: const Locale('zh', 'TW'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
  );
}

ScrapeJob _job({
  required String id,
  required String name,
  ScrapeJobState state = ScrapeJobState.running,
}) {
  return ScrapeJob(
    id: id,
    actressId: 1,
    actressNameSnapshot: name,
    state: state,
    phase: switch (state) {
      ScrapeJobState.succeeded ||
      ScrapeJobState.partial ||
      ScrapeJobState.failed ||
      ScrapeJobState.cancelled => ScrapeJobPhase.completed,
      _ => ScrapeJobPhase.savingWorks,
    },
    optionsSnapshot: '{}',
    sourceSettingsSnapshot: '{}',
    rulesVersionSnapshot: 'builtin-1',
    rulesSnapshot: '{}',
  );
}

class _FakeScrapeJobRepository extends ScrapeJobRepository {
  _FakeScrapeJobRepository({
    required super.db,
    required this.job,
    this.items = const [],
    List<Future<ScrapeJob?>> getResponses = const [],
    List<Future<List<ScrapeJob>>> listResponses = const [],
  }) : getResponses = List<Future<ScrapeJob?>>.of(getResponses),
       listResponses = List<Future<List<ScrapeJob>>>.of(listResponses);

  final ScrapeJob job;
  final List<ScrapeJobItem> items;
  final List<Future<ScrapeJob?>> getResponses;
  final List<Future<List<ScrapeJob>>> listResponses;

  @override
  Future<ScrapeJob?> get(String id) async {
    if (getResponses.isNotEmpty) return getResponses.removeAt(0);
    return id == job.id ? job : null;
  }

  @override
  Future<List<ScrapeJob>> list({int? actressId, int limit = 100}) async {
    if (listResponses.isNotEmpty) return listResponses.removeAt(0);
    return [job];
  }

  @override
  Future<List<ScrapeJobItem>> listItems(String jobId) async =>
      jobId == job.id ? items : const [];

  @override
  Future<List<ScrapeJobEvent>> listEvents(
    String jobId, {
    int limit = 200,
  }) async => const [];

  @override
  Future<List<ScrapeJobSourceProgress>> listSourceProgress(
    String jobId,
  ) async => const [];
}

class _FailingPauseCoordinator extends ScrapeJobCoordinator {
  _FailingPauseCoordinator({required super.db, required super.repository});

  @override
  Future<void> pause(String jobId) async {
    throw StateError('Internal pause error');
  }
}

class _ItemWorkDatabase extends AppDatabase {
  @override
  Future<Map<String, Object?>?> getCollectedWork(String code) async =>
      code == 'REVIEW-001' ? {'id': 9, 'code': code} : null;

  @override
  Future<Map<String, Object?>?> getWorkById(
    int workId, {
    int? currentActressId,
  }) async {
    return {
      'id': workId,
      'code': 'REVIEW-001',
      'title': '待檢視作品',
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
      'performers': const [],
    };
  }
}
