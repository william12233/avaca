import 'package:flutter/material.dart';

import '../components/app_snackbar.dart';
import '../core/database.dart';
import '../l10n/app_localizations.dart';
import '../models/catalog_identity.dart';
import '../models/scrape_job.dart';
import '../models/scrape_source_settings.dart';
import '../models/work_scrape_options.dart';
import '../services/scrape_job_coordinator.dart';
import 'fc2_lookup_view.dart';
import 'stashdb_lookup_view.dart';

Future<ScrapeJob?> startCatalogScrape(
  BuildContext context,
  AppDatabase db,
  ScrapeJobCoordinator coordinator,
  int actressId, {
  bool preferResolvedFc2 = false,
}) async {
  final l10n = AppLocalizations.of(context);
  try {
    final actress = await db.getActressById(actressId);
    if (!context.mounted || actress == null) return null;
    final name = actress['name'] as String;
    final aliases = (actress['aliases'] as Iterable? ?? const [])
        .whereType<String>()
        .toList();
    final settings = ScrapeSourceSettings.decodePreferences(
      await db.getSetting(scrapeSourceSettingsKey),
    );
    final requested = settings.worksForLabels(
      actress['main_type']?.toString() ?? '',
    );
    if (!context.mounted) return null;
    if (requested.isEmpty) {
      AppSnackBar.showInfo(context, l10n.catalogNoEnabledSources);
      return null;
    }

    final savedProfiles =
        requested.any((source) => source.usesConfirmedPerformer)
        ? await db.getCatalogPerformers(actressId)
        : const <CatalogPerformer>[];
    final profiles = {
      for (final person in savedProfiles)
        if (CatalogPerformer.validId(person.source, person.id))
          person.source: person.id,
    };
    final missingFc2 = requested
        .where((source) => source.isFc2 && !profiles.containsKey(source))
        .toList();
    final confirmed = <CatalogPerformer>[];
    if (missingFc2.isNotEmpty && !preferResolvedFc2) {
      final codes = {
        for (final work in await db.getWorksForActress(actressId))
          if (work['code'] case final String code)
            if (fc2ProductId(code) != null) code,
      }.take(8).toList();
      if (!context.mounted) return null;
      final matches = await Navigator.of(context).push<List<CatalogPerformer>>(
        MaterialPageRoute(
          builder: (_) => Fc2LookupView(
            db: db,
            pickerSources: missingFc2,
            suggestedCodes: codes,
          ),
        ),
      );
      confirmed.addAll(matches ?? const []);
    }

    const stash = ScrapeSourceId.stashdb;
    var stashReady = false;
    if (requested.contains(stash)) {
      final key = (await db.getSetting(stashDbApiKeySetting))?.trim() ?? '';
      stashReady = key.isNotEmpty;
      if (!context.mounted) return null;
      if (!stashReady && profiles.containsKey(stash)) {
        final saved = await editStashDbKey(context, db);
        if (saved) {
          stashReady =
              (await db.getSetting(stashDbApiKeySetting))?.trim().isNotEmpty ==
              true;
        }
      } else if (!profiles.containsKey(stash)) {
        final match = await Navigator.of(context).push<CatalogPerformer>(
          MaterialPageRoute(
            builder: (_) =>
                StashDbLookupView(db: db, name: name, aliases: aliases),
          ),
        );
        if (match != null) {
          confirmed.add(match);
          stashReady = true;
        }
      }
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
      if (!source.usesConfirmedPerformer) return true;
      if (source == stash && !stashReady) return false;
      return profiles.containsKey(source);
    }).toList();
    if (enabled.length != requested.length) {
      if (!context.mounted) return null;
      AppSnackBar.showInfo(
        context,
        l10n.catalogSourceIncomplete(
          requested
              .where((source) => !enabled.contains(source))
              .map((source) => source.catalogLabel!)
              .join(' · '),
        ),
      );
    }
    if (enabled.isEmpty) return null;

    final original = WorkScrapeOptions.decode(
      await db.getSetting('works_scrape_options'),
    );
    final options = enabled.any(ScrapeWorksGroup.japanese.sources.contains)
        ? original
        : original.copyWith(
            syncDetails: false,
            scrapeAliases: false,
            replaceActressImage: false,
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
        },
      ),
    );
  } on Exception {
    if (context.mounted) AppSnackBar.showError(context, l10n.scrapeFailed);
    return null;
  }
}
