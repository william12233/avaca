import 'dart:convert';

import 'scrape_exclusion_policy.dart';
import 'scrape_source_settings.dart';
import 'scrape_work_category.dart';

class WorkScrapeOptions {
  const WorkScrapeOptions({
    this.syncDetails = true,
    this.replaceActressImage = false,
    this.replaceActressImageByGroup,
    this.fillMissingOnly = true,
    this.retryWorkCodes = const [],
    this.scrapeAliases = false,
    this.selectedCategories = const [],
    this.trackingCheck = false,
    // These fields remain readable for old job snapshots. They are no longer
    // written by new settings and are not consulted by the scrape pipeline.
    this.autoExcludeDerivedWorks = true,
    this.exactAllows = const [],
    this.exactDenies = const [],
  });

  final bool syncDetails;
  final bool replaceActressImage;

  /// Null identifies job snapshots that used the single global switch.
  final Map<ScrapeWorksGroup, bool>? replaceActressImageByGroup;
  final bool fillMissingOnly;
  final List<String> retryWorkCodes;
  final bool scrapeAliases;
  final List<ScrapeWorkCategory> selectedCategories;

  /// Lightweight new-work tracking check: catalogs page newest-first and
  /// stop after the first page whose codes are all already linked to the
  /// actress (or ignored by her). Known works are never re-fetched,
  /// re-classified, or image-checked; only unknown candidates run the full
  /// pipeline. Verification is never prompted during a tracking check.
  final bool trackingCheck;

  /// @deprecated Replaced by [selectedCategories]. Kept for old snapshots.
  final bool autoExcludeDerivedWorks;

  /// @deprecated Replaced by [selectedCategories]. Kept for old snapshots.
  final List<ScrapeExactAllowRule> exactAllows;

  /// @deprecated Replaced by [selectedCategories]. Kept for old snapshots.
  final List<ScrapeExactDenyRule> exactDenies;

  bool replacesActressImageFor(ScrapeWorksGroup group) =>
      replaceActressImageByGroup?[group] ?? replaceActressImage;

  Map<ScrapeWorksGroup, bool> get portraitPreferences => {
    for (final group in ScrapeWorksGroup.values)
      group: replacesActressImageFor(group),
  };

  WorkScrapeOptions copyWith({
    bool? syncDetails,
    bool? replaceActressImage,
    Map<ScrapeWorksGroup, bool>? replaceActressImageByGroup,
    bool? fillMissingOnly,
    List<String>? retryWorkCodes,
    bool? scrapeAliases,
    List<ScrapeWorkCategory>? selectedCategories,
    bool? trackingCheck,
    bool? autoExcludeDerivedWorks,
    List<ScrapeExactAllowRule>? exactAllows,
    List<ScrapeExactDenyRule>? exactDenies,
  }) => WorkScrapeOptions(
    syncDetails: syncDetails ?? this.syncDetails,
    replaceActressImage: replaceActressImage ?? this.replaceActressImage,
    replaceActressImageByGroup: replaceActressImageByGroup == null
        ? this.replaceActressImageByGroup
        : Map.unmodifiable(replaceActressImageByGroup),
    fillMissingOnly: fillMissingOnly ?? this.fillMissingOnly,
    retryWorkCodes: retryWorkCodes ?? this.retryWorkCodes,
    scrapeAliases: scrapeAliases ?? this.scrapeAliases,
    selectedCategories: selectedCategories ?? this.selectedCategories,
    trackingCheck: trackingCheck ?? this.trackingCheck,
    autoExcludeDerivedWorks:
        autoExcludeDerivedWorks ?? this.autoExcludeDerivedWorks,
    exactAllows: exactAllows ?? this.exactAllows,
    exactDenies: exactDenies ?? this.exactDenies,
  );

  String encode() {
    return jsonEncode({
      'syncDetails': syncDetails,
      'replaceActressImage': replaceActressImage,
      if (replaceActressImageByGroup case final preferences?)
        'replaceActressImageByGroup': {
          for (final entry in preferences.entries) entry.key.name: entry.value,
        },
      'fillMissingOnly': fillMissingOnly,
      'retryWorkCodes': retryWorkCodes,
      'scrapeAliases': scrapeAliases,
      if (trackingCheck) 'trackingCheck': true,
      'categoryWhitelist': selectedCategories.storageValues,
    });
  }

  static WorkScrapeOptions decode(String? value) {
    if (value == null || value.trim().isEmpty) {
      return const WorkScrapeOptions();
    }

    try {
      final json = jsonDecode(value);
      if (json is! Map<String, dynamic>) {
        return const WorkScrapeOptions();
      }
      // Legacy exclusion keys are intentionally ignored. Unknown JSON keys
      // remain readable so an older settings record can be rewritten without
      // allowing prefix or family semantics back into the active model.
      final retryCodes = json['retryWorkCodes'];
      final portraits = json['replaceActressImageByGroup'];
      final selectedCategories = <ScrapeWorkCategory>[];
      final rawCategories = json['categoryWhitelist'];
      if (rawCategories is Iterable) {
        for (final rawCategory in rawCategories) {
          final category = ScrapeWorkCategory.fromStorage(rawCategory);
          if (category != null && !selectedCategories.contains(category)) {
            selectedCategories.add(category);
          }
        }
      }
      final exactAllows = <ScrapeExactAllowRule>[];
      if (json['exactAllows'] is List) {
        for (final item in json['exactAllows'] as List) {
          try {
            exactAllows.add(ScrapeExactAllowRule.fromJson(item));
          } on FormatException {
            // Ignore malformed optional entries while preserving old settings.
          }
        }
      }
      final exactDenies = <ScrapeExactDenyRule>[];
      if (json['exactDenies'] is List) {
        for (final item in json['exactDenies'] as List) {
          try {
            exactDenies.add(ScrapeExactDenyRule.fromJson(item));
          } on FormatException {
            // Ignore malformed optional entries while preserving old settings.
          }
        }
      }
      return WorkScrapeOptions(
        syncDetails: json['syncDetails'] is bool
            ? json['syncDetails'] as bool
            : true,
        replaceActressImage: json['replaceActressImage'] is bool
            ? json['replaceActressImage'] as bool
            : false,
        replaceActressImageByGroup: portraits is Map
            ? Map.unmodifiable({
                for (final group in ScrapeWorksGroup.values)
                  if (portraits[group.name] case final bool enabled)
                    group: enabled,
              })
            : null,
        fillMissingOnly: json['fillMissingOnly'] is bool
            ? json['fillMissingOnly'] as bool
            : true,
        retryWorkCodes: retryCodes is List
            ? retryCodes
                  .whereType<String>()
                  .map((value) => value.trim().toUpperCase())
                  .where((value) => value.isNotEmpty)
                  .toSet()
                  .toList(growable: false)
            : const [],
        scrapeAliases: json['scrapeAliases'] is bool
            ? json['scrapeAliases'] as bool
            : false,
        trackingCheck: json['trackingCheck'] == true,
        selectedCategories: List.unmodifiable(selectedCategories),
        autoExcludeDerivedWorks: json['autoExcludeDerivedWorks'] is bool
            ? json['autoExcludeDerivedWorks'] as bool
            : true,
        exactAllows: List.unmodifiable(exactAllows),
        exactDenies: List.unmodifiable(exactDenies),
      );
    } on FormatException {
      return const WorkScrapeOptions();
    }
  }
}
