import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/database.dart';
import '../models/catalog_identity.dart';
import '../models/new_work_tracking.dart';
import '../models/scrape_job.dart';
import '../models/scrape_source_settings.dart';
import '../models/work_scrape_options.dart';
import 'new_work_tracking_repository.dart';
import 'scrape_event_sanitizer.dart';
import 'scrape_job_coordinator.dart';

/// The non-interactive scrape plan for one actress in a tracking check:
/// the same source selection a manual scrape would use (labels, enabled
/// sources, confirmed catalog profiles, category settings), with profile
/// sync, portrait replacement, and alias sync turned off.
final class TrackingScrapePlan {
  const TrackingScrapePlan({
    required this.actressName,
    required this.options,
    required this.sourceSettings,
  });

  final String actressName;
  final WorkScrapeOptions options;
  final ScrapeSourceSettings sourceSettings;
}

/// Resolves [TrackingScrapePlan] for [actressId], or null when she has no
/// usable work source (no labels, no enabled source for her labels, or the
/// only matching source needs a confirmed profile that is not set up).
/// Unlike the manual flow this never asks the user to pick a profile.
Future<TrackingScrapePlan?> resolveTrackingScrapePlan(
  AppDatabase db,
  int actressId,
) async {
  final actress = await db.getActressById(actressId);
  if (actress == null) return null;
  final name = actress['name']?.toString().trim() ?? '';
  if (name.isEmpty) return null;
  final labels = actress['main_type']?.toString() ?? '';
  if (labels.split(',').every((label) => label.trim().isEmpty)) return null;

  final settings = ScrapeSourceSettings.decodePreferences(
    await db.getSetting(scrapeSourceSettingsKey),
  );
  final requested = settings.worksForLabels(labels);
  if (requested.isEmpty) return null;
  final usesJapaneseSources = requested.any(
    ScrapeWorksGroup.japanese.sources.contains,
  );

  final savedProfiles = requested.contains(ScrapeSourceId.perverzija)
      ? await db.getCatalogPerformers(actressId)
      : const <CatalogPerformer>[];
  final profiles = {
    for (final person in savedProfiles)
      if (!person.source.isFc2 &&
          person.source.supportsCatalogPerformer &&
          CatalogPerformer.validId(person.source, person.id))
        person.source: person.id,
  };
  // Perverzija needs a confirmed profile; without one it is left out of
  // this check (the manual scrape flow is where profiles get confirmed).
  final enabled = requested
      .where(
        (source) =>
            source != ScrapeSourceId.perverzija || profiles.containsKey(source),
      )
      .toList(growable: false);
  if (enabled.isEmpty) return null;

  final preferences = WorkScrapeOptions.decode(
    await db.getSetting('works_scrape_options'),
  );
  final options = preferences.copyWith(
    syncDetails: false,
    replaceActressImage: false,
    replaceActressImageByGroup: const {
      ScrapeWorksGroup.japanese: false,
      ScrapeWorksGroup.fc2: false,
      ScrapeWorksGroup.western: false,
    },
    fillMissingOnly: true,
    retryWorkCodes: const [],
    scrapeAliases: false,
    selectedCategories: usesJapaneseSources
        ? preferences.selectedCategories
        : const [],
    trackingCheck: true,
  );
  return TrackingScrapePlan(
    actressName: name,
    options: options,
    sourceSettings: settings.copyWith(
      worksSources: enabled,
      confirmedPerformers: {
        for (final source in enabled)
          if (profiles[source] case final String id) source: id,
        if (enabled.any(ScrapeWorksGroup.western.sources.contains))
          if (profiles[ScrapeSourceId.adultEmbed] case final String id)
            ScrapeSourceId.adultEmbed: id,
      },
    ),
  );
}

enum _CheckOutcome { continueBatch, stopBatch }

/// Drives the manual new-work tracking batch.
///
/// Up to two actresses are checked at once through the existing scrape
/// job coordinator. Per-host HTTP rate does not increase: the HTTP
/// queue's host gate and detail pacing are process-wide, so concurrency
/// only fills idle time (other hosts, detail gaps, slow-source tails).
/// Manual scrapes still run exclusively and take priority.
/// The batch only runs in the session where the user tapped start/resume;
/// closing the app leaves a resumable paused batch, never an auto-run.
class NewWorkTrackingController extends ChangeNotifier {
  NewWorkTrackingController({
    required this.db,
    required this.coordinator,
    NewWorkTrackingRepository? repository,
  }) : repository = repository ?? NewWorkTrackingRepository(db: db);

  final AppDatabase db;
  final ScrapeJobCoordinator coordinator;
  final NewWorkTrackingRepository repository;

  TrackingBatch? _batch;
  int _unseenCount = 0;
  bool _initialized = false;
  Future<void>? _initialization;
  bool _loopRunning = false;
  Future<void>? _loopFuture;
  bool _pauseRequested = false;
  bool _cancelRequested = false;

  /// First stop reason observed by any worker; applied to the batch once
  /// all in-flight checks have settled.
  TrackingBatchState? _stopReason;

  /// Actresses claimed by a worker in this run (synchronous claim, so
  /// two workers never take the same pending item).
  final _claimedActressIds = <int>{};
  final _waitingForActressNames = <String>{};
  bool _disposed = false;

  TrackingBatch? get batch => _batch;
  int get unseenCount => _unseenCount;
  bool get isRunning => _loopRunning;
  bool get pauseRequested => _pauseRequested;
  bool get cancelRequested => _cancelRequested;

  /// Actresses currently being checked (or yielded to a manual scrape).
  String? get currentActressName {
    final running = _batch?.runningItems ?? const [];
    if (running.isNotEmpty) {
      return running.map((item) => item.actressName).join('、');
    }
    if (_waitingForActressNames.isNotEmpty) {
      return _waitingForActressNames.join('、');
    }
    return null;
  }

  Future<void> initialize() => _initialization ??= _initialize();

  Future<void> _initialize() async {
    // Recover before the coordinator starts pumping its queue (main wires
    // this order) so an interrupted tracking job is cancelled instead of
    // auto-resuming on launch. Works saved before the app closed are
    // diffed into the inbox from the persisted baseline.
    final interrupted = await repository.recoverInterruptedBatch();
    for (final item in interrupted) {
      final jobId = item.jobId;
      if (jobId != null) {
        try {
          await coordinator.cancel(jobId);
        } on Object {
          // The job row may already be gone; recovery continues.
        }
      }
    }
    if (interrupted.isNotEmpty) {
      final batch = await repository.latestBatch();
      if (batch != null) {
        for (final interruptedItem in interrupted) {
          final added = await repository.collectNewWorks(
            actressId: interruptedItem.actressId,
            baselineCodes: interruptedItem.baselineCodes,
            batchId: batch.id,
          );
          if (added > 0) {
            await repository.addFoundCount(batch.id, added);
            final item = batch.items
                .where((item) => item.actressId == interruptedItem.actressId)
                .firstOrNull;
            if (item != null) {
              await repository.updateItem(
                item.copyWith(foundCount: item.foundCount + added),
              );
            }
          }
        }
      }
    }
    _initialized = true;
    await _refresh();
  }

  /// Starts a fresh check of the whole collection. Manual only: nothing
  /// calls this except the user's tap.
  Future<void> start() async {
    await initialize();
    // The batch state flips before the loop fully winds down; a fast tap
    // on resume/start must not be dropped.
    if (_loopRunning) await _loopFuture;
    if (_batch?.state == TrackingBatchState.running) return;
    final rows = await db.getAllActresses();
    // Scope is snapshotted here: actresses whose sync switch is off are
    // excluded from this batch (denominator included); toggling the
    // switch during a running/paused batch takes effect next check.
    var excludedCount = 0;
    final actresses = <({int actressId, String actressName})>[];
    for (final row in rows) {
      if (row['id'] is! num ||
          row['name']?.toString().trim().isNotEmpty != true) {
        continue;
      }
      final enabled = row['tracking_enabled'];
      if (enabled is num && enabled == 0) {
        excludedCount++;
        continue;
      }
      actresses.add((
        actressId: (row['id'] as num).toInt(),
        actressName: row['name'].toString().trim(),
      ));
    }
    actresses.sort((a, b) => a.actressName.compareTo(b.actressName));
    _pauseRequested = false;
    _cancelRequested = false;
    _batch = await repository.createBatch(
      actresses,
      excludedCount: excludedCount,
    );
    _notify();
    _loopFuture = _runLoop();
    unawaited(_loopFuture);
  }

  Future<void> resume() async {
    await initialize();
    if (_loopRunning) await _loopFuture;
    final batch = _batch;
    if (batch == null || !batch.state.isResumable) return;
    _pauseRequested = false;
    _cancelRequested = false;
    final resumed = batch.copyWith(
      state: TrackingBatchState.running,
      clearError: true,
    );
    await repository.updateBatch(resumed);
    _batch = resumed;
    _notify();
    _loopFuture = _runLoop();
    unawaited(_loopFuture);
  }

  /// Pauses at the next safe point: the current actress's scrape winds
  /// down, works saved so far land in the inbox, and she is re-checked on
  /// resume. Completed actresses are not re-run.
  void pause() {
    if (!_loopRunning) return;
    _pauseRequested = true;
    _notify();
  }

  Future<void> cancel() async {
    if (_loopRunning) {
      _cancelRequested = true;
      _notify();
      return;
    }
    final batch = _batch;
    if (batch == null ||
        batch.state == TrackingBatchState.completed ||
        batch.state == TrackingBatchState.cancelled) {
      return;
    }
    final cancelled = batch.copyWith(
      state: TrackingBatchState.cancelled,
      finishedAt: DateTime.now().toUtc(),
    );
    await repository.updateBatch(cancelled);
    _batch = cancelled;
    _notify();
  }

  Future<List<NewWorkInboxEntry>> listInbox() => repository.listInbox();

  Future<void> markSeen(NewWorkInboxEntry entry) async {
    await repository.markSeen(entry.id);
    await _refresh();
  }

  Future<void> markAllSeen() async {
    await repository.markAllSeen();
    await _refresh();
  }

  Future<void> dismiss(NewWorkInboxEntry entry) async {
    await repository.dismiss(entry);
    await _refresh();
  }

  Future<void> clearSeen() async {
    await repository.clearSeen();
    await _refresh();
  }

  Future<void> _runLoop() async {
    if (_loopRunning) return;
    _loopRunning = true;
    _stopReason = null;
    _claimedActressIds.clear();
    _notify();
    try {
      Object? workerError;
      // Two workers; each claims pending actresses until none remain or
      // a stop reason (pause/cancel/rate-limit/external cancel) is set.
      // In-flight checks always settle and collect their works first.
      Future<void> worker() async {
        while (!_disposed && !_stopRequested) {
          final batch = await repository.latestBatch();
          _batch = batch;
          if (batch == null || batch.state != TrackingBatchState.running) {
            return;
          }
          final item = batch.items
              .where(
                (item) =>
                    item.state == TrackingItemState.pending &&
                    !_claimedActressIds.contains(item.actressId),
              )
              .firstOrNull;
          if (item == null) return;
          // Synchronous claim: no await between selection and marking,
          // so the other worker cannot take the same actress.
          _claimedActressIds.add(item.actressId);
          try {
            final outcome = await _checkActress(batch, item);
            if (outcome == _CheckOutcome.stopBatch) return;
          } finally {
            _claimedActressIds.remove(item.actressId);
            await _refresh();
          }
        }
      }

      await Future.wait([
        for (var i = 0; i < 2; i++)
          worker().onError((Object error, StackTrace _) {
            workerError ??= error;
            _stopReason ??= TrackingBatchState.failed;
          }),
      ]);
      if (workerError != null) throw workerError!;

      final batch = await repository.latestBatch();
      _batch = batch;
      if (batch == null || batch.state != TrackingBatchState.running) return;
      if (_stopRequested) {
        final state =
            _stopReason ??
            (_cancelRequested
                ? TrackingBatchState.cancelled
                : TrackingBatchState.paused);
        final stopped = batch.copyWith(
          state: state,
          finishedAt: state == TrackingBatchState.cancelled
              ? DateTime.now().toUtc()
              : null,
        );
        await repository.updateBatch(stopped);
        _batch = stopped;
        return;
      }
      final unsettled = batch.items.any(
        (item) =>
            item.state == TrackingItemState.pending ||
            item.state == TrackingItemState.running,
      );
      if (!unsettled) {
        final completed = batch.copyWith(
          state: TrackingBatchState.completed,
          finishedAt: DateTime.now().toUtc(),
          clearError: true,
        );
        await repository.updateBatch(completed);
        _batch = completed;
      }
    } on Object catch (error) {
      final batch = _batch;
      if (batch != null && batch.state == TrackingBatchState.running) {
        final failed = batch.copyWith(
          state: TrackingBatchState.failed,
          lastError: ScrapeEventSanitizer.message(error),
        );
        try {
          await repository.updateBatch(failed);
          _batch = failed;
        } on Object {
          // Keep the in-memory state; the next launch recovers as paused.
          _batch = failed;
        }
      }
    } finally {
      _loopRunning = false;
      _pauseRequested = false;
      _cancelRequested = false;
      _stopReason = null;
      _claimedActressIds.clear();
      _waitingForActressNames.clear();
      await _refresh();
    }
  }

  bool get _stopRequested =>
      _pauseRequested || _cancelRequested || _stopReason != null;

  void _requestStop(TrackingBatchState reason) {
    _stopReason ??= reason;
  }

  Future<_CheckOutcome> _checkActress(
    TrackingBatch batch,
    TrackingBatchItem item,
  ) async {
    final actress = await db.getActressById(item.actressId);
    if (actress == null) {
      await repository.updateItem(
        item.copyWith(
          state: TrackingItemState.skipped,
          reason: TrackingSkipReason.actressRemoved,
          clearJob: true,
          baselineCodes: const [],
        ),
      );
      return _CheckOutcome.continueBatch;
    }
    final plan = await resolveTrackingScrapePlan(db, item.actressId);
    if (plan == null) {
      await repository.updateItem(
        item.copyWith(
          state: TrackingItemState.skipped,
          reason: TrackingSkipReason.noSource,
          clearJob: true,
          baselineCodes: const [],
        ),
      );
      return _CheckOutcome.continueBatch;
    }

    // Yield to a manual scrape for this actress instead of conflicting
    // with it. A queued/running manual job is waited out; a paused or
    // verification-waiting one skips her for this batch.
    while (true) {
      if (_cancelRequested || _pauseRequested) {
        _requestStop(
          _cancelRequested
              ? TrackingBatchState.cancelled
              : TrackingBatchState.paused,
        );
        return _CheckOutcome.stopBatch;
      }
      final active = await coordinator.latestForActress(item.actressId);
      if (active == null) break;
      final isTrackingJob = WorkScrapeOptions.decode(
        active.optionsSnapshot,
      ).trackingCheck;
      if (isTrackingJob) {
        // Leftover from an interrupted session; clear it and proceed.
        await coordinator.cancel(active.id);
        await _waitJobNotRunning(active.id);
        break;
      }
      if (active.state == ScrapeJobState.queued ||
          active.state == ScrapeJobState.running) {
        _waitingForActressNames.add(item.actressName);
        _notify();
        await Future<void>.delayed(const Duration(milliseconds: 400));
        continue;
      }
      _waitingForActressNames.remove(item.actressName);
      await repository.updateItem(
        item.copyWith(
          state: TrackingItemState.skipped,
          reason: TrackingSkipReason.scrapeInProgress,
          clearJob: true,
          baselineCodes: const [],
        ),
      );
      return _CheckOutcome.continueBatch;
    }
    _waitingForActressNames.remove(item.actressName);

    final baseline = await repository.linkedCodes(item.actressId);
    var current = item.copyWith(
      state: TrackingItemState.running,
      actressName: plan.actressName,
      clearReason: true,
      clearJob: true,
      baselineCodes: baseline,
    );
    await repository.updateItem(current);
    await _refresh();

    final job = await coordinator.enqueue(
      actressId: item.actressId,
      actressName: plan.actressName,
      options: plan.options,
      sourceSettings: plan.sourceSettings,
    );
    if (!WorkScrapeOptions.decode(job.optionsSnapshot).trackingCheck) {
      // A manual job won the race for the active-job slot; yield to it on
      // the next pass instead of treating its result as the check.
      await repository.updateItem(
        current.copyWith(
          state: TrackingItemState.pending,
          baselineCodes: const [],
        ),
      );
      return _checkActress(batch, item);
    }
    current = current.copyWith(jobId: job.id);
    await repository.updateItem(current);

    final stopwatch = Stopwatch()..start();
    final settled = await _waitForJob(job.id);
    stopwatch.stop();
    // Clear paused/verification-waiting jobs so the queue moves on; the
    // batch records the outcome itself.
    if (settled != null &&
        (settled.state == ScrapeJobState.paused ||
            settled.state == ScrapeJobState.waitingForVerification)) {
      await coordinator.cancel(job.id);
    }
    final sourceStates = settled == null
        ? const <String>{}
        : (await coordinator.repository.listSourceProgress(
            job.id,
          )).map((progress) => progress.state).whereType<String>().toSet();

    final added = await repository.collectNewWorks(
      actressId: item.actressId,
      baselineCodes: baseline,
      batchId: batch.id,
    );
    if (added > 0) {
      await repository.addFoundCount(batch.id, added);
    }
    current = current.copyWith(
      foundCount: current.foundCount + added,
      baselineCodes: const [],
      // Diagnostics shown in the batch detail: if a repeat check is
      // slow, discovered/processed/excluded show whether the catalog
      // early stop actually stopped.
      durationMs: stopwatch.elapsedMilliseconds,
      discoveredCount: settled?.discoveredCount,
      processedCount: settled?.processedCount,
      excludedWorkCount: settled?.excludedCount,
    );

    // A check that finished successfully before the pause/cancel landed
    // stays completed; only a job that actually wound down paused or
    // cancelled returns to pending for resume.
    if ((_cancelRequested || _pauseRequested) &&
        (settled?.state == ScrapeJobState.paused ||
            settled?.state == ScrapeJobState.cancelled)) {
      await repository.updateItem(
        current.copyWith(state: TrackingItemState.pending, clearJob: true),
      );
      _requestStop(
        _cancelRequested
            ? TrackingBatchState.cancelled
            : TrackingBatchState.paused,
      );
      return _CheckOutcome.stopBatch;
    }
    if (sourceStates.contains('rateLimited')) {
      // Stop the whole batch gracefully; resume re-checks this actress.
      await repository.updateItem(
        current.copyWith(state: TrackingItemState.pending, clearJob: true),
      );
      // The other in-flight check settles and collects normally; no new
      // actress is claimed after this point.
      _requestStop(TrackingBatchState.rateLimited);
      return _CheckOutcome.stopBatch;
    }
    if (settled == null || settled.state == ScrapeJobState.failed) {
      await repository.updateItem(
        current.copyWith(
          state: TrackingItemState.skipped,
          reason: TrackingSkipReason.error,
          reasonDetail: settled?.lastError,
          clearJob: true,
        ),
      );
      return _CheckOutcome.continueBatch;
    }
    if (settled.state == ScrapeJobState.waitingForVerification ||
        sourceStates.contains('verificationRequired')) {
      await repository.updateItem(
        current.copyWith(
          state: TrackingItemState.skipped,
          reason: TrackingSkipReason.verification,
          clearJob: true,
        ),
      );
      return _CheckOutcome.continueBatch;
    }
    if (settled.state == ScrapeJobState.cancelled) {
      // Cancelled outside the batch (scrape jobs page): pause the batch
      // rather than silently skipping her.
      await repository.updateItem(
        current.copyWith(state: TrackingItemState.pending, clearJob: true),
      );
      _requestStop(TrackingBatchState.paused);
      return _CheckOutcome.stopBatch;
    }
    await repository.updateItem(
      current.copyWith(state: TrackingItemState.completed, clearJob: true),
    );
    return _CheckOutcome.continueBatch;
  }

  /// Waits until the job reaches a state the batch can settle on and its
  /// scrape has actually wound down. Pause/cancel requests are forwarded
  /// to the job as soon as they appear.
  Future<ScrapeJob?> _waitForJob(String jobId) async {
    var pauseSent = false;
    var cancelSent = false;
    while (!_disposed) {
      if (_pauseRequested && !pauseSent) {
        pauseSent = true;
        await coordinator.pause(jobId);
      }
      if (_cancelRequested && !cancelSent) {
        cancelSent = true;
        await coordinator.cancel(jobId);
      }
      final job = await coordinator.repository.get(jobId);
      if (job == null) return null;
      final stillRunning = coordinator.runningJobIds.contains(jobId);
      final settleable = switch (job.state) {
        ScrapeJobState.succeeded ||
        ScrapeJobState.partial ||
        ScrapeJobState.failed ||
        ScrapeJobState.cancelled ||
        ScrapeJobState.paused ||
        ScrapeJobState.waitingForVerification => true,
        ScrapeJobState.queued || ScrapeJobState.running => false,
      };
      if (settleable && !stillRunning) return job;
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    return coordinator.repository.get(jobId);
  }

  Future<void> _waitJobNotRunning(String jobId) async {
    while (!_disposed && coordinator.runningJobIds.contains(jobId)) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
  }

  Future<void> _refresh() async {
    if (!_initialized && _initialization == null) return;
    try {
      _batch = await repository.latestBatch();
      _unseenCount = await repository.unseenCount();
    } on Object {
      // Keep the last known state if the database is briefly unavailable.
    }
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
