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

  testWidgets(
    'long press multi-selects checkpoint items and deletes only records',
    (tester) async {
      final db = AppDatabase();
      final job = _job(
        id: 'item-delete-job',
        name: '刪除女優',
        state: ScrapeJobState.succeeded,
        discoveredCount: 3,
        processedCount: 3,
        savedCount: 2,
        reviewCount: 1,
        excludedCount: 1,
      );
      final repository = _FakeScrapeJobRepository(
        db: db,
        job: job,
        items: [
          _item(job.id, 1, 'KEEP-001', ScrapeJobItemState.succeeded),
          _item(job.id, 2, 'REVIEW-001', ScrapeJobItemState.review),
          _item(job.id, 3, 'EXCL-001', ScrapeJobItemState.excluded),
        ],
      );
      final coordinator = _ItemDeleteCoordinator(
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
      expect(find.textContaining('待檢視 1'), findsWidgets);

      // Long press enters selection; back clears it without deleting.
      await tester.longPress(
        find.byKey(const ValueKey('scrape-job-item-REVIEW-001')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('scrape-job-items-selection-bar')),
        findsOneWidget,
      );
      expect(find.text('已選取 1 項'), findsWidgets);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('scrape-job-items-selection-bar')),
        findsNothing,
      );
      expect(find.text('REVIEW-001'), findsOneWidget);

      // Select review + excluded; selection survives filter switches.
      await tester.longPress(
        find.byKey(const ValueKey('scrape-job-item-REVIEW-001')),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('scrape-job-item-EXCL-001')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('scrape-job-item-EXCL-001')));
      await tester.pumpAndSettle();
      expect(find.text('已選取 2 項'), findsWidgets);
      await tester.tap(
        find.byKey(const ValueKey('scrape-job-item-filter-review')),
      );
      await tester.pumpAndSettle();
      expect(find.text('已選取 2 項'), findsWidgets);
      expect(find.text('EXCL-001'), findsNothing);
      await tester.tap(
        find.byKey(const ValueKey('scrape-job-item-filter-all')),
      );
      await tester.pumpAndSettle();

      // Confirmation cancel keeps everything.
      await tester.tap(find.byKey(const Key('scrape-job-items-delete-bar')));
      await tester.pumpAndSettle();
      expect(find.textContaining('不會刪除已收藏的作品'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.widgetWithText(TextButton, '取消'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('REVIEW-001'), findsOneWidget);
      expect(find.text('EXCL-001'), findsOneWidget);

      // Confirm deletes the two records; counts refresh.
      await tester.tap(find.byKey(const Key('scrape-job-items-delete-bar')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.widgetWithText(FilledButton, '刪除'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('REVIEW-001'), findsNothing);
      expect(find.text('EXCL-001'), findsNothing);
      expect(find.text('KEEP-001'), findsOneWidget);
      expect(find.textContaining('已處理 1/1'), findsOneWidget);
      expect(find.textContaining('待檢視 0'), findsWidgets);
      expect(find.textContaining('排除 0'), findsWidgets);
      expect(
        find.byKey(const Key('scrape-job-items-selection-bar')),
        findsNothing,
      );
      await tester.pump(const Duration(seconds: 5));
    },
  );

  testWidgets('running job blocks checkpoint item deletion', (tester) async {
    final db = AppDatabase();
    final job = _job(
      id: 'running-item-job',
      name: '進行中女優',
      discoveredCount: 1,
      processedCount: 0,
    );
    final repository = _FakeScrapeJobRepository(
      db: db,
      job: job,
      items: [_item(job.id, 1, 'RUN-001', ScrapeJobItemState.review)],
    );
    final coordinator = _ItemDeleteCoordinator(db: db, repository: repository);
    addTearDown(coordinator.dispose);

    await tester.pumpWidget(
      _testApp(
        ScrapeJobDetailView(db: db, coordinator: coordinator, jobId: job.id),
      ),
    );
    await tester.pumpAndSettle();
    await tester.longPress(
      find.byKey(const ValueKey('scrape-job-item-RUN-001')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('scrape-job-items-delete-bar')));
    await tester.pumpAndSettle();
    expect(find.textContaining('工作還在進行中'), findsOneWidget);
    expect(find.text('RUN-001'), findsOneWidget);
    expect(repository.items, hasLength(1));
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('item selection bar fits 320dp large text in both themes', (
    tester,
  ) async {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      final db = AppDatabase();
      final job = _job(
        id: 'narrow-job-${brightness.name}',
        name: '窄版女優',
        state: ScrapeJobState.succeeded,
        discoveredCount: 1,
        processedCount: 1,
        savedCount: 1,
        reviewCount: 1,
      );
      final repository = _FakeScrapeJobRepository(
        db: db,
        job: job,
        items: [_item(job.id, 1, 'NARROW-001', ScrapeJobItemState.review)],
      );
      final coordinator = _ItemDeleteCoordinator(
        db: db,
        repository: repository,
      );
      addTearDown(coordinator.dispose);
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh', 'TW'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: ThemeData(brightness: brightness),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.6)),
            child: child!,
          ),
          home: ScrapeJobDetailView(
            db: db,
            coordinator: coordinator,
            jobId: job.id,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.longPress(
        find.byKey(const ValueKey('scrape-job-item-NARROW-001')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('scrape-job-items-selection-bar')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    }
  });
  testWidgets(
    'long-press bar retains review items, mixed selection untouched others',
    (tester) async {
      final db = AppDatabase();
      final job = _job(
        id: 'item-retain-job',
        name: '保留女優',
        state: ScrapeJobState.succeeded,
        discoveredCount: 4,
        processedCount: 4,
        savedCount: 3,
        reviewCount: 2,
        excludedCount: 1,
      );
      final repository = _FakeScrapeJobRepository(
        db: db,
        job: job,
        items: [
          _item(job.id, 1, 'KEEP-001', ScrapeJobItemState.succeeded),
          _item(job.id, 2, 'REVIEW-001', ScrapeJobItemState.review),
          _item(job.id, 3, 'REVIEW-002', ScrapeJobItemState.review),
          _item(job.id, 4, 'EXCL-001', ScrapeJobItemState.excluded),
        ],
      );
      final coordinator = _ItemDeleteCoordinator(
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

      // Select both review items plus the excluded one.
      await tester.longPress(
        find.byKey(const ValueKey('scrape-job-item-REVIEW-001')),
      );
      await tester.pumpAndSettle();
      for (final code in ['REVIEW-002', 'EXCL-001']) {
        await tester.ensureVisible(
          find.byKey(ValueKey('scrape-job-item-$code')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey('scrape-job-item-$code')));
        await tester.pumpAndSettle();
      }
      expect(find.text('已選取 3 項'), findsWidgets);
      final retainButton = find.byKey(const Key('scrape-job-items-retain-bar'));
      expect(retainButton, findsOneWidget);
      expect(
        find.byKey(const Key('scrape-job-items-delete-bar')),
        findsOneWidget,
      );
      expect(tester.widget<FilledButton>(retainButton).onPressed, isNotNull);

      await tester.tap(retainButton);
      await tester.pumpAndSettle();
      expect(find.text('已將 2 部待檢視作品放入保留。'), findsOneWidget);
      // Summary card may have scrolled off; bring it back.
      await tester.drag(find.byType(ListView).first, const Offset(0, 800));
      await tester.pumpAndSettle();
      expect(find.textContaining('待檢視 0'), findsWidgets);
      expect(find.textContaining('保留 3'), findsWidgets);
      // Excluded item stays selected and unchanged; review items now keep.
      expect(find.text('已選取 1 項'), findsWidgets);
      expect(
        repository.items
            .where((item) => item.state == ScrapeJobItemState.succeeded)
            .length,
        3,
      );
      expect(
        repository.items
            .singleWhere((item) => item.canonicalCode == 'EXCL-001')
            .state,
        ScrapeJobItemState.excluded,
      );
      // No review item selected now: retain disabled.
      expect(tester.widget<FilledButton>(retainButton).onPressed, isNull);
      await tester.pump(const Duration(seconds: 5));
    },
  );

  testWidgets('retain disabled with no review selected, running job blocked', (
    tester,
  ) async {
    final db = AppDatabase();
    final job = _job(
      id: 'retain-running-job',
      name: '進行中保留',
      discoveredCount: 2,
      processedCount: 1,
      savedCount: 1,
      reviewCount: 1,
    );
    final repository = _FakeScrapeJobRepository(
      db: db,
      job: job,
      items: [
        _item(job.id, 1, 'KEEP-001', ScrapeJobItemState.succeeded),
        _item(job.id, 2, 'REVIEW-001', ScrapeJobItemState.review),
      ],
    );
    final coordinator = _ItemDeleteCoordinator(db: db, repository: repository);
    addTearDown(coordinator.dispose);
    await tester.pumpWidget(
      _testApp(
        ScrapeJobDetailView(db: db, coordinator: coordinator, jobId: job.id),
      ),
    );
    await tester.pumpAndSettle();
    await tester.longPress(
      find.byKey(const ValueKey('scrape-job-item-KEEP-001')),
    );
    await tester.pumpAndSettle();
    final retainButton = find.byKey(const Key('scrape-job-items-retain-bar'));
    expect(tester.widget<FilledButton>(retainButton).onPressed, isNull);

    await tester.tap(find.byKey(const ValueKey('scrape-job-item-REVIEW-001')));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(retainButton).onPressed, isNotNull);
    await tester.tap(retainButton);
    await tester.pumpAndSettle();
    expect(find.textContaining('工作還在進行中'), findsOneWidget);
    expect(repository.items[1].state, ScrapeJobItemState.review);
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
  int discoveredCount = 0,
  int processedCount = 0,
  int savedCount = 0,
  int reviewCount = 0,
  int excludedCount = 0,
  int failedCount = 0,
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
    discoveredCount: discoveredCount,
    detailCompletedCount: discoveredCount,
    detailTotalCount: discoveredCount,
    processedCount: processedCount,
    savedCount: savedCount,
    reviewCount: reviewCount,
    excludedCount: excludedCount,
    failedCount: failedCount,
  );
}

ScrapeJobItem _item(
  String jobId,
  int id,
  String code,
  ScrapeJobItemState state,
) {
  final now = DateTime.now().toUtc();
  return ScrapeJobItem(
    id: id,
    jobId: jobId,
    canonicalCode: code,
    state: state,
    stage: ScrapeJobPhase.completed,
    createdAt: now,
    updatedAt: now,
  );
}

class _FakeScrapeJobRepository extends ScrapeJobRepository {
  _FakeScrapeJobRepository({
    required super.db,
    required this.job,
    List<ScrapeJobItem> items = const [],
    List<Future<ScrapeJob?>> getResponses = const [],
    List<Future<List<ScrapeJob>>> listResponses = const [],
  }) : items = List<ScrapeJobItem>.of(items),
       getResponses = List<Future<ScrapeJob?>>.of(getResponses),
       listResponses = List<Future<List<ScrapeJob>>>.of(listResponses);

  ScrapeJob job;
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
      jobId == job.id ? List<ScrapeJobItem>.of(items) : const [];

  @override
  Future<int> deleteItems(String jobId, Iterable<int> itemIds) async {
    if (job.state == ScrapeJobState.queued ||
        job.state == ScrapeJobState.running ||
        job.state == ScrapeJobState.waitingForVerification) {
      throw StateError('active');
    }
    final ids = itemIds.toSet();
    final removed = items.where((item) => ids.contains(item.id)).toList();
    items.removeWhere((item) => ids.contains(item.id));
    int countOf(ScrapeJobItemState state) =>
        removed.where((item) => item.state == state).length;
    final succeeded = countOf(ScrapeJobItemState.succeeded);
    final review = countOf(ScrapeJobItemState.review);
    final excluded = countOf(ScrapeJobItemState.excluded);
    final failed = countOf(ScrapeJobItemState.failed);
    job = _job(
      id: job.id,
      name: job.actressNameSnapshot,
      state: job.state,
      discoveredCount: job.discoveredCount - removed.length,
      processedCount:
          job.processedCount - succeeded - review - excluded - failed,
      savedCount: job.savedCount - succeeded - review,
      reviewCount: job.reviewCount - review,
      excludedCount: job.excludedCount - excluded,
      failedCount: job.failedCount - failed,
    );
    return removed.length;
  }

  @override
  Future<int> retainReviewItems(String jobId, Iterable<int> itemIds) async {
    if (job.state == ScrapeJobState.queued ||
        job.state == ScrapeJobState.running ||
        job.state == ScrapeJobState.waitingForVerification) {
      throw StateError('active');
    }
    final ids = itemIds.toSet();
    var retained = 0;
    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      if (ids.contains(item.id) && item.state == ScrapeJobItemState.review) {
        items[i] = ScrapeJobItem(
          id: item.id,
          jobId: item.jobId,
          canonicalCode: item.canonicalCode,
          state: ScrapeJobItemState.succeeded,
          stage: item.stage,
          createdAt: item.createdAt,
          updatedAt: item.updatedAt,
        );
        retained++;
      }
    }
    job = _job(
      id: job.id,
      name: job.actressNameSnapshot,
      state: job.state,
      discoveredCount: job.discoveredCount,
      processedCount: job.processedCount,
      savedCount: job.savedCount,
      reviewCount: job.reviewCount - retained,
      excludedCount: job.excludedCount,
      failedCount: job.failedCount,
    );
    return retained;
  }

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

/// Bypasses coordinator.initialize() (real DB bootstrap) in widget
/// tests; repository semantics are covered by repository tests.
class _ItemDeleteCoordinator extends ScrapeJobCoordinator {
  _ItemDeleteCoordinator({required super.db, required super.repository});

  @override
  Future<int> deleteJobItems(String jobId, Iterable<int> itemIds) async {
    final deleted = await repository.deleteItems(jobId, itemIds);
    notifyListeners();
    return deleted;
  }

  @override
  Future<int> retainJobReviewItems(String jobId, Iterable<int> itemIds) async {
    final retained = await repository.retainReviewItems(jobId, itemIds);
    notifyListeners();
    return retained;
  }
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
