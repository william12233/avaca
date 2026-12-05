import 'dart:async';
import 'dart:io';

/// Shares a HTTP budget across one scrape, including redirects and retries.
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
  final _retryAt = <String, DateTime>{};
  Timer? _wake;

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
            result.complete(await operation());
          } on Object catch (error, trace) {
            result.completeError(error, trace);
          }
        }),
      ),
    );
    _pump();
    return result.future;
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
