/// Manual new-work tracking: one batch checks every actress in the
/// collection with a lightweight newest-first catalog scan and collects
/// newly linked works into an inbox. There is no scheduling or auto-run;
/// a batch only moves while the user started (or resumed) it in this
/// session, and its state is persisted so an interrupted batch can resume
/// without re-checking finished actresses.
enum TrackingBatchState {
  running,
  paused,
  rateLimited,
  failed,
  completed,
  cancelled;

  String get storageValue => switch (this) {
    TrackingBatchState.running => 'running',
    TrackingBatchState.paused => 'paused',
    TrackingBatchState.rateLimited => 'rate_limited',
    TrackingBatchState.failed => 'failed',
    TrackingBatchState.completed => 'completed',
    TrackingBatchState.cancelled => 'cancelled',
  };

  static TrackingBatchState parse(Object? value) => switch (value) {
    'running' => TrackingBatchState.running,
    'paused' => TrackingBatchState.paused,
    'rate_limited' => TrackingBatchState.rateLimited,
    'failed' => TrackingBatchState.failed,
    'completed' => TrackingBatchState.completed,
    'cancelled' => TrackingBatchState.cancelled,
    _ => TrackingBatchState.paused,
  };

  /// States from which the user can resume the same batch.
  bool get isResumable => switch (this) {
    TrackingBatchState.paused ||
    TrackingBatchState.rateLimited ||
    TrackingBatchState.failed => true,
    _ => false,
  };
}

enum TrackingItemState {
  pending,
  running,
  completed,
  skipped;

  String get storageValue => name;

  static TrackingItemState parse(Object? value) => switch (value) {
    'running' => TrackingItemState.running,
    'completed' => TrackingItemState.completed,
    'skipped' => TrackingItemState.skipped,
    _ => TrackingItemState.pending,
  };

  bool get isSettled =>
      this == TrackingItemState.completed || this == TrackingItemState.skipped;
}

/// Why an actress was skipped in a tracking batch. Skipped actresses are
/// not retried by resuming the batch; the next fresh check covers them.
enum TrackingSkipReason {
  /// A source needs human verification; no dialog is shown mid-batch.
  verification,

  /// The actress has no enabled work source for her labels, or the only
  /// matching source needs a confirmed profile that is not set up.
  noSource,

  /// A manual scrape for her is paused or waiting for verification, so the
  /// batch yields instead of queueing behind it.
  scrapeInProgress,

  /// The actress was removed from the collection during the batch.
  actressRemoved,

  /// Any other per-actress failure; [TrackingBatchItem.reasonDetail]
  /// carries the plain diagnostic.
  error;

  String get storageValue => switch (this) {
    TrackingSkipReason.verification => 'verification',
    TrackingSkipReason.noSource => 'no_source',
    TrackingSkipReason.scrapeInProgress => 'scrape_in_progress',
    TrackingSkipReason.actressRemoved => 'actress_removed',
    TrackingSkipReason.error => 'error',
  };

  static TrackingSkipReason? parse(Object? value) => switch (value) {
    'verification' => TrackingSkipReason.verification,
    'no_source' => TrackingSkipReason.noSource,
    'scrape_in_progress' => TrackingSkipReason.scrapeInProgress,
    'actress_removed' => TrackingSkipReason.actressRemoved,
    'error' => TrackingSkipReason.error,
    _ => null,
  };
}

final class TrackingBatch {
  const TrackingBatch({
    required this.id,
    required this.state,
    required this.totalCount,
    this.excludedCount = 0,
    required this.foundCount,
    required this.createdAt,
    required this.updatedAt,
    this.startedAt,
    this.finishedAt,
    this.lastError,
    this.items = const [],
  });

  final String id;
  final TrackingBatchState state;

  /// Actress count captured when the batch was created. Actresses added
  /// later are covered by the next check, not this batch.
  final int totalCount;

  /// Actresses left out of this batch because their per-actress sync
  /// switch was off when the batch started (snapshot; toggling during
  /// the batch takes effect on the next check).
  final int excludedCount;

  /// New inbox works found by this batch so far.
  final int foundCount;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? startedAt;
  final DateTime? finishedAt;
  final String? lastError;
  final List<TrackingBatchItem> items;

  int get settledCount => items.where((item) => item.state.isSettled).length;

  /// Honest progress: settled actresses over the batch total.
  int get percent => totalCount <= 0 ? 100 : (settledCount * 100) ~/ totalCount;

  TrackingBatchItem? get currentItem => runningItems.firstOrNull;

  /// Actresses being checked right now (up to two concurrently).
  List<TrackingBatchItem> get runningItems => [
    for (final item in items)
      if (item.state == TrackingItemState.running) item,
  ];

  List<TrackingBatchItem> get skippedItems => [
    for (final item in items)
      if (item.state == TrackingItemState.skipped) item,
  ];

  TrackingBatch copyWith({
    TrackingBatchState? state,
    int? foundCount,
    DateTime? updatedAt,
    DateTime? startedAt,
    DateTime? finishedAt,
    String? lastError,
    bool clearError = false,
    List<TrackingBatchItem>? items,
  }) => TrackingBatch(
    id: id,
    state: state ?? this.state,
    totalCount: totalCount,
    excludedCount: excludedCount,
    foundCount: foundCount ?? this.foundCount,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    startedAt: startedAt ?? this.startedAt,
    finishedAt: finishedAt ?? this.finishedAt,
    lastError: clearError ? null : lastError ?? this.lastError,
    items: items ?? this.items,
  );
}

final class TrackingBatchItem {
  const TrackingBatchItem({
    required this.batchId,
    required this.actressId,
    required this.actressName,
    required this.state,
    this.reason,
    this.reasonDetail,
    this.foundCount = 0,
    this.jobId,
    this.durationMs,
    this.discoveredCount,
    this.processedCount,
    this.excludedWorkCount,
    this.baselineCodes = const [],
    required this.updatedAt,
  });

  final String batchId;
  final int actressId;
  final String actressName;
  final TrackingItemState state;
  final TrackingSkipReason? reason;
  final String? reasonDetail;
  final int foundCount;

  /// The scrape job currently (or most recently) checking this actress.
  final String? jobId;

  /// Plain diagnostics from her last check attempt: wall time, catalog
  /// works discovered, candidates actually processed (detail/evidence),
  /// and how many of those were excluded. A healthy repeat check shows
  /// few discovered and near-zero processed; large numbers mean the
  /// early stop is not stopping.
  final int? durationMs;
  final int? discoveredCount;
  final int? processedCount;
  final int? excludedWorkCount;

  /// Codes linked to the actress before her check started. Persisted only
  /// while she is being checked so works saved before a pause, cancel, or
  /// app exit can still be diffed into the inbox exactly once.
  final List<String> baselineCodes;
  final DateTime updatedAt;

  TrackingBatchItem copyWith({
    String? actressName,
    TrackingItemState? state,
    TrackingSkipReason? reason,
    String? reasonDetail,
    bool clearReason = false,
    int? foundCount,
    String? jobId,
    bool clearJob = false,
    int? durationMs,
    int? discoveredCount,
    int? processedCount,
    int? excludedWorkCount,
    List<String>? baselineCodes,
    DateTime? updatedAt,
  }) => TrackingBatchItem(
    batchId: batchId,
    actressId: actressId,
    actressName: actressName ?? this.actressName,
    state: state ?? this.state,
    reason: clearReason ? null : reason ?? this.reason,
    reasonDetail: clearReason ? null : reasonDetail ?? this.reasonDetail,
    foundCount: foundCount ?? this.foundCount,
    jobId: clearJob ? null : jobId ?? this.jobId,
    durationMs: durationMs ?? this.durationMs,
    discoveredCount: discoveredCount ?? this.discoveredCount,
    processedCount: processedCount ?? this.processedCount,
    excludedWorkCount: excludedWorkCount ?? this.excludedWorkCount,
    baselineCodes: baselineCodes ?? this.baselineCodes,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}

/// One newly linked actress-work pair waiting in the inbox.
final class NewWorkInboxEntry {
  const NewWorkInboxEntry({
    required this.id,
    required this.actressId,
    required this.actressName,
    required this.workId,
    required this.code,
    required this.title,
    this.releaseDate,
    this.cardImagePath,
    this.detailImagePath,
    required this.discoveredAt,
    this.seenAt,
  });

  final int id;
  final int actressId;
  final String actressName;
  final int workId;
  final String code;
  final String title;
  final String? releaseDate;
  final String? cardImagePath;
  final String? detailImagePath;
  final DateTime discoveredAt;
  final DateTime? seenAt;

  bool get isSeen => seenAt != null;
}
