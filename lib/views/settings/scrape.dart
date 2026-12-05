part of '../settings_view.dart';

extension _ScrapeSettings on _SettingsViewState {
  Widget _buildScrapeSettings(BuildContext context, AppLayoutTokens tokens) {
    final localizations = AppLocalizations.of(context);
    final sections = <Widget>[
      _settingsActionCard(
        tokens: tokens,
        context: context,
        feedbackId: 'scrape-sources-page',
        title: localizations.scrapeSources,
        enabled: true,
        onTap: () => _openCategory(
          titleBuilder: (context) => AppLocalizations.of(context).scrapeSources,
          bodyBuilder: (context, tokens) =>
              _ScrapeSourcesSettingsBody(database: widget.db, tokens: tokens),
        ),
      ),
      _settingsActionCard(
        tokens: tokens,
        context: context,
        feedbackId: 'scrape-preferences-page',
        title: localizations.scrapeCategoryWhitelist,
        enabled: true,
        onTap: () => _openCategory(
          titleBuilder: (context) =>
              AppLocalizations.of(context).scrapeCategoryWhitelist,
          bodyBuilder: (context, tokens) => _ScrapePreferencesSettingsBody(
            database: widget.db,
            tokens: tokens,
          ),
        ),
      ),
      _buildScrapeConnectionSettings(tokens),
      _settingsExpansionCard(
        tokens: tokens,
        context: context,
        feedbackId: 'scrape-prefix-route-rules',
        title: localizations.prefixRouteRulesTitle,
        minVerticalPadding: 0,
        child: _buildPrefixRouteRulesSettings(context, shrinkWrap: true),
      ),
      _settingsActionCard(
        tokens: tokens,
        context: context,
        feedbackId: 'scrape-jobs',
        title: localizations.settingsScrapeJobsTitle,
        statusText: widget.scrapeJobCoordinator == null
            ? localizations.scrapeJobsEmpty
            : null,
        enabled: widget.scrapeJobCoordinator != null,
        onTap: () {
          final coordinator = widget.scrapeJobCoordinator;
          if (coordinator == null) return;
          Navigator.of(context).push<void>(
            MaterialPageRoute(
              builder: (_) =>
                  ScrapeJobsView(db: widget.db, coordinator: coordinator),
            ),
          );
        },
      ),
    ];
    return SizedBox.expand(
      child: SingleChildScrollView(
        key: const PageStorageKey('scrape-settings-scroll'),
        child: Column(
          spacing: AppLayoutTokens.settingsOptionGap,
          children: sections,
        ),
      ),
    );
  }

  Widget _buildScrapeConnectionSettings(AppLayoutTokens tokens) {
    return _ScrapeConnectionSettingsBody(
      database: widget.db,
      tokens: tokens,
      connectionTester:
          widget.scrapeSourceConnectionTester ?? _checkScrapeSourceConnection,
      fc2ConnectionTester: widget.scrapeSourceConnectionTester == null
          ? _checkFc2Connection
          : null,
      westernConnectionTester: widget.scrapeSourceConnectionTester == null
          ? (source, onSample) =>
                _checkScrapeSourceConnection(source, onWesternSample: onSample)
          : null,
    );
  }

  Widget _buildPrefixRouteRulesSettings(
    BuildContext context, {
    bool shrinkWrap = false,
  }) {
    return PrefixRouteRulesBody(
      database: widget.db,
      repository: PrefixRouteRepository.forDatabase(widget.db),
      filePicker: widget.prefixRouteFilePicker,
      shrinkWrap: shrinkWrap,
    );
  }

  Future<void> _checkScrapeSourceConnection(
    ScrapeSourceId source, {
    ValueChanged<WesternConnectionSample>? onWesternSample,
  }) async {
    final websiteAccess = WebsiteSessionManager.forDatabase(widget.db).forSite;
    switch (source) {
      case ScrapeSourceId.javbus:
        String? initialCookies;
        try {
          initialCookies = await widget.db.getSetting('javbus_cookies');
        } catch (_) {
          initialCookies = null;
        }

        final transport = HttpJavBusTransport(
          initialCookieHeader: initialCookies,
          verificationHandler: _showJavBusVerification,
          websiteAccess: websiteAccess(WebsiteVerificationSite.javbus),
        );
        final client = JavBusClient(transport: transport);
        try {
          await client.checkConnection();
        } finally {
          if (transport.cookieHeader.isNotEmpty) {
            try {
              await widget.db.setSetting(
                'javbus_cookies',
                transport.cookieHeader,
              );
            } catch (_) {
              // Cookie 儲存失敗不應遮蔽原始連線結果。
            }
          }
          client.close();
        }
      case ScrapeSourceId.avbase:
        final client = AvBaseClient(
          transport: HttpAvBaseTransport(
            websiteAccess: websiteAccess(WebsiteVerificationSite.avbase),
          ),
        );
        try {
          await client.checkConnection();
        } finally {
          client.close();
        }
      case ScrapeSourceId.avwiki:
        final client = AvWikiClient(
          transport: HttpAvWikiTransport(
            websiteAccess: websiteAccess(WebsiteVerificationSite.avwiki),
          ),
        );
        try {
          await client.checkConnection();
        } finally {
          client.close();
        }
      case ScrapeSourceId.fc2db:
      case ScrapeSourceId.fc2cmadb:
        await _checkFc2Connection(source, null);
      case ScrapeSourceId.perverzija:
      case ScrapeSourceId.adultEmbed:
        final client = PublicWesternCatalogClient(source);
        try {
          final sample = await client.checkConnection();
          onWesternSample?.call(sample);
        } finally {
          client.close();
        }
      case ScrapeSourceId.stashdb:
        throw ArgumentError.value(source, 'source');
    }
  }

  Future<bool> _checkFc2Connection(
    ScrapeSourceId source,
    ValueChanged<Fc2ConnectionSample>? onSample,
  ) async {
    final db = widget.db;
    final client = Fc2CatalogClient(
      websiteAccess: WebsiteSessionManager.forDatabase(db).forSite,
    );
    try {
      if (source == ScrapeSourceId.fc2db) {
        await client.checkConnection(source, onSample: onSample);
        return true;
      }
      final result = await client.checkCommunityConnection(
        preferredId: await db.getSetting(fc2CommunityConnectionPerformerKey),
        confirmedIds: await db.recentCatalogPerformerIds(source, limit: 3),
        onSample: onSample,
      );
      await db.setSetting(
        fc2CommunityConnectionPerformerKey,
        result.performerId,
      );
      return result.backgroundReadable;
    } finally {
      client.close();
    }
  }

  Future<Map<String, String>?> _showJavBusVerification(
    JavBusVerificationChallenge challenge,
  ) {
    if (!mounted) {
      return Future.value(null);
    }

    return showDialog<Map<String, String>>(
      context: context,
      animationStyle: AppMotion.instantIfReduced(context),
      barrierDismissible: false,
      builder: (context) => JavBusVerificationDialog(challenge: challenge),
    );
  }
}

class _ScrapeConnectionSettingsBody extends StatefulWidget {
  const _ScrapeConnectionSettingsBody({
    required this.database,
    required this.tokens,
    required this.connectionTester,
    this.fc2ConnectionTester,
    this.westernConnectionTester,
  });

  final AppDatabase database;
  final AppLayoutTokens tokens;
  final ScrapeSourceConnectionTester connectionTester;
  final Future<bool> Function(
    ScrapeSourceId,
    ValueChanged<Fc2ConnectionSample>,
  )?
  fc2ConnectionTester;
  final Future<void> Function(
    ScrapeSourceId,
    ValueChanged<WesternConnectionSample>,
  )?
  westernConnectionTester;

  @override
  State<_ScrapeConnectionSettingsBody> createState() =>
      _ScrapeConnectionSettingsBodyState();
}

class _ScrapeConnectionSettingsBodyState
    extends State<_ScrapeConnectionSettingsBody> {
  final _connectionStatuses = <ScrapeSourceId, _ScrapeSourceConnectionStatus>{
    for (final source in ScrapeSourceRegistry.connectionSources)
      source: _ScrapeSourceConnectionStatus.notTested,
  };
  bool _isTestingConnections = false;
  Fc2CommunitySamplesUnavailable? _fc2SamplesUnavailable;
  final _fc2Samples = <ScrapeSourceId, Fc2ConnectionSample>{};
  final _westernSamples = <ScrapeSourceId, WesternConnectionSample>{};

  Future<void> _testConnections() async {
    if (_isTestingConnections) {
      return;
    }

    setState(() {
      _isTestingConnections = true;
      _fc2Samples.clear();
      _westernSamples.clear();
      _fc2SamplesUnavailable = null;
      for (final source in _connectionStatuses.keys) {
        _connectionStatuses[source] = _ScrapeSourceConnectionStatus.testing;
      }
    });

    try {
      for (final source in ScrapeSourceRegistry.connectionSources) {
        if (!mounted) {
          return;
        }

        final testFc2 = widget.fc2ConnectionTester;
        final testWestern = widget.westernConnectionTester;
        await _testConnection(source, () async {
          if (source.isFc2 && testFc2 != null) {
            return testFc2(source, (sample) {
              if (mounted) setState(() => _fc2Samples[source] = sample);
            });
          }
          if ((source == perverzijaSource || source == adultEmbedSource) &&
              testWestern != null) {
            await testWestern(source, (sample) {
              if (mounted) setState(() => _westernSamples[source] = sample);
            });
          } else {
            await widget.connectionTester(source);
          }
          return true;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isTestingConnections = false);
      }
    }
  }

  Future<void> _testConnection(
    ScrapeSourceId source,
    Future<bool> Function() check,
  ) async {
    var status = _ScrapeSourceConnectionStatus.connected;
    Fc2CommunitySamplesUnavailable? unavailable;
    try {
      if (!await check()) status = _ScrapeSourceConnectionStatus.browserOnly;
    } on JavBusVerificationCancelledException {
      status = _ScrapeSourceConnectionStatus.verificationRequired;
    } on Fc2DbAgeConfirmationRequired {
      status = _ScrapeSourceConnectionStatus.verificationRequired;
    } on WebsiteVerificationRequiredException {
      status = _ScrapeSourceConnectionStatus.verificationRequired;
    } on Fc2CommunitySamplesUnavailable catch (error) {
      unavailable = error;
      status = error.verificationOffered
          ? _ScrapeSourceConnectionStatus.verificationRequired
          : _ScrapeSourceConnectionStatus.sampledWorksUnavailable;
    } on CatalogSourceException catch (error) {
      status = switch (error.status) {
        401 || 403 => _ScrapeSourceConnectionStatus.blocked,
        429 => _ScrapeSourceConnectionStatus.rateLimited,
        _ => _ScrapeSourceConnectionStatus.failed,
      };
    } on Object {
      status = _ScrapeSourceConnectionStatus.failed;
    }
    if (!mounted) return;
    setState(() {
      if (source == ScrapeSourceId.fc2cmadb) {
        _fc2SamplesUnavailable = unavailable;
      }
      _connectionStatuses[source] = status;
    });
  }

  Future<void> _showFc2SamplePages(
    Fc2CommunitySamplesUnavailable? results,
  ) async {
    if (_isTestingConnections) return;
    if (results == null || results.attempts.isEmpty) return;
    final choice = await showDialog<Fc2CommunityWorksDenied>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(AppLocalizations.of(context).catalogFc2SamplePages),
        children: [
          for (final attempt in results.attempts)
            ListTile(
              title: Text(attempt.uri.toString()),
              subtitle: Text('HTTP ${attempt.status}'),
              onTap: attempt.canOpenBrowser
                  ? () => Navigator.pop(context, attempt)
                  : null,
            ),
        ],
      ),
    );
    if (!mounted) return;
    if (choice != null) {
      await _testFc2Works(choice.performerId, (client) async {
        try {
          return await client.recheckCommunityWorks(choice);
        } on Fc2CommunityWorksDenied {
          throw results;
        }
      });
    }
  }

  Future<void> _testFc2Works(
    String performerId,
    Future<bool> Function(Fc2CatalogClient) check,
  ) async {
    if (_isTestingConnections) return;
    setState(() {
      _isTestingConnections = true;
      _connectionStatuses[ScrapeSourceId.fc2cmadb] =
          _ScrapeSourceConnectionStatus.testing;
    });
    final client = Fc2CatalogClient(
      websiteAccess: WebsiteSessionManager.forDatabase(widget.database).forSite,
    );
    try {
      await _testConnection(ScrapeSourceId.fc2cmadb, () async {
        final backgroundReadable = await check(client);
        await widget.database.setSetting(
          fc2CommunityConnectionPerformerKey,
          performerId,
        );
        return backgroundReadable;
      });
    } finally {
      client.close();
      if (mounted) setState(() => _isTestingConnections = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final tokens = widget.tokens;
    return _settingsExpansionCard(
      context: context,
      tokens: tokens,
      feedbackId: 'scrape-source-connection-status',
      title: localizations.scrapeSourceConnectionTitle,
      minVerticalPadding: 0,
      child: Column(
        spacing: AppLayoutTokens.settingsOptionGap,
        children: [
          for (final source in ScrapeSourceRegistry.connectionSources)
            _connectionStatusTile(context, source, tokens),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const ValueKey('scrape-source-retest-button'),
              onPressed: _isTestingConnections ? null : _testConnections,
              child: Text(
                _isTestingConnections
                    ? localizations.scrapeSourceTesting
                    : localizations.scrapeSourceRetest,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _connectionStatusTile(
    BuildContext context,
    ScrapeSourceId source,
    AppLayoutTokens tokens,
  ) {
    final localizations = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final status =
        _connectionStatuses[source] ?? _ScrapeSourceConnectionStatus.notTested;
    final unavailable = source == ScrapeSourceId.fc2cmadb
        ? _fc2SamplesUnavailable
        : null;
    final isCommunity = source == ScrapeSourceId.fc2cmadb;
    final canVerify =
        !_isTestingConnections &&
        unavailable?.attempts.any((attempt) => attempt.canOpenBrowser) == true;
    final sample = _fc2Samples[source];
    final western = _westernSamples[source];
    String imageStatus(WesternImageCheck check) => switch (check.dimensions) {
      final size? => '${size.width} × ${size.height}',
      null =>
        check.failed
            ? localizations.catalogImageDownloadFailed
            : localizations.dataNotFound,
    };
    final (label, color) = switch (status) {
      _ScrapeSourceConnectionStatus.notTested => (
        localizations.scrapeSourceNotTested,
        colorScheme.onSurfaceVariant,
      ),
      _ScrapeSourceConnectionStatus.testing => (
        localizations.scrapeSourceTesting,
        colorScheme.primary,
      ),
      _ScrapeSourceConnectionStatus.connected => (
        localizations.scrapeSourceConnected,
        colorScheme.tertiary,
      ),
      _ScrapeSourceConnectionStatus.failed => (
        localizations.scrapeSourceConnectionFailed,
        colorScheme.error,
      ),
      _ScrapeSourceConnectionStatus.verificationRequired => (
        localizations.scrapeSourceVerificationRequired,
        colorScheme.primary,
      ),
      _ScrapeSourceConnectionStatus.blocked => (
        localizations.scrapeStatusBlocked,
        colorScheme.error,
      ),
      _ScrapeSourceConnectionStatus.sampledWorksUnavailable => (
        localizations.catalogFc2SampleFailed,
        colorScheme.error,
      ),
      _ScrapeSourceConnectionStatus.browserOnly => (
        localizations.catalogFc2BrowserOnly,
        colorScheme.primary,
      ),
      _ScrapeSourceConnectionStatus.rateLimited => (
        localizations.scrapeStatusRateLimited,
        colorScheme.error,
      ),
    };
    final fc2StatusLabel =
        sample == null ||
            unavailable != null ||
            status == _ScrapeSourceConnectionStatus.browserOnly
        ? label
        : isCommunity && status == _ScrapeSourceConnectionStatus.connected
        ? localizations.catalogFc2ListAvailable
        : localizations.catalogFc2ListStatus(label);

    final name = _annotatedSourceLabel(
      context,
      _sourceLabel(localizations, source),
      note: source == ScrapeSourceId.adultEmbed
          ? localizations.scrapePortraitSupplementLabel
          : null,
    );
    final detailsStyle = Theme.of(context).textTheme.bodySmall;
    return ListTile(
      key: ValueKey('scrape-source-status-${source.name}'),
      minTileHeight: tokens.controlHeight,
      contentPadding: EdgeInsets.zero,
      minVerticalPadding: 0,
      title: Row(
        spacing: AppLayoutTokens.settingsOptionGap,
        children: [
          Expanded(flex: 2, child: name),
          Expanded(
            flex: 3,
            child: DefaultTextStyle.merge(
              style: detailsStyle,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    fc2StatusLabel,
                    textAlign: TextAlign.end,
                    style: TextStyle(color: color),
                  ),
                  if (sample != null)
                    Text(
                      textAlign: TextAlign.end,
                      localizations.catalogFc2ConnectionSample(
                        sample.singleWork
                            ? localizations.scrapeSourceConnected
                            : localizations.scrapeSourceConnectionFailed,
                        switch (sample.cover) {
                          final cover? => '${cover.width} × ${cover.height}',
                          null => localizations.dataNotFound,
                        },
                      ),
                    ),
                  if (western?.cover case final cover?)
                    Text(
                      localizations.catalogCoverCheck(imageStatus(cover)),
                      textAlign: TextAlign.end,
                    ),
                  if (western != null)
                    Text(
                      localizations.catalogPortraitCheck(
                        imageStatus(western.portrait),
                      ),
                      textAlign: TextAlign.end,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
      onTap: canVerify ? () => _showFc2SamplePages(unavailable) : null,
      trailing: canVerify
          ? const CenteredSettingsControl(child: Icon(Icons.chevron_right))
          : null,
    );
  }
}

class _ScrapeSourcesSettingsBody extends StatefulWidget {
  const _ScrapeSourcesSettingsBody({
    required this.database,
    required this.tokens,
  });

  final AppDatabase database;
  final AppLayoutTokens tokens;

  @override
  State<_ScrapeSourcesSettingsBody> createState() =>
      _ScrapeSourcesSettingsBodyState();
}

class _ScrapeSourcesSettingsBodyState
    extends State<_ScrapeSourcesSettingsBody> {
  late final Future<ScrapeSourceSettings> _settingsFuture;
  ScrapeSourceSettings? _settings;
  Future<void> _saveQueue = Future<void>.value();
  int _selectionVersion = 0;

  @override
  void initState() {
    super.initState();
    // This state is created for each category visit, so reopening the page
    // always reads the latest persisted selection instead of reusing the
    // SettingsView state's initial Future.
    _settingsFuture = _loadScrapeSourceSettings();
  }

  Future<ScrapeSourceSettings> _loadScrapeSourceSettings() async {
    return ScrapeSourceSettings.decodePreferences(
      await widget.database.getSetting(scrapeSourceSettingsKey),
    );
  }

  Future<void> _select({
    ScrapeSourceId? actressDetailsSource,
    List<ScrapeSourceId>? worksSources,
    ScrapeSourceId? aliasSource,
  }) async {
    final current = _settings;
    if (current == null) {
      return;
    }
    final next = current.copyWith(
      actressDetailsSource: actressDetailsSource,
      worksSources: worksSources,
      aliasSource: aliasSource,
    );
    final version = ++_selectionVersion;
    setState(() => _settings = next);
    final save = _saveQueue.then<void>(
      (_) => widget.database.setSetting(
        scrapeSourceSettingsKey,
        next.encode(asPreferences: true),
      ),
    );
    _saveQueue = save.catchError((_) {});
    try {
      await save;
    } catch (_) {
      if (!mounted || version != _selectionVersion) {
        return;
      }
      final persisted = await _loadScrapeSourceSettings();
      if (!mounted || version != _selectionVersion) {
        return;
      }
      setState(() => _settings = persisted);
      AppSnackBar.showError(
        context,
        AppLocalizations.of(context).scrapeSourceSaveFailed,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = widget.tokens;
    return FutureBuilder<ScrapeSourceSettings>(
      future: _settingsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text(l10n.scrapeSourceSaveFailed));
        }
        final settings = _settings ??= snapshot.requireData;
        return ListView(
          padding: EdgeInsets.zero,
          children: [
            for (final group in ScrapeWorksGroup.values) ...[
              if (group != ScrapeWorksGroup.values.first)
                const SizedBox(height: AppLayoutTokens.settingsOptionGap),
              _settingsExpansionCard(
                tokens: tokens,
                context: context,
                feedbackId: 'scrape-sources-${group.name}',
                title: _scrapeGroupLabel(l10n, group),
                minVerticalPadding: 0,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppLayoutTokens.settingsOptionGap,
                  children: [
                    if (group != ScrapeWorksGroup.western)
                      _scrapeNote(context, l10n.scrapeSourcePriorityHint),
                    _worksGroup(context, settings, tokens, group),
                    if (group == ScrapeWorksGroup.japanese) ...[
                      _scrapeNote(
                        context,
                        l10n.scrapeCategoryFallbackDescription,
                      ),
                      ..._japaneseMetadataSources(context, settings, tokens),
                    ],
                    if (group == ScrapeWorksGroup.western)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        minTileHeight: tokens.controlHeight,
                        minVerticalPadding: 0,
                        title: _annotatedSourceLabel(
                          context,
                          ScrapeSourceId.adultEmbed.catalogLabel!,
                          note: l10n.scrapePortraitSupplementLabel,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  List<Widget> _japaneseMetadataSources(
    BuildContext context,
    ScrapeSourceSettings settings,
    AppLayoutTokens tokens,
  ) {
    final l10n = AppLocalizations.of(context);
    final items = [
      for (final source in [ScrapeSourceId.avwiki, ScrapeSourceId.avbase])
        DropdownMenuItem(
          value: source,
          child: Text(_sourceLabel(l10n, source)),
        ),
    ];
    return [
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _scrapeDropdown(
            context,
            key: const ValueKey('scrape-actress-source'),
            tokens: tokens,
            title: l10n.scrapeSourceDetailsTitle,
            value: settings.actressDetailsSource,
            items: items,
            onChanged: (value) =>
                unawaited(_select(actressDetailsSource: value)),
          ),
          if (settings.fallbackActressDetailsSource case final fallback?)
            _scrapeNote(
              context,
              l10n.scrapeActressDetailsFallback(_sourceLabel(l10n, fallback)),
            ),
        ],
      ),
      _scrapeDropdown(
        context,
        key: const ValueKey('scrape-alias-source'),
        tokens: tokens,
        title: l10n.scrapeSourceAliasTitle,
        value: settings.aliasSource,
        items: items,
        onChanged: (value) => unawaited(_select(aliasSource: value)),
      ),
    ];
  }

  Widget _worksGroup(
    BuildContext context,
    ScrapeSourceSettings settings,
    AppLayoutTokens tokens,
    ScrapeWorksGroup group,
  ) {
    final l10n = AppLocalizations.of(context);
    final selected = settings.worksSources
        .where(group.sources.contains)
        .toList();
    final sources = [
      ...selected,
      ...group.sources.where((source) => !selected.contains(source)),
    ];

    void save(List<ScrapeSourceId> selection) {
      final latest = _settings ?? settings;
      unawaited(
        _select(
          worksSources: [
            for (final item in ScrapeWorksGroup.values)
              ...item == group
                  ? selection
                  : latest.worksSources.where(item.sources.contains),
          ],
        ),
      );
    }

    return ReorderableListView.builder(
      key: PageStorageKey('scrape-works-source-order-${group.name}'),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      itemCount: sources.length,
      onReorderItem: (oldIndex, newIndex) {
        final reordered = [...selected];
        final newPosition = newIndex.clamp(0, selected.length - 1);
        reordered.insert(newPosition, reordered.removeAt(oldIndex));
        save(reordered);
      },
      itemBuilder: (context, index) {
        final source = sources[index];
        final checked = index < selected.length;
        return Padding(
          key: ValueKey('scrape-work-source-row-${source.name}'),
          padding: EdgeInsets.only(
            bottom: index == sources.length - 1
                ? 0
                : AppLayoutTokens.settingsOptionGap,
          ),
          child: CheckboxListTile(
            key: ValueKey(
              'scrape-works-source-${checked ? 'selected' : 'available'}-${source.name}',
            ),
            contentPadding: const EdgeInsetsDirectional.only(
              end: AppLayoutTokens.settingsRadioInset,
            ),
            minTileHeight: tokens.controlHeight,
            minVerticalPadding: 0,
            value: checked,
            controlAffinity: ListTileControlAffinity.trailing,
            materialTapTargetSize: MaterialTapTargetSize.padded,
            title: Row(
              children: [
                Expanded(
                  child: _annotatedSourceLabel(
                    context,
                    _sourceLabel(l10n, source),
                    note:
                        ScrapeSourceRegistry.categoryEvidenceSources.contains(
                          source,
                        )
                        ? l10n.scrapeCategoryFallbackLabel
                        : null,
                  ),
                ),
                if (checked && selected.length > 1)
                  ReorderableDragStartListener(
                    index: index,
                    child: const SizedBox.square(
                      dimension: kMinInteractiveDimension,
                      child: Icon(Icons.drag_handle),
                    ),
                  ),
              ],
            ),
            onChanged: (_) {
              final latest = (_settings ?? settings).worksSources
                  .where(group.sources.contains)
                  .toList();
              if (!latest.remove(source)) latest.add(source);
              save(latest);
            },
          ),
        );
      },
    );
  }
}

String _scrapeGroupLabel(AppLocalizations l10n, ScrapeWorksGroup group) =>
    switch (group) {
      ScrapeWorksGroup.japanese => l10n.catalogJapaneseSources,
      ScrapeWorksGroup.fc2 => l10n.attrFc2,
      ScrapeWorksGroup.western => l10n.attrWestern,
    };

String _sourceLabel(AppLocalizations localizations, ScrapeSourceId source) {
  return switch (source) {
    ScrapeSourceId.javbus => localizations.scrapeSourceJavBus,
    ScrapeSourceId.avbase => localizations.scrapeSourceAvBase,
    ScrapeSourceId.avwiki => localizations.scrapeSourceAvWiki,
    ScrapeSourceId.fc2db ||
    ScrapeSourceId.fc2cmadb ||
    ScrapeSourceId.perverzija ||
    ScrapeSourceId.adultEmbed ||
    ScrapeSourceId.stashdb => source.catalogLabel!,
  };
}

Widget _annotatedSourceLabel(
  BuildContext context,
  String label, {
  String? note,
}) {
  if (note == null) return Text(label);
  return Wrap(
    spacing: 8,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [Text(label), _scrapeNote(context, note)],
  );
}

Widget _scrapeNote(BuildContext context, String label) {
  final theme = Theme.of(context);
  return Text(
    label,
    style: theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    ),
  );
}

Widget _scrapeDropdown<T>(
  BuildContext context, {
  required Key key,
  required AppLayoutTokens tokens,
  required String title,
  required T value,
  required List<DropdownMenuItem<T>> items,
  required ValueChanged<T?> onChanged,
}) {
  return ConstrainedBox(
    key: key,
    constraints: BoxConstraints(minHeight: tokens.controlHeight),
    child: AppDropdownField<T>(
      initialValue: value,
      isExpanded: true,
      dropdownColor: Theme.of(context).colorScheme.surfaceContainer,
      borderRadius: BorderRadius.circular(AppShapeTokens.popupMenuRadius),
      icon: const CenteredSettingsControl(child: Icon(Icons.arrow_drop_down)),
      decoration: InputDecoration(
        labelText: title,
        isDense: true,
        filled: false,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        contentPadding: const EdgeInsets.symmetric(vertical: 8),
      ),
      items: items,
      onChanged: onChanged,
    ),
  );
}
