part of '../works_scrape_service.dart';

final class _WorkRequests {
  _WorkRequests({required this.delay, required this.isStopped});

  final Duration delay;
  final bool Function() isStopped;

  /// Detail pacing is shared process-wide per source: concurrent
  /// tracking checks fill each other's gaps only up to the same
  /// aggregate detail rate a single scrape would send.
  static final _schedulers =
      <(ScrapeSourceId, Duration), _SourceDetailScheduler>{};
  final _details = <(ScrapeSourceId, Uri, bool), Future<ScrapeWorkDetails>>{};
  final _exact = <(ScrapeSourceId, String, bool), Future<ScrapeWorkDetails?>>{};
  final _prepared = <Future<void>>[];
  final _unavailable = <(ScrapeSourceId, bool), Object>{};

  void prepare(_WorkCandidate candidate) {
    _prepared.add(fetch(candidate).then<void>((_) {}, onError: (Object _) {}));
  }

  Future<void> drainPreparations() => Future.wait(_prepared);

  Future<ScrapeWorkDetails> fetch(
    _WorkCandidate candidate, {
    bool optional = false,
  }) => _details.putIfAbsent(
    (candidate.source.id, candidate.summary.detailUri, optional),
    () => _run(
      candidate.source.id,
      () => candidate.source.fetchWorkDetails(candidate.summary),
      optional: optional,
    ),
  );

  Future<ScrapeWorkDetails?> lookup(
    ScrapeSource source,
    String code, {
    required bool optional,
  }) => _exact.putIfAbsent(
    (source.id, code.trim().toUpperCase(), optional),
    () => _run(
      source.id,
      () => source is JavBusScrapeSource
          ? source.fetchWorkDetailsByCode(code, allowVerification: !optional)
          : (source as ScrapeSourceWorkCodeLookup).fetchWorkDetailsByCode(code),
      optional: optional,
    ),
  );

  Future<T> _run<T>(
    ScrapeSourceId id,
    Future<T> Function() operation, {
    required bool optional,
  }) {
    final pacing =
        id == ScrapeSourceId.javbus || id == ScrapeSourceId.avbase || id.isFc2
        ? delay
        : Duration.zero;
    final scheduler = _schedulers.putIfAbsent((
      id,
      pacing,
    ), () => _SourceDetailScheduler(delay: pacing));
    return scheduler.add(() async {
      if (isStopped()) throw const _ScrapeCancelled();
      final blocked = _unavailable[(id, optional)] ?? _unavailable[(id, false)];
      if (blocked != null) throw blocked;
      try {
        return await (optional
            ? ScrapeHttpQueue.withoutVerification(operation)
            : operation());
      } on Object catch (error) {
        if (error is WebsiteVerificationRequiredException ||
            error is JavBusVerificationRequiredException ||
            error is JavBusVerificationCancelledException) {
          _unavailable[(id, optional)] = error;
        }
        rethrow;
      }
    }, isStopped: isStopped);
  }
}

final class _SourceDetailScheduler {
  _SourceDetailScheduler({required this.delay});

  final Duration delay;
  Future<void> _tail = Future.value();
  DateTime? _finished;

  Future<T> add<T>(
    Future<T> Function() operation, {
    required bool Function() isStopped,
  }) {
    final result = Completer<T>();
    _tail = _tail.then((_) async {
      final finished = _finished;
      if (!isStopped() && finished != null) {
        final wait = delay - DateTime.now().difference(finished);
        if (wait > Duration.zero) await Future<void>.delayed(wait);
      }
      final startedAt = DateTime.now();
      try {
        result.complete(await operation());
      } on Object catch (error, stackTrace) {
        result.completeError(error, stackTrace);
      } finally {
        // An operation stopped before it really ran must not impose its
        // pacing gap on the next (possibly another job's) request.
        if (!isStopped() ||
            DateTime.now().difference(startedAt) >
                const Duration(milliseconds: 50)) {
          _finished = DateTime.now();
        }
      }
    });
    return result.future;
  }
}

final class _WorkRunOutcomes {
  _WorkRunOutcomes(this.skipped, Iterable<ScrapeWorkOutcomeState> settled) {
    for (final outcome in settled) {
      switch (outcome) {
        case ScrapeWorkOutcomeState.saved:
          _saved++;
        case ScrapeWorkOutcomeState.review:
          _saved++;
          review++;
        case ScrapeWorkOutcomeState.excluded:
          excluded++;
        case ScrapeWorkOutcomeState.failed || ScrapeWorkOutcomeState.cancelled:
          break;
      }
    }
  }
  final int Function() skipped;
  final outcomes = <String, _CanonicalWorkOutcome>{};

  int _saved = 0;
  int excluded = 0;
  int failed = 0;
  int review = 0;
  bool hadSourceFailure = false;

  int get saved => skipped() + _saved;
  int get completed => outcomes.length;

  void record({
    required String identityKey,
    required String code,
    required _CanonicalWorkStatus status,
    WorksScrapeFailure? failure,
    Set<WorkImageVariant> imageFailures = const {},
    bool imageMissingFromSource = false,
    String? reason,
    bool review = false,
    Map<String, Object?> metadata = const {},
  }) {
    assert(!outcomes.containsKey(identityKey));
    outcomes[identityKey] = _CanonicalWorkOutcome(
      code: code,
      status: status,
      failure: failure,
      imageFailures: imageFailures,
      imageMissingFromSource: imageMissingFromSource,
      reason: reason,
      review: review,
      metadata: metadata,
    );
    switch (status) {
      case _CanonicalWorkStatus.saved:
        _saved++;
        if (review) this.review++;
      case _CanonicalWorkStatus.excluded:
        excluded++;
      case _CanonicalWorkStatus.failed:
        failed++;
    }
  }
}
