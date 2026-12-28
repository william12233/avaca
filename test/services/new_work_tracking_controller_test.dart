import 'dart:async';
import 'dart:io';

import 'package:avaca/core/database.dart';
import 'package:avaca/models/new_work_tracking.dart';
import 'package:avaca/models/scrape_job.dart';
import 'package:avaca/models/scrape_source_settings.dart';
import 'package:avaca/models/work.dart';
import 'package:avaca/models/work_scrape_options.dart';
import 'package:avaca/services/new_work_tracking_controller.dart';
import 'package:avaca/services/new_work_tracking_repository.dart';
import 'package:avaca/services/scrape_job_coordinator.dart';
import 'package:avaca/services/scrape_job_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory directory;
  late AppDatabase db;
  late _FakeJobRepository jobRepository;
  late _FakeCoordinator coordinator;
  late NewWorkTrackingController controller;

  setUp(() async {
    sqfliteFfiInit();
    directory = await Directory.systemTemp.createTemp('avaca_tracking_ctl_');
    db = AppDatabase.forTesting(
      baseDir: directory.path,
      databaseFactory: databaseFactoryFfi,
    );
    await db.init();
    jobRepository = _FakeJobRepository(db: db);
    coordinator = _FakeCoordinator(db: db, repository: jobRepository);
    controller = NewWorkTrackingController(db: db, coordinator: coordinator);
  });

  tearDown(() async {
    controller.dispose();
    await db.close();
    await directory.delete(recursive: true);
  });

  Future<int> addActress(String name, {String mainType = '有碼'}) async {
    await db.addActress(name: name, mainType: mainType, imgPath: '');
    final rows = await db.getAllActresses();
    return rows.firstWhere((row) => row['name'] == name)['id'] as int;
  }

  Future<void> linkWork(int actressId, String code) => db.upsertActressWork(
    actressId: actressId,
    work: Work(code: code, title: 'title $code', releaseDate: '2026-01-01'),
  );

  Future<void> waitFor(bool Function() condition) async {
    final deadline = DateTime.now().add(const Duration(seconds: 10));
    while (!condition()) {
      if (DateTime.now().isAfter(deadline)) {
        fail('timed out waiting; batch=${controller.batch?.state}');
      }
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  test(
    'batch checks every actress, collects new works, and completes at 100%',
    () async {
      final a = await addActress('A甲');
      final b = await addActress('B乙');
      await linkWork(a, 'OLD-001');
      coordinator.scripts[a] = (job) async {
        await linkWork(a, 'NEW-001');
        coordinator.finish(job, ScrapeJobState.succeeded);
      };
      coordinator.scripts[b] = (job) async {
        coordinator.finish(job, ScrapeJobState.succeeded);
      };

      await controller.start();
      await waitFor(
        () => controller.batch?.state == TrackingBatchState.completed,
      );

      expect(controller.batch!.percent, 100);
      expect(controller.batch!.foundCount, 1);
      expect(controller.unseenCount, 1);
      final inbox = await controller.listInbox();
      expect(inbox.single.code, 'NEW-001');
      expect(inbox.single.actressId, a);
      expect(coordinator.enqueueCounts, {a: 1, b: 1});
    },
  );

  test(
    'verification skips the actress, cancels her job, and continues',
    () async {
      final a = await addActress('A甲');
      final b = await addActress('B乙');
      coordinator.scripts[a] = (job) async {
        coordinator.finish(job, ScrapeJobState.waitingForVerification);
      };
      coordinator.scripts[b] = (job) async {
        coordinator.finish(job, ScrapeJobState.succeeded);
      };

      await controller.start();
      await waitFor(
        () => controller.batch?.state == TrackingBatchState.completed,
      );

      final itemA = controller.batch!.items.firstWhere(
        (item) => item.actressId == a,
      );
      expect(itemA.state, TrackingItemState.skipped);
      expect(itemA.reason, TrackingSkipReason.verification);
      expect(coordinator.cancelledIds, hasLength(1));
      expect(coordinator.enqueueCounts[b], 1);
    },
  );

  test('rate limit stops the whole batch and resume does not re-run '
      'completed actresses', () async {
    final a = await addActress('A甲');
    final b = await addActress('B乙');
    var bAttempts = 0;
    coordinator.scripts[a] = (job) async {
      coordinator.finish(job, ScrapeJobState.succeeded);
    };
    coordinator.scripts[b] = (job) async {
      bAttempts++;
      if (bAttempts == 1) {
        jobRepository.sourceStates[job.id] = ['rateLimited'];
        coordinator.finish(job, ScrapeJobState.partial);
      } else {
        coordinator.finish(job, ScrapeJobState.succeeded);
      }
    };

    await controller.start();
    await waitFor(
      () => controller.batch?.state == TrackingBatchState.rateLimited,
    );
    final itemB = controller.batch!.items.firstWhere(
      (item) => item.actressId == b,
    );
    expect(itemB.state, TrackingItemState.pending);
    expect(controller.batch!.percent, 50);

    await controller.resume();
    await waitFor(
      () => controller.batch?.state == TrackingBatchState.completed,
    );
    expect(coordinator.enqueueCounts[a], 1);
    expect(coordinator.enqueueCounts[b], 2);
  });

  test(
    'pause winds the current check down and resume finishes the batch',
    () async {
      final a = await addActress('A甲');
      final b = await addActress('B乙');
      final gate = Completer<void>();
      var aAttempts = 0;
      coordinator.scripts[a] = (job) async {
        aAttempts++;
        if (aAttempts == 1) {
          await gate.future;
          // The coordinator pauses the job; the script ends paused.
          coordinator.finish(job, ScrapeJobState.paused);
        } else {
          coordinator.finish(job, ScrapeJobState.succeeded);
        }
      };
      coordinator.scripts[b] = (job) async {
        coordinator.finish(job, ScrapeJobState.succeeded);
      };

      await controller.start();
      await waitFor(() => coordinator.enqueueCounts[a] == 1);
      controller.pause();
      gate.complete();
      await waitFor(() => controller.batch?.state == TrackingBatchState.paused);
      // B was already in flight beside A and completes normally; A
      // returns to pending for resume.
      expect(controller.batch!.percent, 50);
      expect(coordinator.enqueueCounts[b], 1);

      await controller.resume();
      await waitFor(
        () => controller.batch?.state == TrackingBatchState.completed,
      );
      expect(coordinator.enqueueCounts[a], 2);
      expect(coordinator.enqueueCounts[b], 1);
    },
  );

  test(
    'a paused manual scrape skips the actress instead of conflicting',
    () async {
      final a = await addActress('A甲');
      coordinator.activeManualJobs[a] = coordinator.manualJob(
        a,
        ScrapeJobState.paused,
      );

      await controller.start();
      await waitFor(
        () => controller.batch?.state == TrackingBatchState.completed,
      );

      final item = controller.batch!.items.single;
      expect(item.state, TrackingItemState.skipped);
      expect(item.reason, TrackingSkipReason.scrapeInProgress);
      expect(coordinator.enqueueCounts, isEmpty);
    },
  );

  test('actress without labels is skipped as no-source', () async {
    await addActress('甲', mainType: '');
    await controller.start();
    await waitFor(
      () => controller.batch?.state == TrackingBatchState.completed,
    );
    final item = controller.batch!.items.single;
    expect(item.state, TrackingItemState.skipped);
    expect(item.reason, TrackingSkipReason.noSource);
  });

  test('sync switch off excludes her from the batch and denominator; '
      'toggling mid-batch applies next check', () async {
    final a = await addActress('A甲');
    final b = await addActress('B乙');
    final c = await addActress('C丙');
    // Default is on for everyone.
    expect(
      (await db.getAllActresses()).every((row) => row['tracking_enabled'] == 1),
      isTrue,
    );
    await db.updateActressTrackingEnabled(actressId: c, enabled: false);
    coordinator.scripts[a] = (job) async {
      // Turning B off mid-batch does not remove her from this snapshot.
      await db.updateActressTrackingEnabled(actressId: b, enabled: false);
      coordinator.finish(job, ScrapeJobState.succeeded);
    };
    coordinator.scripts[b] = (job) async {
      coordinator.finish(job, ScrapeJobState.succeeded);
    };
    coordinator.scripts[c] = (job) async {
      coordinator.finish(job, ScrapeJobState.succeeded);
    };

    await controller.start();
    await waitFor(
      () => controller.batch?.state == TrackingBatchState.completed,
    );
    expect(controller.batch!.totalCount, 2);
    expect(controller.batch!.excludedCount, 1);
    expect(controller.batch!.percent, 100);
    expect(coordinator.enqueueCounts, {a: 1, b: 1});

    // Next check: B is excluded too.
    await controller.start();
    await waitFor(
      () => controller.batch?.state == TrackingBatchState.completed,
    );
    expect(controller.batch!.totalCount, 1);
    expect(controller.batch!.excludedCount, 2);
    expect(coordinator.enqueueCounts, {a: 2, b: 1});
  });

  test(
    'checks two actresses at once, never more, and sums found works',
    () async {
      final ids = <int>[];
      for (final name in ['A甲', 'B乙', 'C丙', 'D丁']) {
        final id = await addActress(name);
        ids.add(id);
        coordinator.scripts[id] = (job) async {
          await Future<void>.delayed(const Duration(milliseconds: 120));
          await linkWork(id, 'NEW-$id');
          coordinator.finish(job, ScrapeJobState.succeeded);
        };
      }

      await controller.start();
      var lastPercent = 0;
      while (controller.batch?.state != TrackingBatchState.completed) {
        final percent = controller.batch?.percent ?? 0;
        expect(percent, greaterThanOrEqualTo(lastPercent));
        lastPercent = percent;
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(coordinator.maxActiveJobs, 2);
      expect(controller.batch!.percent, 100);
      expect(controller.batch!.foundCount, 4);
      expect(coordinator.enqueueCounts, {for (final id in ids) id: 1});
    },
  );

  test('interrupted batch resumes after relaunch without re-running '
      'completed actresses and diffs partial saves', () async {
    final a = await addActress('A甲');
    final b = await addActress('B乙');
    await linkWork(b, 'OLD-001');
    final repository = NewWorkTrackingRepository(db: db);
    final batch = await repository.createBatch([
      (actressId: a, actressName: 'A甲'),
      (actressId: b, actressName: 'B乙'),
    ]);
    await repository.updateItem(
      batch.items
          .firstWhere((item) => item.actressId == a)
          .copyWith(state: TrackingItemState.completed),
    );
    await repository.updateItem(
      batch.items
          .firstWhere((item) => item.actressId == b)
          .copyWith(
            state: TrackingItemState.running,
            jobId: 'interrupted-job',
            baselineCodes: const ['OLD-001'],
          ),
    );
    // Saved before the app closed, not yet diffed.
    await linkWork(b, 'NEW-001');
    jobRepository.jobs['interrupted-job'] = coordinator.manualJob(
      b,
      ScrapeJobState.running,
      id: 'interrupted-job',
      tracking: true,
    );

    await controller.initialize();
    expect(controller.batch!.state, TrackingBatchState.paused);
    expect(controller.batch!.percent, 50);
    expect(controller.batch!.foundCount, 1);
    expect(controller.unseenCount, 1);
    expect(coordinator.cancelledIds, contains('interrupted-job'));

    coordinator.scripts[b] = (job) async {
      coordinator.finish(job, ScrapeJobState.succeeded);
    };
    await controller.resume();
    await waitFor(
      () => controller.batch?.state == TrackingBatchState.completed,
    );
    expect(coordinator.enqueueCounts[a], isNull);
    expect(coordinator.enqueueCounts[b], 1);
    // The partial save is in the inbox exactly once.
    expect((await controller.listInbox()).single.code, 'NEW-001');
  });
}

final class _FakeJobRepository extends ScrapeJobRepository {
  _FakeJobRepository({required super.db});

  final jobs = <String, ScrapeJob>{};
  final sourceStates = <String, List<String>>{};

  @override
  Future<ScrapeJob?> get(String id) async => jobs[id];

  @override
  Future<List<ScrapeJobSourceProgress>> listSourceProgress(
    String jobId,
  ) async => [
    for (final state in sourceStates[jobId] ?? const <String>[])
      ScrapeJobSourceProgress(
        jobId: jobId,
        source: ScrapeSourceId.javbus,
        phase: ScrapeJobPhase.completed,
        current: 0,
        total: 0,
        totalKnown: false,
        state: state,
      ),
  ];
}

final class _FakeCoordinator extends ScrapeJobCoordinator {
  _FakeCoordinator({required super.db, required _FakeJobRepository repository})
    : _jobs = repository,
      super(repository: repository);

  final _FakeJobRepository _jobs;
  final scripts = <int, Future<void> Function(ScrapeJob job)>{};
  final activeManualJobs = <int, ScrapeJob>{};
  final enqueueCounts = <int, int>{};
  final cancelledIds = <String>[];
  final _runningJobIds = <String>{};
  int activeJobs = 0;
  int maxActiveJobs = 0;
  int _sequence = 0;

  @override
  Set<String> get runningJobIds => Set.unmodifiable(_runningJobIds);

  ScrapeJob manualJob(
    int actressId,
    ScrapeJobState state, {
    String? id,
    bool tracking = false,
  }) => ScrapeJob(
    id: id ?? 'manual-$actressId',
    actressId: actressId,
    actressNameSnapshot: 'name',
    state: state,
    phase: ScrapeJobPhase.queued,
    optionsSnapshot: WorkScrapeOptions(trackingCheck: tracking).encode(),
    sourceSettingsSnapshot: const ScrapeSourceSettings().encode(),
    rulesVersionSnapshot: 'test',
    rulesSnapshot: '{}',
  );

  void finish(ScrapeJob job, ScrapeJobState state) {
    _jobs.jobs[job.id] = ScrapeJob(
      id: job.id,
      actressId: job.actressId,
      actressNameSnapshot: job.actressNameSnapshot,
      state: state,
      phase: ScrapeJobPhase.completed,
      optionsSnapshot: job.optionsSnapshot,
      sourceSettingsSnapshot: job.sourceSettingsSnapshot,
      rulesVersionSnapshot: job.rulesVersionSnapshot,
      rulesSnapshot: job.rulesSnapshot,
    );
    _runningJobIds.remove(job.id);
  }

  @override
  Future<ScrapeJob> enqueue({
    required int actressId,
    required String actressName,
    required WorkScrapeOptions options,
    required ScrapeSourceSettings sourceSettings,
    List<String> retryTargetCodes = const [],
    String catalogScopeSuffix = '',
  }) async {
    enqueueCounts[actressId] = (enqueueCounts[actressId] ?? 0) + 1;
    final job = ScrapeJob(
      id: 'job-${_sequence++}',
      actressId: actressId,
      actressNameSnapshot: actressName,
      state: ScrapeJobState.running,
      phase: ScrapeJobPhase.collectingSources,
      optionsSnapshot: options.encode(),
      sourceSettingsSnapshot: sourceSettings.encode(),
      rulesVersionSnapshot: 'test',
      rulesSnapshot: '{}',
    );
    _jobs.jobs[job.id] = job;
    _runningJobIds.add(job.id);
    final script = scripts[actressId];
    unawaited(
      Future<void>.delayed(const Duration(milliseconds: 10), () async {
        activeJobs++;
        if (activeJobs > maxActiveJobs) maxActiveJobs = activeJobs;
        try {
          if (script != null) {
            await script(job);
          } else {
            finish(job, ScrapeJobState.succeeded);
          }
        } finally {
          activeJobs--;
          _runningJobIds.remove(job.id);
        }
      }),
    );
    return job;
  }

  @override
  Future<ScrapeJob?> latestForActress(int actressId) async {
    final manual = activeManualJobs[actressId];
    if (manual != null && manual.isActive) return manual;
    return null;
  }

  @override
  Future<void> pause(String jobId) async {
    // The script observes the pause and finishes paused.
  }

  @override
  Future<void> cancel(String jobId) async {
    cancelledIds.add(jobId);
    final job = _jobs.jobs[jobId];
    if (job != null && job.isActive) {
      finish(job, ScrapeJobState.cancelled);
    }
    activeManualJobs.removeWhere((_, value) => value.id == jobId);
  }
}
