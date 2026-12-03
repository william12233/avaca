import '../core/database.dart';
import '../models/catalog_identity.dart';
import '../models/scrape_job.dart';
import '../models/scrape_exclusion_policy.dart';
import '../models/scrape_source_settings.dart';
import '../models/work_scrape_options.dart';
import 'avbase/avbase_client.dart';
import 'avbase/avbase_scrape_source.dart';
import 'avbase/avbase_transport.dart';
import 'avwiki/avwiki_client.dart';
import 'avwiki/avwiki_scrape_source.dart';
import 'avwiki/avwiki_transport.dart';
import 'catalog/fc2_source.dart';
import 'catalog/public_western_catalog.dart';
import 'catalog/stashdb_source.dart';
import 'javbus/javbus_client.dart';
import 'javbus/javbus_scrape_source.dart';
import 'javbus/javbus_verification.dart';
import 'javbus/work_image_downloader.dart';
import 'scrape/scrape_source.dart';
import 'scrape/scrape_source_registry.dart';
import 'website_session_manager.dart';
import 'website_verification.dart';
import 'works_scrape_service.dart';

class WorksScrapeSession {
  WorksScrapeSession({
    required this.service,
    required this.javBusTransport,
    required this.policySnapshot,
  });

  final WorksScrapeService service;
  final HttpJavBusTransport? javBusTransport;
  final ScrapePolicySnapshot policySnapshot;
}

class WorksScrapeSessionFactory {
  WorksScrapeSessionFactory({required this.db});

  final AppDatabase db;

  Future<WorksScrapeSession> create(
    ScrapeJob job, {
    JavBusVerificationHandler? verificationHandler,
  }) async {
    final sourceSettings = ScrapeSourceSettings.decode(
      job.sourceSettingsSnapshot,
    );
    final options = WorkScrapeOptions.decode(job.optionsSnapshot);
    final policySnapshot = ScrapePolicySnapshot.fromEncoded(
      encoded: job.rulesSnapshot,
      exactAllows: options.exactAllows,
      autoExcludeDerivedWorks: options.autoExcludeDerivedWorks,
      exactDenies: options.exactDenies,
    );
    final categoryEvidenceSources = options.selectedCategories.isEmpty
        ? const <ScrapeSourceId>[]
        : ScrapeSourceRegistry.categoryEvidenceSources;
    final confirmedPerformers = sourceSettings.confirmedPerformers;
    final requestedSourceIds = <ScrapeSourceId>{
      sourceSettings.actressDetailsSource,
      ...ScrapeSourceRegistry.resolveWorksSources(sourceSettings.worksSources),
      ...categoryEvidenceSources,
      if (options.replaceActressImage &&
          confirmedPerformers.containsKey(ScrapeSourceId.fc2db))
        ScrapeSourceId.fc2db,
    };
    if (options.scrapeAliases) {
      requestedSourceIds.add(sourceSettings.aliasSource);
    }
    final configuredSources = <ScrapeSourceId, ScrapeSource>{};
    final websiteAccess = WebsiteSessionManager.forDatabase(db).forSite;
    HttpJavBusTransport? javBusTransport;
    HttpAvBaseTransport? avbaseTransport;
    AvBaseClient? avbaseClient;
    HttpBinaryTransport? avbaseAvatarTransport;

    if (requestedSourceIds.contains(ScrapeSourceId.javbus)) {
      javBusTransport = HttpJavBusTransport(
        initialCookieHeader: await db.getSetting('javbus_cookies'),
        verificationHandler: verificationHandler,
        websiteAccess: websiteAccess(WebsiteVerificationSite.javbus),
      );
      configuredSources[ScrapeSourceId.javbus] = JavBusScrapeSource(
        JavBusClient(transport: javBusTransport),
      );
    }
    if (requestedSourceIds.contains(ScrapeSourceId.avbase)) {
      avbaseTransport = HttpAvBaseTransport(
        websiteAccess: websiteAccess(WebsiteVerificationSite.avbase),
      );
      avbaseClient = AvBaseClient(transport: avbaseTransport);
      configuredSources[ScrapeSourceId.avbase] = AvBaseScrapeSource(
        avbaseClient,
      );
      avbaseAvatarTransport = HttpBinaryTransport(
        allowedHosts: const {'pics.dmm.co.jp'},
        maxBytes: 5 * 1024 * 1024,
      );
    }
    if (requestedSourceIds.contains(ScrapeSourceId.avwiki)) {
      final transport = HttpAvWikiTransport(
        websiteAccess: websiteAccess(WebsiteVerificationSite.avwiki),
      );
      final client = AvWikiClient(transport: transport);
      configuredSources[ScrapeSourceId.avwiki] = AvWikiScrapeSource(client);
    }
    for (final source in requestedSourceIds.where((source) => source.isFc2)) {
      final id = confirmedPerformers[source];
      if (id != null && CatalogPerformer.validId(source, id)) {
        configuredSources[source] = Fc2Source(
          Fc2CatalogClient(websiteAccess: websiteAccess),
          source,
          id,
        );
      }
    }
    final stashId = confirmedPerformers[ScrapeSourceId.stashdb];
    if (requestedSourceIds.contains(ScrapeSourceId.stashdb) &&
        stashId != null &&
        catalogUuid.hasMatch(stashId)) {
      final key = (await db.getSetting(stashDbApiKeySetting))?.trim() ?? '';
      if (key.isNotEmpty) {
        configuredSources[ScrapeSourceId.stashdb] = StashDbSource(
          StashDbClient(key),
          stashId,
        );
      }
    }
    final pvSlug = confirmedPerformers[perverzijaSource];
    if (requestedSourceIds.contains(perverzijaSource) &&
        pvSlug != null &&
        CatalogPerformer.validId(perverzijaSource, pvSlug)) {
      configuredSources[perverzijaSource] = PerverzijaSource(
        PublicWesternCatalogClient(perverzijaSource),
        pvSlug,
      );
    }

    final detailsImageDownloader =
        switch (sourceSettings.actressDetailsSource) {
          ScrapeSourceId.avbase => HttpActressImageDownloader(
            transport: avbaseAvatarTransport,
          ),
          ScrapeSourceId.javbus => HttpActressImageDownloader(
            authenticatedTransport: javBusTransport,
          ),
          ScrapeSourceId.avwiki => HttpActressImageDownloader(
            transport: HttpBinaryTransport(
              allowedHosts: const {'av-wiki.net', 'www.av-wiki.net'},
              maxBytes: 5 * 1024 * 1024,
            ),
          ),
          ScrapeSourceId.fc2db ||
          ScrapeSourceId.fc2cmadb ||
          ScrapeSourceId.perverzija ||
          ScrapeSourceId.adultEmbed ||
          ScrapeSourceId.stashdb => HttpActressImageDownloader(),
        };
    final service = WorksScrapeService(
      db: db,
      sources: configuredSources,
      actressImageDownloader: detailsImageDownloader,
      categoryEvidenceSources: categoryEvidenceSources,
    );
    return WorksScrapeSession(
      service: service,
      javBusTransport: javBusTransport,
      policySnapshot: policySnapshot,
    );
  }

  Future<List<String>> aliasesFor(int actressId) async {
    final database = await db.database;
    final rows = await database.query(
      'actress_aliases',
      columns: const ['alias'],
      where: 'actress_id = ?',
      whereArgs: [actressId],
      orderBy: 'alias COLLATE NOCASE ASC',
    );
    return rows
        .map((row) => row['alias']?.toString().trim() ?? '')
        .where((alias) => alias.isNotEmpty)
        .toList(growable: false);
  }

  Future<String> actressNameFor(int actressId) async {
    final database = await db.database;
    final rows = await database.query(
      'actresses',
      columns: const ['name'],
      where: 'id = ?',
      whereArgs: [actressId],
      limit: 1,
    );
    return rows.firstOrNull?['name']?.toString().trim() ?? '';
  }
}
