import '../../models/scrape_work_category.dart';
import '../../models/scrape_exclusion_policy.dart';
import '../../models/scrape_rules.dart';
import '../../models/scrape_source_settings.dart';
import '../javbus/official_cover_evidence.dart';
import '../scrape_exclusion_policy_evaluator.dart';
import 'provenance_semantics.dart';
import 'scrape_classification_context.dart';
import 'scrape_models.dart';
import 'work_identity.dart';

enum ScrapeCategoryEvidenceState { matched, knownOther, unknown }

final class ScrapeCategoryClassification {
  ScrapeCategoryClassification({
    required Set<ScrapeWorkCategory> categories,
    required List<String> observedTokens,
    required Set<ScrapeSourceId> sources,
    this.reviewReason = 'category_unresolved',
  }) : categories = Set.unmodifiable(categories),
       observedTokens = List.unmodifiable(observedTokens),
       sources = Set.unmodifiable(sources);

  final Set<ScrapeWorkCategory> categories;
  final List<String> observedTokens;
  final Set<ScrapeSourceId> sources;
  final String reviewReason;

  ScrapeCategoryEvidenceState stateFor(Iterable<ScrapeWorkCategory> selected) {
    final selectedSet = selected.toSet();
    if (selectedSet.isEmpty) return ScrapeCategoryEvidenceState.matched;
    if (!selectedSet.containsAll(categories)) {
      return ScrapeCategoryEvidenceState.knownOther;
    }
    return categories.isEmpty || reviewReason != 'category_unresolved'
        ? ScrapeCategoryEvidenceState.unknown
        : ScrapeCategoryEvidenceState.matched;
  }
}

final class ScrapeCategoryDecision {
  const ScrapeCategoryDecision({
    required this.finalAction,
    required this.evidenceState,
    required this.reasonCodes,
    required this.matchedCategories,
    required this.observedCategories,
    required this.evidenceSources,
  });

  final ScrapeFinalAction finalAction;
  final ScrapeCategoryEvidenceState evidenceState;
  final List<String> reasonCodes;
  final List<ScrapeWorkCategory> matchedCategories;
  final List<ScrapeWorkCategory> observedCategories;
  final List<ScrapeSourceId> evidenceSources;

  bool get reviewRequired => finalAction == ScrapeFinalAction.keepReview;

  String get reason => reasonCodes.join(',');

  Map<String, Object?> toMetadata() => {
    'categoryPolicyVersion': ScrapeCategoryClassifier.version,
    'categoryEvidenceState': evidenceState.name,
    'categoryReasons': reasonCodes,
    'matchedCategories': matchedCategories
        .map((category) => category.storageValue)
        .toList(growable: false),
    'observedCategories': observedCategories
        .map((category) => category.storageValue)
        .toList(growable: false),
    'categoryEvidenceSources': evidenceSources
        .map((source) => source.storageValue)
        .toList(growable: false),
  };
}

/// Maps source-declared metadata and corroborated production facts to the
/// user-facing scrape categories.
final class ScrapeCategoryClassifier {
  const ScrapeCategoryClassifier._();

  static const version = 'category-v5';

  static const _castCategories = {
    ScrapeWorkCategory.single,
    ScrapeWorkCategory.multi,
  };

  static final _provenance = ScrapeExclusionPolicyEvaluator(
    ScrapePolicySnapshot.current(
      rules: ScrapeRules.builtin,
      exactAllows: const [],
    ),
  );

  static const catalogSources = <ScrapeSourceId>{
    ScrapeSourceId.avbase,
    ScrapeSourceId.avwiki,
  };

  static const detailSources = <ScrapeSourceId>{
    ScrapeSourceId.javbus,
    ScrapeSourceId.avbase,
    ScrapeSourceId.avwiki,
  };

  static const _aliases = <ScrapeWorkCategory, List<String>>{
    ScrapeWorkCategory.single: ['単体作品', '單體作品', '単体', '單體', 'solo', 'single'],
    // Scene-size tags such as 3P・4P do not describe the work's credited cast.
    ScrapeWorkCategory.multi: [
      '複数',
      '複数人',
      '多人数',
      '多人',
      '共演',
      'multi',
      'co-performance',
    ],
    ScrapeWorkCategory.photo: [
      '写真',
      '写真集',
      '寫真',
      '寫真集',
      'photo',
      'photobook',
      'グラビア',
      'イメージビデオ',
      'アイドルイメージビデオ',
    ],
    ScrapeWorkCategory.retrospective: [
      'best',
      'ベスト',
      'ベスト・総集編',
      '総集編',
      '回顧',
      'collection',
      'compilation',
      'anthology',
      '作品集',
    ],
    ScrapeWorkCategory.vr: ['vr', 'vr専用', 'vr作品', 'ハイクオリティvr'],
  };

  static ScrapeCategoryClassification classify({
    Iterable<ScrapeCatalogWorkEvidence> catalogEvidence = const [],
    Iterable<ScrapeWorkDetails> details = const [],
    ScrapeClassificationContext? context,
  }) {
    final workDetails = details.toList(growable: false);
    final catalog = catalogEvidence.toSet();
    final categories = <ScrapeWorkCategory>{};
    final observedTokens = <String>[];
    final observedTokenKeys = <String>{};
    final sources = <ScrapeSourceId>{};
    final photoProductSources = <ScrapeSourceId>{};
    final targetNames =
        context?.normalizedTargetNames.toSet() ?? const <String>{};

    void inspect(ScrapeSourceId source, Iterable<String> values) {
      final tokens = values
          .map(_cleanToken)
          .where((value) => value.isNotEmpty)
          .toList(growable: false);
      if (tokens.isEmpty) return;
      sources.add(source);
      for (final token in tokens) {
        final key = _tokenKey(token);
        if (key.isNotEmpty && observedTokenKeys.add(key)) {
          observedTokens.add(token);
        }
        for (final entry in _aliases.entries) {
          if (_matchesCategory(entry.key, token)) {
            categories.add(entry.key);
          }
        }
      }
    }

    for (final detail in workDetails) {
      catalog.addAll(detail.catalogEvidence);
      final facts = detail.provenanceFacts;
      if (_isVerifiedPhotoProduct(detail, targetNames)) {
        photoProductSources.add(detail.source);
        sources.add(detail.source);
        categories.add(ScrapeWorkCategory.photo);
      }
      inspect(detail.source, [
        ...detail.genres,
        ...facts.genres,
        ...facts.tags,
      ]);
    }
    for (final evidence in catalog) {
      inspect(evidence.source, [...evidence.tags]);
    }

    final detailCatalog = workDetails
        .expand((detail) => detail.catalogEvidence)
        .toSet();
    final provenance = _provenance
        .evaluate(
          code:
              workDetails.firstOrNull?.code ?? catalog.firstOrNull?.code ?? '',
          details: workDetails,
          catalogEvidence: catalog.difference(detailCatalog),
          classificationContext: context,
        )
        .evidence;
    final reuse = provenance.where(
      (item) =>
          item.polarity == ScrapeEvidencePolarity.supportsCompilation &&
          item.strength != ScrapeEvidenceStrength.weak &&
          item.field != 'product_identity' &&
          !(item.ruleId == 'semantic_target_actress_best' &&
              photoProductSources.contains(item.source)),
    );
    final derived =
        reuse.any((item) => item.strength == ScrapeEvidenceStrength.strong) ||
        categories.contains(ScrapeWorkCategory.retrospective);
    final original = provenance.where(
      (item) =>
          item.polarity == ScrapeEvidencePolarity.supportsOriginalWork &&
          item.strength == ScrapeEvidenceStrength.strong,
    );
    sources.addAll(reuse.map((item) => item.source));
    sources.addAll(original.map((item) => item.source));
    final inferred = derived || reuse.isNotEmpty
        ? <ScrapeWorkCategory>{}
        : _classifyCast(workDetails, original.isNotEmpty, sources);
    final conflictingCast =
        {...categories.where(_castCategories.contains), ...inferred}.length > 1;
    var reviewReason = 'category_unresolved';
    if (derived || reuse.isNotEmpty || conflictingCast) {
      categories.removeAll(_castCategories);
      if (derived && original.isEmpty) {
        categories.add(ScrapeWorkCategory.retrospective);
      } else {
        categories.remove(ScrapeWorkCategory.retrospective);
        reviewReason = derived || conflictingCast
            ? 'category_evidence_conflict'
            : 'category_reuse_suspected';
      }
    } else {
      categories.addAll(inferred);
    }

    return ScrapeCategoryClassification(
      categories: categories,
      observedTokens: observedTokens,
      sources: sources,
      reviewReason: reviewReason,
    );
  }

  static Set<ScrapeWorkCategory> _classifyCast(
    List<ScrapeWorkDetails> details,
    bool hasOriginalProduction,
    Set<ScrapeSourceId> sources,
  ) {
    if (details.length < 2) return {};
    final categories = <ScrapeWorkCategory>{};
    final rosters = [
      for (final detail in details)
        (
          detail: detail,
          product: officialCoverPair(
            detail.code,
            detail.originalImageEvidenceUris,
          )?.detail,
          names: (detail.performers ?? const [])
              .map(
                (person) => ScrapeProvenanceSemantics.normalize(
                  person.name,
                ).replaceAll(' ', ''),
              )
              .where(
                (name) =>
                    name.isNotEmpty &&
                    !const {
                      'n/a',
                      'unknown',
                      '不明',
                      '素人',
                      '未公開',
                      '非公開',
                    }.contains(name),
              )
              .toSet(),
        ),
    ];
    for (final (index, left) in rosters.indexed) {
      for (final right in rosters.skip(index + 1)) {
        if (left.detail.source == right.detail.source ||
            scrapeWorkIdentityKeyForDetails(left.detail) !=
                scrapeWorkIdentityKeyForDetails(right.detail) ||
            (left.product != null &&
                right.product != null &&
                left.product != right.product)) {
          continue;
        }
        final shared = left.names.intersection(right.names);
        final smallerRoster = left.names.length < right.names.length
            ? left.names
            : right.names;
        final corroboratedCatalog =
            left.product != null &&
            left.product == right.product &&
            catalogSources.contains(left.detail.source) &&
            catalogSources.contains(right.detail.source) &&
            shared.isNotEmpty &&
            _haveMatchingCatalogMetadata(left.detail, right.detail);
        final verifiedMulti =
            shared.length >= 2 &&
            (hasOriginalProduction ||
                (_isVerifiedCoPerformanceSeries(left.detail) &&
                    _isVerifiedCoPerformanceSeries(right.detail)));
        final corroboratedMulti =
            corroboratedCatalog &&
            (smallerRoster.length >= 2 ||
                (shared.length == smallerRoster.length &&
                    left.names.length != right.names.length));
        if (verifiedMulti || corroboratedMulti) {
          categories.add(ScrapeWorkCategory.multi);
        } else if ((hasOriginalProduction || corroboratedCatalog) &&
            shared.length == 1 &&
            left.names.length == 1 &&
            right.names.length == 1) {
          categories.add(ScrapeWorkCategory.single);
        } else {
          continue;
        }
        sources.addAll([left.detail.source, right.detail.source]);
      }
    }
    return categories;
  }

  static bool _haveMatchingCatalogMetadata(
    ScrapeWorkDetails left,
    ScrapeWorkDetails right,
  ) {
    final maker = ScrapeProvenanceSemantics.normalize(left.studio ?? '');
    if (maker.isEmpty ||
        maker != ScrapeProvenanceSemantics.normalize(right.studio ?? '')) {
      return false;
    }
    final series = ScrapeProvenanceSemantics.normalize(left.series ?? '');
    return (series.isNotEmpty &&
            series ==
                ScrapeProvenanceSemantics.normalize(right.series ?? '')) ||
        (left.releaseDate?.isNotEmpty == true &&
            left.releaseDate == right.releaseDate) ||
        (scrapeTitleIdentity(left.title).isUsable &&
            scrapeTitleIdentity(left.title).key ==
                scrapeTitleIdentity(right.title).key);
  }

  static bool _isVerifiedPhotoProduct(
    ScrapeWorkDetails detail,
    Set<String> targetNames,
  ) {
    if (!catalogSources.contains(detail.source)) return false;
    final maker = ScrapeProvenanceSemantics.normalize(detail.studio ?? '');
    final label = ScrapeProvenanceSemantics.normalize(
      detail.publisher ?? '',
    ).split('(').first.trim();
    final series = ScrapeProvenanceSemantics.normalize(detail.series ?? '');
    final photoLine = switch ((maker, label, series)) {
      ('intec inc', 'naked actress', 'best naked') => true,
      ('ファインピクチャーズ' || 'fine pictures', 'shooting star', 'etoile') => true,
      _ => false,
    };
    if (!photoLine ||
        officialCoverPair(detail.code, detail.originalImageEvidenceUris) ==
            null) {
      return false;
    }
    // Some catalog works use the same printed code for different products.
    return targetNames.isEmpty ||
        (detail.performers?.any(
              (person) => targetNames.contains(
                ScrapeProvenanceSemantics.normalize(person.name),
              ),
            ) ??
            false);
  }

  static bool _isVerifiedCoPerformanceSeries(ScrapeWorkDetails detail) =>
      (detail.source == ScrapeSourceId.avbase ||
          detail.source == ScrapeSourceId.avwiki) &&
      ScrapeProvenanceSemantics.normalize(detail.series ?? '') ==
          'エスワン20周年記念豪華タッグ作品' &&
      [detail.studio, detail.publisher].whereType<String>().any(
        (value) => const {
          'エスワン ナンバーワンスタイル',
          'エスワン',
          's1 no.1 style',
          's1 no. 1 style',
        }.contains(ScrapeProvenanceSemantics.normalize(value)),
      );

  static ScrapeCategoryDecision decide({
    required Iterable<ScrapeWorkCategory> selectedCategories,
    required ScrapeCategoryClassification classification,
    bool evidenceUnavailable = false,
  }) {
    final selected = selectedCategories.toSet();
    if (selected.isEmpty) {
      return ScrapeCategoryDecision(
        finalAction: ScrapeFinalAction.keep,
        evidenceState: ScrapeCategoryEvidenceState.matched,
        reasonCodes: const ['category_filter_disabled'],
        matchedCategories: const [],
        observedCategories: classification.categories.toList(growable: false),
        evidenceSources: classification.sources.toList(growable: false),
      );
    }

    final matched = classification.categories
        .where(selected.contains)
        .toList(growable: false);
    final state = classification.stateFor(selected);
    final action = switch (state) {
      ScrapeCategoryEvidenceState.matched => ScrapeFinalAction.keep,
      ScrapeCategoryEvidenceState.knownOther => ScrapeFinalAction.exclude,
      ScrapeCategoryEvidenceState.unknown => ScrapeFinalAction.keepReview,
    };
    final reason = switch (state) {
      ScrapeCategoryEvidenceState.matched => 'category_match',
      ScrapeCategoryEvidenceState.knownOther =>
        !selected.contains(ScrapeWorkCategory.retrospective) &&
                classification.categories.contains(
                  ScrapeWorkCategory.retrospective,
                )
            ? 'category_retrospective_not_selected'
            : 'category_not_selected',
      ScrapeCategoryEvidenceState.unknown =>
        evidenceUnavailable &&
                classification.reviewReason == 'category_unresolved'
            ? 'category_source_unavailable'
            : classification.reviewReason,
    };
    return ScrapeCategoryDecision(
      finalAction: action,
      evidenceState: state,
      reasonCodes: [reason],
      matchedCategories: matched,
      observedCategories: classification.categories.toList(growable: false),
      evidenceSources: classification.sources.toList(growable: false),
    );
  }

  /// A keep decision can change if another source confirms an unchecked type.
  static bool shouldCheckOtherSources(
    ScrapeCategoryDecision decision,
    Iterable<ScrapeWorkCategory> selectedCategories,
  ) =>
      decision.reviewRequired ||
      (decision.finalAction == ScrapeFinalAction.keep &&
          selectedCategories.isNotEmpty &&
          selectedCategories.toSet().length < ScrapeWorkCategory.values.length);

  static bool _matchesCategory(ScrapeWorkCategory category, String raw) {
    final value = _tokenKey(raw);
    if (value.isEmpty) return false;
    for (final alias in _aliases[category]!) {
      final aliasKey = _tokenKey(alias);
      if (aliasKey.isEmpty) continue;
      if (category == ScrapeWorkCategory.vr && aliasKey == 'vr') {
        if (RegExp(
          r'(^|[^a-z0-9])vr([^a-z0-9]|$)',
          caseSensitive: false,
        ).hasMatch(raw)) {
          return true;
        }
        continue;
      }
      if (value == aliasKey) return true;
    }
    return false;
  }

  static String _cleanToken(String value) => value.trim();

  static String _tokenKey(String value) {
    return value
        .trim()
        .toLowerCase()
        .replaceAll('　', '')
        .replaceAll(RegExp(r'[\s_・·／/|,，、:：()（）\[\]【】]+'), '');
  }
}
