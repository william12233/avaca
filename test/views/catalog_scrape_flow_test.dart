import 'package:avaca/core/database.dart';
import 'package:avaca/l10n/app_localizations.dart';
import 'package:avaca/models/catalog_identity.dart';
import 'package:avaca/models/scrape_job.dart';
import 'package:avaca/models/scrape_source_settings.dart';
import 'package:avaca/models/work_scrape_options.dart';
import 'package:avaca/services/scrape_job_coordinator.dart';
import 'package:avaca/views/catalog_scrape_flow.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('multiple card tags enqueue a single job with enabled profiles', (
    tester,
  ) async {
    final db = _CatalogDatabase();
    final coordinator = _RecordingCoordinator(db: db);
    addTearDown(coordinator.dispose);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => startCatalogScrape(context, db, coordinator, 1),
              child: const Text('Start'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();

    expect(coordinator.requests, hasLength(1));
    final settings = coordinator.requests.single;
    expect(settings.worksSources, [
      ScrapeSourceId.avbase,
      ScrapeSourceId.javbus,
      ScrapeSourceId.fc2db,
      ScrapeSourceId.stashdb,
    ]);
    expect(settings.confirmedPerformers, {
      ScrapeSourceId.fc2db: '2',
      ScrapeSourceId.stashdb: '11111111-0000-0000-0000-000000000001',
    });
  });
}

class _CatalogDatabase extends AppDatabase {
  @override
  Future<Map<String, Object?>?> getActressById(int actressId) async => {
    'name': 'Performer',
    'main_type': '無修正,FC2,Western',
  };

  @override
  Future<List<CatalogPerformer>> getCatalogPerformers(
    int actressId,
  ) async => const [
    CatalogPerformer(source: ScrapeSourceId.fc2db, id: '2', name: 'Performer'),
    CatalogPerformer(
      source: ScrapeSourceId.fc2cmadb,
      id: '3',
      name: 'Performer',
    ),
    CatalogPerformer(
      source: ScrapeSourceId.stashdb,
      id: '11111111-0000-0000-0000-000000000001',
      name: 'Performer',
    ),
  ];

  @override
  Future<String?> getSetting(String key) async => switch (key) {
    stashDbApiKeySetting => 'example-key',
    scrapeSourceSettingsKey => const ScrapeSourceSettings(
      worksSources: [
        ScrapeSourceId.avbase,
        ScrapeSourceId.javbus,
        ScrapeSourceId.fc2db,
        ScrapeSourceId.stashdb,
      ],
    ).encode(asPreferences: true),
    _ => null,
  };
}

class _RecordingCoordinator extends ScrapeJobCoordinator {
  _RecordingCoordinator({required super.db});

  final requests = <ScrapeSourceSettings>[];

  @override
  Future<ScrapeJob> enqueue({
    required int actressId,
    required String actressName,
    required WorkScrapeOptions options,
    required ScrapeSourceSettings sourceSettings,
  }) async {
    requests.add(sourceSettings);
    return ScrapeJob(
      id: 'test',
      actressId: actressId,
      actressNameSnapshot: actressName,
      state: ScrapeJobState.queued,
      phase: ScrapeJobPhase.queued,
      optionsSnapshot: options.encode(),
      sourceSettingsSnapshot: sourceSettings.encode(),
      rulesVersionSnapshot: 'test',
      rulesSnapshot: '{}',
    );
  }
}
