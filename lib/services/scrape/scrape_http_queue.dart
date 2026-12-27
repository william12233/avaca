import 'dart:async';
import 'dart:io';

/// Shares a HTTP budget across one scrape, including redirects and retries.
///
/// The per-host gate and Retry-After deferrals are process-wide: when two
/// tracking checks run concurrently, requests to the same host still go
/// one at a time in FIFO order, so aggregate per-host rate never exceeds
/// what a single scrape would send.
final class ScrapeHttpQueue {
  ScrapeHttpQueue({required this.isStopped, this.concurrency = 6});

  static final _queueKey = Object();
  static final _optionalKey = Object();

  static ScrapeHttpQueue? get current =>
      Zone.current[_queueKey] as ScrapeHttpQueue?;
  static bool get optional => Zone.current[_optionalKey] == true;

  final bool Function() isStopped;
  final int concurrency;
  final _ready = <_HttpRequest>[];
  final _activeHosts = <String>{};
  Timer? _wake;

  /// Hosts with a request in flight in any queue, and FIFO waiters for
  /// each host. Static so concurrent scrapes share the per-host limit.
  static final _globalActiveHosts = <String>{};
  static final _hostWaiters = <String, List<Completer<void>>>{};

  /// Retry-After deferrals shared across queues: a 429 pauses that host
  /// for every concurrent scrape, not just the one that saw it.
  static final _retryAt = <String, DateTime>{};

  Future<T> scope<T>(Future<T> Function() operation) =>
      runZoned(operation, zoneValues: {_queueKey: this});

  static Future<T> withoutVerification<T>(Future<T> Function() operation) =>
      runZoned(operation, zoneValues: {_optionalKey: true});

  Future<T> run<T>(Uri uri, Future<T> Function() operation) {
    final result = Completer<T>();
    _ready.add(
      _HttpRequest(
        _hostKey(uri),
        Zone.current.bindCallback(() async {
          if (isStopped()) {
            result.completeError(const ScrapeRequestStopped());
            return;
          }
          try {
            result.complete(await _withHostGate(uri, operation));
          } on Object catch (error, trace) {
            result.completeError(error, trace);
          }
        }),
      ),
    );
    _pump();
    return result.future;
  }

  /// Runs [operation] holding the process-wide slot for [uri]'s host.
  /// Waiters are FIFO per host; a waiter whose job stopped while queued
  /// abandons its place instead of sending.
  Future<T> _withHostGate<T>(Uri uri, Future<T> Function() operation) async {
    final host = _hostKey(uri);
    while (_globalActiveHosts.contains(host)) {
      if (isStopped()) throw const ScrapeRequestStopped();
      final waiter = Completer<void>();
      (_hostWaiters[host] ??= []).add(waiter);
      // Wake periodically so a stopped waiter can abandon its place.
      final timer = Timer(const Duration(milliseconds: 250), () {
        if (!waiter.isCompleted) waiter.complete();
      });
      await waiter.future;
      timer.cancel();
      _hostWaiters[host]?.remove(waiter);
    }
    if (isStopped()) throw const ScrapeRequestStopped();
    _globalActiveHosts.add(host);
    try {
      return await operation();
    } finally {
      _globalActiveHosts.remove(host);
      final waiters = _hostWaiters[host];
      if (waiters != null && waiters.isNotEmpty) {
        final next = waiters.removeAt(0);
        if (!next.isCompleted) next.complete();
      }
    }
  }

  void deferHost(Uri uri, String? retryAfter) {
    final now = DateTime.now();
    final seconds = double.tryParse(retryAfter?.trim() ?? '');
    DateTime deadline;
    if (seconds != null && seconds.isFinite && seconds >= 0) {
      const maximum = Duration(days: 36500);
      final milliseconds = (seconds * 1000)
          .clamp(0, maximum.inMilliseconds)
          .ceil();
      deadline = now.add(Duration(milliseconds: milliseconds));
    } else {
      try {
        deadline = HttpDate.parse(retryAfter?.trim() ?? '');
      } on HttpException {
        deadline = now.add(const Duration(seconds: 1));
      }
    }
    final host = _hostKey(uri);
    final current = _retryAt[host];
    if (current == null || deadline.isAfter(current)) {
      _retryAt[host] = deadline;
    }
  }

  String _hostKey(Uri uri) =>
      uri.host.startsWith('www.') ? uri.host.substring(4) : uri.host;

  void _pump() {
    _wake?.cancel();
    _wake = null;
    if (isStopped()) {
      final stopped = List<_HttpRequest>.of(_ready);
      _ready.clear();
      for (final request in stopped) {
        unawaited(request.run());
      }
      return;
    }
    final now = DateTime.now();
    DateTime? nextWake;
    var index = 0;
    while (index < _ready.length && _activeHosts.length < concurrency) {
      final request = _ready[index];
      final host = request.host;
      final retryAt = _retryAt[host];
      if (_activeHosts.contains(host)) {
        index++;
      } else if (retryAt != null && retryAt.isAfter(now)) {
        if (nextWake == null || retryAt.isBefore(nextWake)) nextWake = retryAt;
        index++;
      } else {
        _ready.removeAt(index);
        _activeHosts.add(host);
        unawaited(
          request.run().whenComplete(() {
            _activeHosts.remove(host);
            _pump();
          }),
        );
      }
    }
    if (nextWake != null) {
      // Recheck job controls while a host is cooling down.
      final remaining = nextWake.difference(now);
      const tick = Duration(milliseconds: 250);
      _wake = Timer(remaining < tick ? remaining : tick, _pump);
    }
  }
}

final class _HttpRequest {
  const _HttpRequest(this.host, this.run);
  final String host;
  final Future<void> Function() run;
}

final class ScrapeRequestStopped implements Exception {
  const ScrapeRequestStopped();
}
