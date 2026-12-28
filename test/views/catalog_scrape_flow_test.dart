import 'package:avaca/core/database.dart';
import 'package:avaca/l10n/app_localizations.dart';
import 'package:avaca/models/catalog_identity.dart';
import 'package:avaca/models/scrape_job.dart';
import 'package:avaca/models/scrape_source_settings.dart';
import 'package:avaca/models/work_scrape_options.dart';
import 'package:avaca/models/work.dart';
import 'package:avaca/services/catalog/fc2_source.dart';
import 'package:avaca/services/scrape/scrape_models.dart';
import 'package:avaca/services/scrape_job_coordinator.dart';
import 'package:avaca/views/catalog_scrape_flow.dart';
import 'package:avaca/views/fc2_lookup_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'tapping the second FC2 performer prefills its name and saves the one work',
    (tester) async {
      final db = _Fc2LookupDatabase();
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => Fc2LookupView(
                      db: db,
                      lookupProduct: (id) async {
                        expect(id, '110001');
                        return const Fc2Lookup(
                          work: ScrapeWorkDetails(
                            source: ScrapeSourceId.fc2db,
                            code: 'FC2-PPV-110001',
                            title: 'Work',
                          ),
                          performers: [
                            CatalogPerformer(
                              source: ScrapeSourceId.fc2db,
                              id: '1',
                              name: 'First performer',
                            ),
                            CatalogPerformer(
                              source: ScrapeSourceId.fc2cmadb,
                              id: '2',
                              name: 'Second performer',
                            ),
                          ],
                          unavailableSources: [],
                        );
                      },
                    ),
                  ),
                ),
                child: const Text('FC2 entry'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('FC2 entry'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('fc2-product-number')),
        '110001',
      );
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      final option = find.byKey(const ValueKey('fc2-fc2cmadb-2'));
      await tester.tap(option);
      await tester.pumpAndSettle();
      final input = tester.widget<TextFormField>(find.byType(TextFormField));
      expect(input.initialValue, 'Second performer');
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('FC2'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(db.created, isEmpty);

      await tester.tap(option);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), 'My card name');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(db.created, [
        ('My card name', 'FC2-PPV-110001', 'Second performer'),
      ]);
      expect(find.text('FC2 entry'), findsOneWidget);
    },
  );

  testWidgets('multiple card tags enqueue both enabled FC2 catalogs', (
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
      ScrapeSourceId.fc2cmadb,
      ScrapeSourceId.perverzija,
    ]);
    expect(settings.confirmedPerformers, {
      ScrapeSourceId.perverzija: 'stage-name',
    });
    expect(coordinator.options.single.replaceActressImageByGroup, {
      ScrapeWorksGroup.japanese: false,
      ScrapeWorksGroup.fc2: true,
      ScrapeWorksGroup.western: false,
    });
  });

  testWidgets('missing performance labels do not start a scrape', (
    tester,
  ) async {
    final db = _CatalogDatabase(labels: ' , ');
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
    expect(coordinator.requests, isEmpty);
    expect(
      find.text(
        'Set a performance label on the performer card before scraping.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('targeted fill-missing enqueues only the selected codes', (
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
              onPressed: () => startCatalogScrape(
                context,
                db,
                coordinator,
                1,
                targetCodes: const ['ABF-367', 'SONE-833'],
              ),
              child: const Text('Start'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();

    expect(coordinator.retryTargets.single, ['ABF-367', 'SONE-833']);
    final options = coordinator.options.single;
    expect(options.fillMissingOnly, isTrue);
    expect(options.syncDetails, isFalse);
    expect(options.scrapeAliases, isFalse);
    expect(options.selectedCategories, isEmpty);
    expect(options.replaceActressImageByGroup, {
      for (final group in ScrapeWorksGroup.values) group: false,
    });
  });
}

class _CatalogDatabase extends AppDatabase {
  _CatalogDatabase({this.labels = '無修正,FC2,Western'});

  final String labels;

  @override
  Future<Map<String, Object?>?> getActressById(int actressId) async => {
    'name': 'Performer',
    'main_type': labels,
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
      source: ScrapeSourceId.perverzija,
      id: 'stage-name',
      name: 'Performer',
    ),
  ];

  @override
  Future<String?> getSetting(String key) async => switch (key) {
    'works_scrape_options' => const WorkScrapeOptions(
      replaceActressImageByGroup: {
        ScrapeWorksGroup.japanese: false,
        ScrapeWorksGroup.fc2: true,
        ScrapeWorksGroup.western: false,
      },
    ).encode(),
    scrapeSourceSettingsKey => const ScrapeSourceSettings(
      worksSources: [
        ScrapeSourceId.avbase,
        ScrapeSourceId.javbus,
        ScrapeSourceId.fc2db,
        ScrapeSourceId.fc2cmadb,
        ScrapeSourceId.perverzija,
      ],
    ).encode(asPreferences: true),
    _ => null,
  };
}

class _RecordingCoordinator extends ScrapeJobCoordinator {
  _RecordingCoordinator({required super.db});

  final requests = <ScrapeSourceSettings>[];
  final options = <WorkScrapeOptions>[];
  final retryTargets = <List<String>>[];

  @override
  Future<ScrapeJob> enqueue({
    required int actressId,
    required String actressName,
    required WorkScrapeOptions options,
    required ScrapeSourceSettings sourceSettings,
    List<String> retryTargetCodes = const [],
    String catalogScopeSuffix = '',
  }) async {
    requests.add(sourceSettings);
    retryTargets.add(retryTargetCodes);
    this.options.add(WorkScrapeOptions.decode(options.encode()));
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

class _Fc2LookupDatabase extends AppDatabase {
  final created = <(String, String, String?)>[];

  @override
  String get imgDir => '/unused';

  @override
  Future<({int actressId, int workId})> createFc2CardWithWork({
    required String name,
    required Work work,
    String? alias,
    String? performerSource,
    Iterable<WorkPerformer>? performers,
    Iterable<WorkFieldProvenance>? provenance,
  }) async {
    created.add((name, work.code, alias));
    return (actressId: 1, workId: 2);
  }

  @override
  Future<Map<String, Object?>?> getWorkById(
    int workId, {
    int? currentActressId,
  }) async => {
    'card_image_path': 'pubspec.yaml',
    'detail_image_path': 'pubspec.yaml',
  };

  @override
  Future<int> upsertActressWork({
    required int actressId,
    required Work work,
    bool missingOnly = false,
    String? performerSource,
    Iterable<WorkPerformer>? performers,
    Iterable<WorkFieldProvenance>? provenance,
  }) async => 2;
}
