import 'package:avaca/services/avbase/avbase_client.dart';
import 'package:avaca/services/avbase/avbase_transport.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'uses direct talent route and continues through AvBase pagination',
    () async {
      final transport = _FakeAvBaseTransport();
      final client = AvBaseClient(transport: transport, maxPages: 3);

      final search = await client.searchActresses('石川澪');
      final firstPage = await client.fetchActressPage(search.single.uri);
      final pageProgress = <(int, int, int)>[];
      final collection = await client.fetchAllActressWorks(
        search.single.uri,
        firstPage: firstPage,
        onProgress: (current, total, discovered) =>
            pageProgress.add((current, total, discovered)),
      );

      expect(search.single.uri.path, '/talents/${Uri.encodeComponent('石川澪')}');
      expect(collection.works.map((work) => work.code), [
        'MIZD-549',
        'MIZD-550',
      ]);
      expect(collection.issues, isEmpty);
      expect(pageProgress, [(1, 2, 1), (2, 2, 2)]);
      expect(
        transport.requests.any((uri) => uri.queryParameters['page'] == '1'),
        isTrue,
      );
      // Search already downloaded the actress page; fetching it again
      // must reuse that body instead of a second identical GET.
      expect(
        transport.requests
            .where((uri) => uri.path.startsWith('/talents/'))
            .length,
        2,
        reason: 'search page + page 2 only',
      );
    },
  );

  test('tracking early stop skips remaining AvBase pages', () async {
    final transport = _FakeAvBaseTransport();
    final client = AvBaseClient(transport: transport, maxPages: 3);
    final search = await client.searchActresses('石川澪');
    final firstPage = await client.fetchActressPage(search.single.uri);
    final requestsBefore = transport.requests.length;

    final collection = await client.fetchAllActressWorks(
      search.single.uri,
      firstPage: firstPage,
      // First page (MIZD-549) is all known: page 2 must not be fetched.
      shouldStopAfterPage: (pageWorks) =>
          pageWorks.every((work) => work.code == 'MIZD-549'),
    );

    expect(collection.works.map((work) => work.code), ['MIZD-549']);
    expect(transport.requests.length, requestsBefore);
  });

  test(
    'falls back to an exact search when the direct page does not match',
    () async {
      final transport = _FakeAvBaseTransport();
      final client = AvBaseClient(transport: transport);

      final details = await client.fetchWorkDetailsByCode('SETH-012');

      expect(details.code, 'SETH-012');
      expect(transport.requests[0].path, '/works/SETH-012');
      expect(transport.requests[1].path, '/works');
      expect(transport.requests[1].queryParameters['q'], 'SETH-012');
      expect(transport.requests[2].path, '/works/sodcreate:SETH-012');
    },
  );

  test(
    'uses one request for a direct work page with matching canonical metadata',
    () async {
      final transport = _FakeAvBaseTransport();
      final client = AvBaseClient(transport: transport);
      final details = await client.fetchWorkDetailsByCode('SONE-561');

      expect(details.code, 'SONE-561');
      expect(transport.requests.single.path, '/works/SONE-561');
    },
  );
}

final class _FakeAvBaseTransport implements AvBaseTransport {
  final requests = <Uri>[];

  @override
  Future<String> get(Uri uri) async {
    requests.add(uri);
    if (uri.path == '/works/SONE-561') {
      return '<link rel="canonical" href="https://www.avbase.net/works/SONE-561"><h1>作品名</h1>';
    }
    if (uri.path == '/works' && uri.queryParameters['q'] == 'SETH-012') {
      return '<a href="/works/sodcreate:SETH-012">SETH-012</a>';
    }
    if (uri.path == '/works/sodcreate:SETH-012') {
      return '''
        <html><body><h1>SETH-012 制服限定</h1>
        <dl><dt>発売日</dt><dd>2024/06/17</dd></dl>
        </body></html>
      ''';
    }
    if (uri.queryParameters['page'] == '1') {
      return _talentPage(code: 'MIZD-550', pageLinks: '');
    }
    return _talentPage(
      code: 'MIZD-549',
      pageLinks: '<a href="?q=&page=0">0</a><a href="?q=&page=1">1</a>',
    );
  }

  String _talentPage({required String code, required String pageLinks}) {
    return '''
      <html><body>
        <h1>石川澪</h1>
        <div class="bg-background border border-light rounded-lg overflow-hidden h-full">
          <a data-slot="button" href="/works/$code">$code title</a>
        </div>
        $pageLinks
      </body></html>
    ''';
  }
}
