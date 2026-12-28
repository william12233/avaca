import 'package:flutter/material.dart';

import '../components/app_snackbar.dart';
import '../core/database.dart';
import '../l10n/app_localizations.dart';
import '../models/catalog_identity.dart';
import '../models/scrape_job.dart';
import '../models/scrape_source_settings.dart';
import '../models/work_scrape_options.dart';
import '../services/scrape_job_coordinator.dart';
import 'catalog_performer_lookup_view.dart';

Future<ScrapeJob?> startCatalogScrape(
  BuildContext context,
  AppDatabase db,
  ScrapeJobCoordinator coordinator,
  int actressId, {

  /// When non-empty, only these work codes are processed and only
  /// missing fields are filled (batch fill-missing for a selection).
  /// Actress details, aliases, portrait replacement, and category
  /// filtering are skipped: the user picked these works explicitly.
  List<String> targetCodes = const [],
}) async {
  final l10n = AppLocalizations.of(context);
  try {
    final actress = await db.getActressById(actressId);
    if (!context.mounted || actress == null) return null;
    final name = actress['name'] as String;
    final aliases = (actress['aliases'] as Iterable? ?? const [])
        .whereType<String>()
        .toList();
    final labels = actress['main_type']?.toString() ?? '';
    if (labels.split(',').every((label) => label.trim().isEmpty)) {
      AppSnackBar.showInfo(context, l10n.catalogMissingPerformanceLabels);
      return null;
    }
    final settings = ScrapeSourceSettings.decodePreferences(
      await db.getSetting(scrapeSourceSettingsKey),
    );
    if (!context.mounted) return null;
    final requested = settings.worksForLabels(labels);
    final usesJapaneseSources = requested.any(
      ScrapeWorksGroup.japanese.sources.contains,
    );
    if (requested.isEmpty) {
      AppSnackBar.showInfo(context, l10n.catalogNoEnabledSources);
      return null;
    }
    final preferences = WorkScrapeOptions.decode(
      await db.getSetting('works_scrape_options'),
    );
    final original = preferences.copyWith(
      replaceActressImageByGroup: preferences.portraitPreferences,
    );

    final savedProfiles = requested.contains(ScrapeSourceId.perverzija)
        ? await db.getCatalogPerformers(actressId)
        : const <CatalogPerformer>[];
    final profiles = {
      for (final person in savedProfiles)
        if (!person.source.isFc2 &&
            person.source.supportsCatalogPerformer &&
            CatalogPerformer.validId(person.source, person.id))
          person.source: person.id,
    };
    final confirmed = <CatalogPerformer>[];
    Future<CatalogPerformer?> pick(ScrapeSourceId source) async {
      if (!context.mounted) return null;
      return Navigator.of(context).push<CatalogPerformer>(
        MaterialPageRoute(
          builder: (_) => CatalogPerformerLookupView(
            name: name,
            aliases: aliases,
            source: source,
          ),
        ),
      );
    }

    const perverzija = ScrapeSourceId.perverzija;
    if (requested.contains(perverzija) && !profiles.containsKey(perverzija)) {
      final match = await pick(perverzija);
      if (match != null) confirmed.add(match);
    }

    const adultEmbed = ScrapeSourceId.adultEmbed;
    final westernReady =
        profiles.containsKey(perverzija) ||
        confirmed.any((person) => person.source == perverzija);
    if (!usesJapaneseSources &&
        original.replacesActressImageFor(ScrapeWorksGroup.western) &&
        westernReady &&
        requested.any(ScrapeWorksGroup.western.sources.contains) &&
        !profiles.containsKey(adultEmbed)) {
      final match = await pick(adultEmbed);
      if (match != null) confirmed.add(match);
    }

    if (!context.mounted) return null;
    if (confirmed.isNotEmpty) {
      await db.confirmCatalogPerformers(
        actressId: actressId,
        actressName: name,
        performers: confirmed,
      );
      for (final person in confirmed) {
        profiles[person.source] = person.id;
      }
    }
    final enabled = requested.where((source) {
      if (source != ScrapeSourceId.perverzija) return true;
      return profiles.containsKey(source);
    }).toList();
    final unavailable = requested
        .where((source) => !enabled.contains(source))
        .toList();
    if (unavailable.isNotEmpty) {
      if (!context.mounted) return null;
      AppSnackBar.showInfo(
        context,
        l10n.catalogSourceIncomplete(
          unavailable.map((source) => source.catalogLabel!).join(' · '),
        ),
      );
    }
    if (enabled.isEmpty) return null;

    final targeted = targetCodes.isNotEmpty;
    final options = targeted
        ? original.copyWith(
            syncDetails: false,
            scrapeAliases: false,
            fillMissingOnly: true,
            selectedCategories: const [],
            replaceActressImage: false,
            replaceActressImageByGroup: {
              for (final group in ScrapeWorksGroup.values) group: false,
            },
          )
        : usesJapaneseSources
        ? original
        : original.copyWith(
            syncDetails: false,
            scrapeAliases: false,
            selectedCategories: const [],
          );
    if (!context.mounted) return null;
    return await coordinator.enqueue(
      actressId: actressId,
      actressName: name,
      options: options,
      sourceSettings: settings.copyWith(
        worksSources: enabled,
        confirmedPerformers: {
          for (final source in enabled)
            if (profiles[source] case final String id) source: id,
          if (enabled.any(ScrapeWorksGroup.western.sources.contains))
            if (profiles[adultEmbed] case final String id) adultEmbed: id,
        },
      ),
      retryTargetCodes: targetCodes,
      catalogScopeSuffix: targeted
          ? 'fill:${(targetCodes.map((c) => c.toUpperCase()).toList()..sort()).join(',')}'
          : '',
    );
  } on Exception {
    if (context.mounted) AppSnackBar.showError(context, l10n.scrapeFailed);
    return null;
  }
}
