import 'package:avaca/services/avbase/avbase_html_parser.dart';
import 'package:avaca/services/avwiki/avwiki_html_parser.dart';
import 'package:avaca/services/javbus/official_cover_evidence.dart';
import 'package:avaca/services/javbus/prefix_route_repository.dart';
import 'package:avaca/services/javbus/work_image_downloader.dart';
import 'package:avaca/services/javbus/work_image_learned_route.dart';
import 'package:avaca/services/javbus/work_image_policy.dart';
import 'package:avaca/services/javbus/work_image_route_resolver.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;

void main() {
  const parser = WorkImageEvidenceRouteParser();

  for (final (code, product) in [
    ('NAAC-043B', 'h_706naac00043b'),
    ('NAAC-029B', 'h_706naac00029b'),
    ('SS-112', 'h_1231ss00112'),
    ('SS-092', 'h_1231ss00092'),
  ]) {
    test('downloads the official pair for $code without guessing a maker', () async {
      final link = Uri.https('al.fanza.co.jp', '/', {
        'lurl': 'https://video.dmm.co.jp/av/content/?id=$product',
      });
      final img =
          'https://pics.dmm.co.jp/digital/video/$product/${product}pl.jpg?f=webp';
      final references = '<a href="$link">FANZA</a><img data-src="$img">';
      final List<Uri> evidence;
      if (code.startsWith('NAAC-')) {
        evidence = AvWikiHtmlParser()
            .parseWorkPage(
              '<main><article><h1>作品</h1><dl class="dltable"><dt>メーカー品番</dt>'
              '<dd>$code</dd></dl>$references</article></main>',
              pageUri: Uri.https('av-wiki.net', '/${code.toLowerCase()}/'),
            )
            .originalImageEvidenceUris;
      } else {
        evidence = AvBaseHtmlParser()
            .parseWorkPage(
              '<h1>作品</h1>$references',
              pageUri: Uri.https('www.avbase.net', '/works/finepictures:$code'),
            )
            .originalImageEvidenceUris;
      }
      final bytes = image.encodePng(image.Image(width: 300, height: 450));
      final transport = _FakeBinaryTransport([
        BinaryResponse(statusCode: 200, bodyBytes: bytes),
        BinaryResponse(statusCode: 200, bodyBytes: bytes),
      ]);
      final downloader = WorkImageDownloader(transport: transport);
      for (final variant in WorkImageVariant.values) {
        await downloader.fetch(
          code: code,
          originalImageEvidenceUris: evidence,
          variant: variant,
        );
      }
      expect(transport.requested.map((uri) => uri.toString()), [
        'https://awsimgsrc.dmm.co.jp/pics_dig/digital/video/$product/${product}ps.jpg',
        'https://awsimgsrc.dmm.co.jp/pics_dig/digital/video/$product/${product}pl.jpg',
      ]);
    });
  }

  test('rejects same-number SS ambiguity and mismatched EX editions', () async {
    Uri cover(String id) => Uri.https(
      'awsimgsrc.dmm.co.jp',
      '/pics_dig/digital/video/$id/${id}pl.jpg',
    );
    expect(officialCoverPair('SS-112', [cover('h_1231ss00112ex')]), isNull);
    expect(officialCoverPair('SS-112EX', [cover('h_1231ss00112')]), isNull);
    final transport = _FakeBinaryTransport([]);
    await expectLater(
      WorkImageDownloader(transport: transport).fetch(
        code: 'SS-112',
        variant: WorkImageVariant.card,
        originalImageEvidenceUris: [
          cover('h_1231ss00112'),
          cover('h_113ss00112'),
        ],
      ),
      throwsA(isA<WorkImageDownloadException>()),
    );
    expect(transport.requested, isEmpty);
    final exact = officialCoverEvidence('SS-112', [
      'https://video.dmm.co.jp/av/content/?id=h_1231ss00112',
      cover('h_113ss00112').toString(),
    ]);
    expect(exact, cover('h_1231ss00112'));
  });

  test('parses the NAAC DMM evidence into a safe ps/pl descriptor', () {
    final descriptor = parser.parse(
      evidenceUri: Uri.parse(
        'https://awsimgsrc.dmm.co.jp/pics_dig/digital/video/'
        'h_706naac00043b/h_706naac00043bjp-1.jpg',
      ),
      code: 'NAAC-043',
    );

    expect(descriptor, isNotNull);
    final urls = const WorkImagePolicy().urlsForLearnedDescriptor(
      code: 'NAAC-043',
      descriptor: descriptor!,
    );
    expect(
      urls.card.toString(),
      'https://awsimgsrc.dmm.co.jp/pics_dig/digital/video/'
      'h_706naac00043b/h_706naac00043bps.jpg',
    );
    expect(
      urls.detail.toString(),
      'https://awsimgsrc.dmm.co.jp/pics_dig/digital/video/'
      'h_706naac00043b/h_706naac00043bpl.jpg',
    );
    expect(
      isApprovedGeneratedLearnedWorkImageUri(
        uri: urls.card,
        code: 'NAAC-043',
        descriptor: descriptor,
        variant: WorkImageVariant.card,
      ),
      isTrue,
    );
  });

  test('accepts a second work with the same proven template', () {
    final first = parser.parse(
      evidenceUri: Uri.parse(
        'https://pics.dmm.co.jp/digital/video/'
        'h_706naac00043b/h_706naac00043bjp-1.jpg',
      ),
      code: 'NAAC-043',
    );
    final second = parser.parse(
      evidenceUri: Uri.parse(
        'https://awsimgsrc.dmm.co.jp/pics_dig/digital/video/'
        'h_706naac00042b/h_706naac00042bjp-1.jpg',
      ),
      code: 'NAAC-042',
    );
    expect(first?.canonicalKey, second?.canonicalKey);
  });

  test('normalizes DMM pics and pics_dig evidence to the approved route', () {
    const expectedCard =
        'https://awsimgsrc.dmm.co.jp/pics_dig/digital/video/'
        'h_706naac00043b/h_706naac00043bps.jpg';
    const expectedDetail =
        'https://awsimgsrc.dmm.co.jp/pics_dig/digital/video/'
        'h_706naac00043b/h_706naac00043bpl.jpg';
    final evidenceUris = [
      Uri.parse(
        'https://pics.dmm.co.jp/digital/video/'
        'h_706naac00043b/h_706naac00043bjp-1.jpg',
      ),
      Uri.parse(
        'https://awsimgsrc.dmm.co.jp/pics/digital/video/'
        'h_706naac00043b/h_706naac00043bjp-1.jpg',
      ),
      Uri.parse(
        'https://awsimgsrc.dmm.co.jp/pics_dig/digital/video/'
        'h_706naac00043b/h_706naac00043bjp-1.jpg',
      ),
    ];

    for (final evidenceUri in evidenceUris) {
      final descriptor = parser.parse(
        evidenceUri: evidenceUri,
        code: 'NAAC-043',
      );
      expect(descriptor, isNotNull, reason: evidenceUri.toString());
      final urls = const WorkImagePolicy().urlsForLearnedDescriptor(
        code: 'NAAC-043',
        descriptor: descriptor!,
      );
      expect(urls.card.toString(), expectedCard);
      expect(urls.detail.toString(), expectedDetail);
    }
  });

  test('preserves source tokens whose visible code has a numeric prefix', () {
    final descriptor = parser.parse(
      evidenceUri: Uri.parse(
        'https://pics.dmm.co.jp/digital/video/'
        '55t2800621/55t2800621jp-1.jpg',
      ),
      code: 'T28-621',
    );

    expect(descriptor, isNotNull);
    final urls = const WorkImagePolicy().urlsForLearnedDescriptor(
      code: 'T28-621',
      descriptor: descriptor!,
    );
    expect(
      urls.card.toString(),
      'https://awsimgsrc.dmm.co.jp/pics_dig/digital/video/'
      '55t2800621/55t2800621ps.jpg',
    );
    expect(
      urls.detail.toString(),
      'https://awsimgsrc.dmm.co.jp/pics_dig/digital/video/'
      '55t2800621/55t2800621pl.jpg',
    );
  });

  test('parses paired MGStage pf/pb evidence', () {
    final descriptor = parser.parse(
      evidenceUri: Uri.parse(
        'https://image.mgstage.com/images/prestige/abf/183/'
        'pf_e_abf-183.jpg',
      ),
      code: 'ABF-183',
    );
    expect(descriptor?.variantMode, WorkImageLearnedVariantMode.mgstagePfPb);
    final urls = const WorkImagePolicy().urlsForLearnedDescriptor(
      code: 'ABF-183',
      descriptor: descriptor!,
    );
    expect(urls.card.toString(), contains('/pf_e_abf-183.jpg'));
    expect(urls.detail.toString(), contains('/pb_e_abf-183.jpg'));
  });

  test('rejects unsafe or unproven evidence', () {
    final cases = <Uri>[
      Uri.parse(
        'http://awsimgsrc.dmm.co.jp/pics_dig/digital/video/'
        'h_706naac00043b/h_706naac00043bjp-1.jpg',
      ),
      Uri.parse(
        'https://evil.example/pics_dig/digital/video/'
        'h_706naac00043b/h_706naac00043bjp-1.jpg',
      ),
      Uri.parse(
        'https://awsimgsrc.dmm.co.jp:8443/pics_dig/digital/video/'
        'h_706naac00043b/h_706naac00043bjp-1.jpg',
      ),
      Uri.parse(
        'https://pics.dmm.co.jp/pics_dig/digital/video/'
        'h_706naac00043b/h_706naac00043bjp-1.jpg',
      ),
      Uri.parse(
        'https://awsimgsrc.dmm.co.jp/digital/video/'
        'h_706naac00043b/h_706naac00043bjp-1.jpg',
      ),
      Uri.parse(
        'https://awsimgsrc.dmm.co.jp/pics_dig/digital/video/'
        'h_706naac00043b/other00043jp-1.jpg',
      ),
      Uri.parse(
        'https://awsimgsrc.dmm.co.jp/pics_dig/digital/video/'
        'h_706naac00043b/h_706naac00043bps.jpg?x=1',
      ),
      Uri.parse('https://www.javbus.com/images/naac-043.jpg'),
    ];
    for (final uri in cases) {
      expect(
        parser.parse(evidenceUri: uri, code: 'NAAC-043'),
        isNull,
        reason: uri.toString(),
      );
    }
  });

  test('learns an evidence route and reuses it for the next work', () async {
    final bytes = image.encodePng(image.Image(width: 300, height: 450));
    final repository = PrefixRouteRepository.inMemory();
    final firstTransport = _FakeBinaryTransport([
      BinaryResponse(statusCode: 200, bodyBytes: bytes),
    ]);
    await WorkImageDownloader(
      transport: firstTransport,
      routeRepository: repository,
    ).fetch(
      code: 'NAAC-043',
      originalImageEvidenceUris: [
        Uri.parse(
          'https://pics.dmm.co.jp/digital/video/'
          'h_706naac00043b/h_706naac00043bjp-1.jpg',
        ),
      ],
      variant: WorkImageVariant.card,
    );
    expect(firstTransport.requested.single.path, contains('h_706naac00043bps'));
    expect(repository.learnedRuleFor('naac'), isNotNull);
    expect(
      repository.learnedRuleFor('naac')!.candidates.single.successCount,
      1,
    );

    final secondTransport = _FakeBinaryTransport([
      BinaryResponse(statusCode: 200, bodyBytes: bytes),
    ]);
    await WorkImageDownloader(
      transport: secondTransport,
      routeRepository: repository,
    ).fetch(code: 'NAAC-042', variant: WorkImageVariant.detail);
    expect(secondTransport.requested.single.path, contains('h_706naac00042b'));
    expect(secondTransport.requested.single.path, endsWith('bpl.jpg'));
  });

  test(
    'persists learned descriptors separately from legacy Prefix rules',
    () async {
      final descriptor = parser.parse(
        evidenceUri: Uri.parse(
          'https://awsimgsrc.dmm.co.jp/pics_dig/digital/video/'
          'h_706naac00043b/h_706naac00043bjp-1.jpg',
        ),
        code: 'NAAC-043',
      )!;
      final repository = PrefixRouteRepository.inMemory();
      await repository.recordLearnedSuccess(
        prefix: 'NAAC',
        descriptor: descriptor,
        workCode: 'NAAC-043',
        evidenceUri: Uri.parse(
          'https://awsimgsrc.dmm.co.jp/pics_dig/digital/video/'
          'h_706naac00043b/h_706naac00043bjp-1.jpg',
        ),
      );
      final reloaded = PrefixRouteRepository.inMemory(
        initialJson: await repository.exportJson(),
        initialLearnedJson: await repository.exportLearnedJson(),
      );
      await reloaded.ensureLoaded();
      expect(reloaded.ruleFor('naac'), isNull);
      expect(reloaded.learnedRuleFor('naac'), isNotNull);
      expect(
        reloaded
            .learnedRuleFor('naac')!
            .candidates
            .single
            .descriptor
            .canonicalKey,
        descriptor.canonicalKey,
      );
    },
  );

  test(
    'promotes only after two distinct works and ignores stale completions',
    () async {
      final descriptor = parser.parse(
        evidenceUri: Uri.parse(
          'https://awsimgsrc.dmm.co.jp/pics_dig/digital/video/'
          'h_706naac00043b/h_706naac00043bjp-1.jpg',
        ),
        code: 'NAAC-043',
      )!;
      final repository = PrefixRouteRepository.inMemory();
      await repository.recordLearnedSuccess(
        prefix: 'NAAC',
        descriptor: descriptor,
        workCode: 'NAAC-043',
      );
      await repository.recordLearnedSuccess(
        prefix: 'NAAC',
        descriptor: descriptor,
        workCode: 'NAAC-043',
      );
      expect(
        repository.learnedRuleFor('naac')!.candidates.single.status,
        WorkImageLearnedCandidateStatus.provisional,
      );
      await repository.recordLearnedSuccess(
        prefix: 'NAAC',
        descriptor: descriptor,
        workCode: 'NAAC-042',
      );
      expect(
        repository.learnedRuleFor('naac')!.candidates.single.status,
        WorkImageLearnedCandidateStatus.verified,
      );

      final staleToken = repository.revisionTokenFor('naac');
      await repository.forget('naac');
      await repository.recordLearnedSuccess(
        prefix: 'NAAC',
        descriptor: descriptor,
        workCode: 'NAAC-041',
        expectedRevisionToken: staleToken,
      );
      expect(repository.learnedRuleFor('naac'), isNull);

      await repository.recordLearnedSuccess(
        prefix: 'NAAC',
        descriptor: descriptor,
        workCode: 'NAAC-043',
      );
      final clearToken = repository.revisionTokenFor('naac');
      await repository.clearAutomaticLearning();
      await repository.recordLearnedSuccess(
        prefix: 'NAAC',
        descriptor: descriptor,
        workCode: 'NAAC-040',
        expectedRevisionToken: clearToken,
      );
      expect(repository.learnedRuleFor('naac'), isNull);
    },
  );
  test('sample still evidence never becomes a cover route', () {
    for (final name in ['cap_e_0_abf-388.jpg', 'cap_e_12_abf-388.jpg']) {
      expect(
        parser.parse(
          evidenceUri: Uri.parse(
            'https://image.mgstage.com/images/prestige/abf/388/$name',
          ),
          code: 'ABF-388',
        ),
        isNull,
        reason: name,
      );
    }
  });

  test('a previously learned sample-still route is unusable', () {
    WorkImageTemplateSegment segment(String value) =>
        WorkImageTemplateSegment([WorkImageTemplatePart.literal(value)]);
    final descriptor = WorkImageLearnedRouteDescriptor(
      source: WorkImageLearnedRouteSource.mgstageImages,
      variantMode: WorkImageLearnedVariantMode.singleCover,
      cardPath: [
        segment('images'),
        segment('prestige'),
        WorkImageTemplateSegment([const WorkImageTemplatePart.prefix()]),
        WorkImageTemplateSegment([const WorkImageTemplatePart.number()]),
        WorkImageTemplateSegment([
          const WorkImageTemplatePart.literal('cap_e_0_'),
          const WorkImageTemplatePart.prefix(),
          const WorkImageTemplatePart.literal('-'),
          const WorkImageTemplatePart.number(),
          const WorkImageTemplatePart.literal('.jpg'),
        ]),
      ],
      detailPath: const [],
    );
    expect(descriptor.isSampleStillRoute, isTrue);
    final candidate = WorkImageLearnedRouteCandidate(
      descriptor: descriptor,
      successCount: 9,
      verifiedWorkCodes: const ['ABF-381', 'ABF-388'],
    );
    expect(candidate.isUsable, isFalse);
  });

  test('300MIUM covers use the prestigepremium family', () {
    final urls = const WorkImagePolicy().urlsForFamily(
      code: '300MIUM-1463',
      family: WorkImageNormalizationFamily.mgstagePrestigePremium,
    );
    expect(
      urls.card.toString(),
      'https://image.mgstage.com/images/prestigepremium/300mium/1463/'
      'pf_e_300mium-1463.jpg',
    );
    expect(
      urls.detail.toString(),
      'https://image.mgstage.com/images/prestigepremium/300mium/1463/'
      'pb_e_300mium-1463.jpg',
    );
    expect(
      workImagePrefixFamilyHints['MIUM'],
      WorkImageNormalizationFamily.mgstagePrestigePremium,
    );
    // Evidence from a 300MIUM page also parses into the paired route.
    final descriptor = parser.parse(
      evidenceUri: Uri.parse(
        'https://image.mgstage.com/images/prestigepremium/300mium/1463/'
        'pb_e_300mium-1463.jpg',
      ),
      code: '300MIUM-1463',
    );
    expect(descriptor?.variantMode, WorkImageLearnedVariantMode.mgstagePfPb);
    final learned = const WorkImagePolicy().urlsForLearnedDescriptor(
      code: '300MIUM-1468',
      descriptor: descriptor!,
    );
    expect(learned.card.toString(), contains('/300mium/1468/pf_e_300mium-1468.jpg'));
  });
}

final class _FakeBinaryTransport implements BinaryTransport {
  _FakeBinaryTransport(this.responses);

  final List<BinaryResponse> responses;
  final List<Uri> requested = [];

  @override
  Future<BinaryResponse> get(Uri uri) async {
    requested.add(uri);
    return responses[requested.length - 1];
  }
}
