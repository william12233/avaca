import 'package:avaca/models/scrape_source_settings.dart';
import 'package:avaca/models/scrape_exclusion_policy.dart';
import 'package:avaca/models/scrape_work_category.dart';
import 'package:avaca/models/work.dart';
import 'package:avaca/services/scrape/scrape_category_classifier.dart';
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
          provenanceFacts: ScrapeWorkProvenanceFacts(tags: ['3P']),
        ),
      ],
    );

    expect(
      classification.categories,
      containsAll([ScrapeWorkCategory.photo, ScrapeWorkCategory.multi]),
    );
  });

  test('selected categories use OR matching', () {
    final classification = ScrapeCategoryClassifier.classify(
      details: [
        const ScrapeWorkDetails(
          source: ScrapeSourceId.javbus,
          code: 'TEST-001',
          title: 'Photo work',
          genres: ['写真'],
        ),
      ],
    );

    final decision = ScrapeCategoryClassifier.decide(
      selectedCategories: const [
        ScrapeWorkCategory.single,
        ScrapeWorkCategory.photo,
      ],
      classification: classification,
    );

    expect(decision.finalAction, ScrapeFinalAction.keep);
    expect(decision.reason, 'category_match');
    expect(decision.reviewRequired, isFalse);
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
      expect(decision.toMetadata()['categoryPolicyVersion'], 'category-v2');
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
              genres: ['共演'],
              performers: roster,
            ),
          ],
        );
        expect(classification.categories, {ScrapeWorkCategory.retrospective});
        final decision = ScrapeCategoryClassifier.decide(
          selectedCategories: [ScrapeWorkCategory.multi],
          classification: classification,
        );
        expect(decision.finalAction, ScrapeFinalAction.exclude);
        expect(decision.reason, 'category_retrospective_not_selected');
      }
    },
  );

  test(
    'unverified cast evidence stays reviewable even with an explicit VR tag',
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
          ScrapeFinalAction.keepReview,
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
