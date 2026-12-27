import 'dart:async';

import 'package:avaca/services/scrape/scrape_http_queue.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a busy or rate-limited host does not block other hosts', () async {
    final queue = ScrapeHttpQueue(isStopped: () => false, concurrency: 2);
    final slowHost = Uri.https('www.slow.example');
    final fastHost = Uri.https('fast.example');
    final release = Completer<void>();
    final order = <String>[];

    final slow = queue.run(slowHost, () async {
      order.add('slow');
      await release.future;
      queue.deferHost(slowHost, '0.05');
    });
    final next = queue.run(
      Uri.https('slow.example'),
      () async => order.add('next'),
    );
    final fast = queue.run(fastHost, () async => order.add('fast'));
    await fast;
    expect(order, ['slow', 'fast']);
    release.complete();
    await slow;
    expect(order, ['slow', 'fast']);
    await next;
    expect(order, ['slow', 'fast', 'next']);
  });

  test('two queues never overlap requests to the same host', () async {
    // Concurrent tracking checks each own a queue; the per-host gate is
    // process-wide so aggregate rate stays at one request per host.
    final queueA = ScrapeHttpQueue(isStopped: () => false);
    final queueB = ScrapeHttpQueue(isStopped: () => false);
    final host = Uri.https('shared.example');
    var active = 0;
    var maxActive = 0;
    Future<void> hit() async {
      active++;
      maxActive = active > maxActive ? active : maxActive;
      await Future<void>.delayed(const Duration(milliseconds: 30));
      active--;
    }

    await Future.wait([
      queueA.run(host, hit),
      queueB.run(host, hit),
      queueA.run(Uri.https('other.example'), hit),
    ]);
    expect(maxActive, 2, reason: 'same host serial, other host parallel');
  });

  test('a stopped job drains queued requests without starting them', () async {
    var stopped = false;
    final queue = ScrapeHttpQueue(isStopped: () => stopped, concurrency: 1);
    final host = Uri.https('one.example');
    final pending = Completer<void>();
    final first = queue.run(host, () => pending.future);
    final queued = queue.run(host, () async => fail('Dispatch after stop'));
    final check = expectLater(queued, throwsA(isA<ScrapeRequestStopped>()));
    stopped = true;
    pending.complete();
    await first;
    await check;
  });
}
