import 'package:avaca/models/scrape_source_settings.dart';
import 'package:avaca/models/scrape_exclusion_policy.dart';
import 'package:avaca/models/scrape_work_category.dart';
import 'package:avaca/models/work.dart';
import 'package:avaca/services/scrape/scrape_category_classifier.dart';
import 'package:avaca/services/scrape/scrape_classification_context.dart';
import 'package:avaca/services/scrape/scrape_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('maps source-declared catalog tags to stable categories', () {
    final classification = ScrapeCategoryClassifier.classify(
      catalogEvidence: [
        const ScrapeCatalogWorkEvidence(
          source: ScrapeSourceId.avwiki,
          tags: ['VR専用'],
          series: '通常作品',
        ),
      ],
    );

    expect(classification.categories, contains(ScrapeWorkCategory.vr));
    expect(classification.sources, contains(ScrapeSourceId.avwiki));
  });

  test('uses detail genres and provenance tags as category evidence', () {
    final classification = ScrapeCategoryClassifier.classify(
      details: [
        const ScrapeWorkDetails(
          source: ScrapeSourceId.javbus,
          code: 'TEST-001',
          title: 'A title that does not define a category',
          genres: ['寫真'],
          provenanceFacts: ScrapeWorkProvenanceFacts(tags: ['共演']),
        ),
      ],
    );

    expect(
      classification.categories,
      containsAll([ScrapeWorkCategory.photo, ScrapeWorkCategory.multi]),
    );
  });

  test(
    'scene size neither overrides a single label nor establishes a multi work',
    () {
      for (final tag in ['3P', '4P', '3P・4P', '3P/4P']) {
        final scene = ScrapeCatalogWorkEvidence(
          source: ScrapeSourceId.avbase,
          tags: [tag],
        );
        final single = ScrapeCategoryClassifier.classify(
          catalogEvidence: [
            scene,
            const ScrapeCatalogWorkEvidence(
              source: ScrapeSourceId.avbase,
              tags: ['単体作品'],
            ),
          ],
        );
        expect(single.categories, {ScrapeWorkCategory.single}, reason: tag);
        expect(
          single.stateFor([ScrapeWorkCategory.single]),
          ScrapeCategoryEvidenceState.matched,
        );
        expect(
          single.stateFor([ScrapeWorkCategory.multi]),
          ScrapeCategoryEvidenceState.knownOther,
        );

        final sceneOnly = ScrapeCategoryClassifier.classify(
          catalogEvidence: [scene],
        );
        expect(
          sceneOnly.stateFor([ScrapeWorkCategory.multi]),
          ScrapeCategoryEvidenceState.unknown,
        );
      }
    },
  );

  test('a work is kept only when every confirmed category is selected', () {
    final classification = ScrapeCategoryClassifier.classify(
      details: [
        const ScrapeWorkDetails(
          source: ScrapeSourceId.javbus,
          code: 'TEST-001',
          title: 'Work',
          genres: ['単体作品', 'VR'],
        ),
      ],
    );

    for (final (selected, action) in const [
      (
        [ScrapeWorkCategory.single, ScrapeWorkCategory.vr],
        ScrapeFinalAction.keep,
      ),
      ([ScrapeWorkCategory.single], ScrapeFinalAction.exclude),
      ([ScrapeWorkCategory.vr], ScrapeFinalAction.exclude),
    ]) {
      final decision = ScrapeCategoryClassifier.decide(
        selectedCategories: selected,
        classification: classification,
      );
      expect(decision.finalAction, action);
      expect(decision.reviewRequired, isFalse);
    }
  });

  test('reports the unchecked VR type when retrospective is selected', () {
    final classification = ScrapeCategoryClassifier.classify(
      catalogEvidence: const [
        ScrapeCatalogWorkEvidence(
          source: ScrapeSourceId.avbase,
          tags: ['総集編', 'VR'],
        ),
      ],
    );
    final decision = ScrapeCategoryClassifier.decide(
      selectedCategories: const [ScrapeWorkCategory.retrospective],
      classification: classification,
    );
    expect(decision.finalAction, ScrapeFinalAction.exclude);
    expect(decision.reason, 'category_not_selected');
  });

  test('opposing work-level cast labels still require review', () {
    final classification = ScrapeCategoryClassifier.classify(
      catalogEvidence: const [
        ScrapeCatalogWorkEvidence(
          source: ScrapeSourceId.avbase,
          tags: ['単体作品'],
        ),
        ScrapeCatalogWorkEvidence(source: ScrapeSourceId.avwiki, tags: ['共演']),
      ],
    );
    final decision = ScrapeCategoryClassifier.decide(
      selectedCategories: [ScrapeWorkCategory.single, ScrapeWorkCategory.multi],
      classification: classification,
    );
    expect(decision.reviewRequired, isTrue);
    expect(decision.reason, 'category_evidence_conflict');
  });

  test('known non-selected categories are excluded', () {
    final classification = ScrapeCategoryClassifier.classify(
      details: [
        const ScrapeWorkDetails(
          source: ScrapeSourceId.javbus,
          code: 'TEST-001',
          title: 'Multi-performer work',
          genres: ['多人'],
        ),
      ],
    );

    final decision = ScrapeCategoryClassifier.decide(
      selectedCategories: const [ScrapeWorkCategory.single],
      classification: classification,
    );

    expect(decision.finalAction, ScrapeFinalAction.exclude);
    expect(decision.reason, 'category_not_selected');
  });

  test(
    'unknown works are kept for review and are not inferred from code or count',
    () {
      final classification = ScrapeCategoryClassifier.classify(
        details: [
          const ScrapeWorkDetails(
            source: ScrapeSourceId.javbus,
            code: 'VR-001',
            title: 'VR title',
            performerCount: 2,
          ),
        ],
      );

      final decision = ScrapeCategoryClassifier.decide(
        selectedCategories: const [ScrapeWorkCategory.vr],
        classification: classification,
      );

      expect(classification.categories, isEmpty);
      expect(decision.finalAction, ScrapeFinalAction.keepReview);
      expect(decision.reason, 'category_unresolved');
      expect(decision.toMetadata()['categoryPolicyVersion'], 'category-v5');
    },
  );

  test(
    'reused material takes precedence over cast and co-performance tags',
    () {
      const roster = [
        WorkPerformer(name: '出演者 A'),
        WorkPerformer(name: '出演者 B'),
      ];
      for (final facts in const [
        ScrapeWorkProvenanceFacts(includedWorks: ['CAST-010']),
        ScrapeWorkProvenanceFacts(oldMaterialWithNewBonus: true),
      ]) {
        final classification = ScrapeCategoryClassifier.classify(
          details: [
            ScrapeWorkDetails(
              source: ScrapeSourceId.avbase,
              code: 'CAST-001',
              title: '作品',
              performers: roster,
              provenanceFacts: facts,
            ),
            const ScrapeWorkDetails(
              source: ScrapeSourceId.avwiki,
              code: 'CAST-001',
              title: '作品',
              genres: ['共演', '単体作品', '3P・4P'],
              performers: roster,
            ),
          ],
        );
        expect(classification.categories, {ScrapeWorkCategory.retrospective});
        final decision = ScrapeCategoryClassifier.decide(
          selectedCategories: [
            ScrapeWorkCategory.single,
            ScrapeWorkCategory.multi,
          ],
          classification: classification,
        );
        expect(decision.finalAction, ScrapeFinalAction.exclude);
        expect(decision.reason, 'category_retrospective_not_selected');
      }
    },
  );

  test(
    'an unchecked VR tag excludes the work even if its cast is unverified',
    () {
      const roster = [
        WorkPerformer(name: '出演者 A'),
        WorkPerformer(name: '出演者 B'),
      ];
      for (final (otherCode, facts) in const [
        ('CAST-001', ScrapeWorkProvenanceFacts()),
        (
          'CAST-002',
          ScrapeWorkProvenanceFacts(explicitOriginalProduction: true),
        ),
      ]) {
        final classification = ScrapeCategoryClassifier.classify(
          details: [
            const ScrapeWorkDetails(
              source: ScrapeSourceId.avbase,
              code: 'CAST-001',
              title: '作品',
              genres: ['VR'],
              performers: roster,
            ),
            ScrapeWorkDetails(
              source: ScrapeSourceId.avwiki,
              code: otherCode,
              title: '作品',
              performers: roster,
              provenanceFacts: facts,
            ),
          ],
        );
        expect(classification.categories, {ScrapeWorkCategory.vr});
        expect(
          ScrapeCategoryClassifier.decide(
            selectedCategories: [ScrapeWorkCategory.multi],
            classification: classification,
          ).finalAction,
          ScrapeFinalAction.exclude,
        );
      }
    },
  );

  test(
    'classifies single only when both sources name the same original performer',
    () {
      for (final (otherName, expected) in [
        ('出演者 A', {ScrapeWorkCategory.single}),
        ('出演者 B', <ScrapeWorkCategory>{}),
      ]) {
        final classification = ScrapeCategoryClassifier.classify(
          details: [
            const ScrapeWorkDetails(
              source: ScrapeSourceId.avbase,
              code: 'CAST-001',
              title: '作品',
              performers: [WorkPerformer(name: '出演者 A')],
              provenanceFacts: ScrapeWorkProvenanceFacts(
                explicitOriginalProduction: true,
              ),
            ),
            ScrapeWorkDetails(
              source: ScrapeSourceId.avwiki,
              code: 'CAST-001',
              title: '作品',
              performers: [WorkPerformer(name: otherName)],
            ),
          ],
        );
        expect(classification.categories, expected);
      }
    },
  );

  test(
    'checks matching product metadata before reconciling catalog rosters',
    () {
      const target = WorkPerformer(name: '出演者 A');
      const other = WorkPerformer(name: '出演者 B');
      const stageName = WorkPerformer(name: '別名 B');
      ScrapeWorkDetails detail(
        ScrapeSourceId source,
        List<WorkPerformer> cast, {
        String token = 'cast001',
        List<String> olderWorks = const [],
      }) => ScrapeWorkDetails(
        source: source,
        code: 'CAST-001',
        title: '作品',
        studio: '制作会社',
        releaseDate: '2026-01-01',
        performers: cast,
        originalImageEvidenceUris: [
          Uri.https('pics.dmm.co.jp', '/digital/video/$token/${token}pl.jpg'),
        ],
        provenanceFacts: ScrapeWorkProvenanceFacts(includedWorks: olderWorks),
      );

      for (final (left, right, category) in [
        ([target], [target], ScrapeWorkCategory.single),
        ([target, other], [target], ScrapeWorkCategory.multi),
        ([target, other], [target, stageName], ScrapeWorkCategory.multi),
      ]) {
        final classification = ScrapeCategoryClassifier.classify(
          details: [
            detail(ScrapeSourceId.avbase, left),
            detail(ScrapeSourceId.avwiki, right),
          ],
        );
        expect(classification.categories, {category});
      }

      expect(
        ScrapeCategoryClassifier.classify(
          details: [
            detail(ScrapeSourceId.avbase, [target, other]),
            detail(ScrapeSourceId.avwiki, [target, other], token: 'h_1cast001'),
          ],
        ).categories,
        isEmpty,
      );
      expect(
        ScrapeCategoryClassifier.classify(
          details: [
            detail(
              ScrapeSourceId.avbase,
              [target, other],
              olderWorks: ['OLD-001'],
            ),
            detail(ScrapeSourceId.avwiki, [target, other]),
          ],
        ).categories,
        {ScrapeWorkCategory.retrospective},
      );
    },
  );

  test('recognizes a verified photo product line with sparse catalog tags', () {
    final cover = Uri.https(
      'pics.dmm.co.jp',
      '/digital/video/h_706naac00011b/h_706naac00011bpl.jpg',
    );
    final album = ScrapeWorkDetails(
      source: ScrapeSourceId.avwiki,
      code: 'NAAC-011B',
      title: 'Best naked 01',
      studio: 'INTEC Inc',
      publisher: 'Naked Actress（INTEC Inc）',
      series: 'Best naked',
      performers: const [WorkPerformer(name: '出演者 A')],
      originalImageEvidenceUris: [cover],
    );
    expect(ScrapeCategoryClassifier.classify(details: [album]).categories, {
      ScrapeWorkCategory.photo,
    });
    expect(
      ScrapeCategoryClassifier.classify(
        details: [album.copyWith(originalImageEvidenceUris: const [])],
      ).categories,
      isEmpty,
    );
    expect(
      ScrapeCategoryClassifier.classify(
        details: [album],
        context: const ScrapeClassificationContext(targetActressName: '別の出演者'),
      ).categories,
      isEmpty,
    );
  });

  test('no selected category disables the whitelist', () {
    final classification = ScrapeCategoryClassifier.classify(
      details: [
        const ScrapeWorkDetails(
          source: ScrapeSourceId.javbus,
          code: 'TEST-001',
          title: 'Unclassified work',
        ),
      ],
    );

    final decision = ScrapeCategoryClassifier.decide(
      selectedCategories: const [],
      classification: classification,
    );

    expect(decision.finalAction, ScrapeFinalAction.keep);
    expect(decision.reason, 'category_filter_disabled');
  });
}
