import 'package:flutter/material.dart';

import '../components/app_snackbar.dart';
import '../core/database.dart';
import '../l10n/app_localizations.dart';
import '../models/catalog_identity.dart';
import '../models/scrape_job.dart';
import '../models/scrape_source_settings.dart';
import '../services/catalog/fc2_source.dart';
import '../services/scrape/scrape_models.dart';
import '../services/works_scrape_service.dart';
import '../services/website_session_manager.dart';
import 'catalog_card_picker.dart';
import 'work_detail_view.dart';

class Fc2LookupView extends StatefulWidget {
  const Fc2LookupView({
    super.key,
    required this.db,
    this.onCardConfirmed,
    this.pickerSources,
    this.suggestedCodes = const [],
  }) : assert(onCardConfirmed != null || pickerSources != null);

  final AppDatabase db;
  final Future<ScrapeJob?> Function(BuildContext, int)? onCardConfirmed;
  final List<ScrapeSourceId>? pickerSources;
  final List<String> suggestedCodes;

  @override
  State<Fc2LookupView> createState() => _Fc2LookupViewState();
}

class _Fc2LookupViewState extends State<Fc2LookupView> {
  final _number = TextEditingController();
  final _selected = <ScrapeSourceId, CatalogPerformer>{};
  final _added = <CatalogPerformer>[];
  List<ScrapeSourceId> _enabledSources = const [];
  Fc2Lookup? _lookup;
  bool _busy = false;

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  Fc2CatalogClient _client() => Fc2CatalogClient(
    websiteAccess: WebsiteSessionManager.forDatabase(widget.db).forSite,
  );

  Future<void> _search() async {
    if (_busy) return;
    final productId = fc2ProductId(_number.text, allowBare: true);
    if (productId == null) {
      AppSnackBar.showError(
        context,
        AppLocalizations.of(context).catalogInvalidFc2Number,
      );
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _lookup = null;
      _selected.clear();
      _added.clear();
    });
    try {
      final sources =
          widget.pickerSources ??
          ScrapeSourceSettings.decodePreferences(
            await widget.db.getSetting(scrapeSourceSettingsKey),
          ).worksSources.where((source) => source.isFc2).toList();
      if (!mounted) return;
      if (sources.isEmpty) {
        AppSnackBar.showInfo(
          context,
          AppLocalizations.of(context).catalogNoEnabledSources,
        );
        return;
      }
      _enabledSources = sources;
      final client = _client();
      final Fc2Lookup result;
      try {
        result = await client.lookup(
          productId,
          sources: sources,
          includeOtherCovers: true,
        );
      } finally {
        client.close();
      }
      if (!mounted) return;
      setState(() => _lookup = result);
    } on Exception {
      if (mounted) {
        AppSnackBar.showError(
          context,
          AppLocalizations.of(context).scrapeFailed,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addProfile() async {
    final l10n = AppLocalizations.of(context);
    final input = await showCatalogTextDialog(
      context,
      title: l10n.catalogAddProfile,
      label: l10n.catalogProfileUrl,
      action: l10n.search,
    );
    if (input == null || !mounted) return;
    final profile = Fc2CatalogClient.readPerformerUrl(input);
    if (profile == null || !_enabledSources.contains(profile.$1)) {
      AppSnackBar.showError(context, l10n.catalogProfileUrl);
      return;
    }
    setState(() => _busy = true);
    try {
      final client = _client();
      final String? name;
      try {
        name = (await client.profile(profile.$1, profile.$2, 1)).name;
      } finally {
        client.close();
      }
      if (name == null) throw const FormatException('Profile name missing.');
      if (!mounted) return;
      final performer = CatalogPerformer(
        source: profile.$1,
        id: profile.$2,
        name: name,
      );
      setState(() {
        _added.removeWhere(
          (person) =>
              person.source == performer.source && person.id == performer.id,
        );
        _added.add(performer);
      });
    } on Exception {
      if (mounted) {
        AppSnackBar.showError(
          context,
          l10n.catalogSourceIncomplete(profile.$1.catalogLabel!),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveWork(ScrapeWorkDetails work, {int? actressId}) async {
    final service = WorksScrapeService(db: widget.db, sources: const {});
    try {
      await service.saveFc2Work(work, actressId: actressId);
    } finally {
      service.close();
    }
  }

  Future<void> _saveUnidentified(ScrapeWorkDetails work) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      await _saveWork(work);
      if (mounted) {
        AppSnackBar.showSuccess(context, l10n.catalogUnidentifiedSaved);
      }
    } on Object {
      if (mounted) AppSnackBar.showError(context, l10n.scrapeFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import(ScrapeWorkDetails work) async {
    final l10n = AppLocalizations.of(context);
    final selected = _selected.values.toList(growable: false);
    if (selected.isEmpty) return;
    if (widget.pickerSources != null) {
      Navigator.pop(context, selected);
      return;
    }
    setState(() => _busy = true);
    try {
      final suggested = await widget.db.findCatalogCardCandidates(
        selected.expand((person) => [person.name, ...person.aliases]),
      );
      for (final performer in selected) {
        final owner = await widget.db.getCatalogPerformerOwner(performer);
        if (owner != null) suggested.add(owner);
      }
      if (!mounted) return;
      final card = await showCatalogCardPicker(
        context,
        widget.db,
        suggestedIds: suggested,
        newCardName: selected.first.name,
      );
      if (card == null || !mounted) return;
      final id = await widget.db.confirmCatalogPerformers(
        actressId: card.id,
        actressName: card.name,
        performers: selected,
      );
      await _saveWork(work, actressId: id);
      if (!mounted) return;
      final job = await widget.onCardConfirmed!(context, id);
      if (!mounted || job == null) return;
      await Navigator.pushNamed(context, '/scrape-job/${job.id}');
    } on Object {
      if (mounted) AppSnackBar.showError(context, l10n.catalogBindingFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lookup = _lookup;
    final work = lookup?.work;
    final people = {
      for (final person in [...?lookup?.performers, ..._added])
        (person.source, person.id): person,
    }.values;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.catalogFc2Lookup),
        actions: [
          if (widget.pickerSources != null)
            TextButton(
              onPressed: _busy ? null : () => Navigator.pop(context),
              child: Text(l10n.catalogSkipSource),
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextField(
                key: const Key('fc2-product-number'),
                controller: _number,
                enabled: !_busy,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _search(),
                decoration: InputDecoration(
                  labelText: l10n.catalogFc2Number,
                  hintText: 'FC2-PPV-1234567',
                  suffixIcon: IconButton(
                    tooltip: l10n.search,
                    onPressed: _busy ? null : _search,
                    icon: const Icon(Icons.search),
                  ),
                ),
              ),
              if (widget.suggestedCodes.isNotEmpty)
                Wrap(
                  spacing: 8,
                  children: [
                    for (final code in widget.suggestedCodes)
                      ActionChip(
                        label: Text(code),
                        onPressed: _busy
                            ? null
                            : () {
                                _number.text = code;
                                _search();
                              },
                      ),
                  ],
                ),
              if (_busy) const LinearProgressIndicator(),
              if (lookup != null) ...[
                const SizedBox(height: 16),
                if (lookup.needsAgeConfirmation)
                  ListTile(
                    leading: const Icon(Icons.key_outlined),
                    title: Text(l10n.catalogFc2AgeRequired),
                    trailing: TextButton(
                      onPressed: _busy ? null : _search,
                      child: Text(l10n.catalogRetrySources),
                    ),
                  ),
                if (lookup.unavailableSources.isNotEmpty)
                  ListTile(
                    leading: const Icon(Icons.info_outline),
                    title: Text(
                      l10n.catalogSourceIncomplete(
                        lookup.unavailableSources.join(' · '),
                      ),
                    ),
                    trailing: IconButton(
                      tooltip: l10n.catalogRetrySources,
                      onPressed: _busy ? null : _search,
                      icon: const Icon(Icons.replay),
                    ),
                  ),
                if (work == null && lookup.unavailableSources.isEmpty)
                  Center(child: Text(l10n.dataNotFound)),
                if (work != null) ...[
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(work.title),
                    subtitle: Text(
                      [work.code, ?work.releaseDate, ?work.studio].join(' · '),
                    ),
                  ),
                  const Divider(),
                  Text(
                    people.isEmpty
                        ? l10n.catalogNoCast
                        : l10n.catalogCastSelection,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final person in people)
                        FilterChip(
                          key: ValueKey(
                            'fc2-${person.source.storageValue}-${person.id}',
                          ),
                          label: Text(
                            '${person.name} · ${person.source.catalogLabel}',
                          ),
                          selected: _selected[person.source]?.id == person.id,
                          onSelected: _busy
                              ? null
                              : (checked) => setState(() {
                                  if (checked) {
                                    _selected[person.source] = person;
                                  } else {
                                    _selected.remove(person.source);
                                  }
                                }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (people.isEmpty && widget.pickerSources == null)
                        FilledButton.icon(
                          onPressed: _busy
                              ? null
                              : () => _saveUnidentified(work),
                          icon: const Icon(Icons.bookmark_add_outlined),
                          label: Text(l10n.catalogSaveUnidentified),
                        )
                      else if (people.isNotEmpty)
                        FilledButton(
                          onPressed: _busy || _selected.isEmpty
                              ? null
                              : () => _import(work),
                          child: Text(l10n.catalogImportWorks),
                        ),
                      if (widget.pickerSources == null &&
                          people.isNotEmpty &&
                          _selected.isEmpty)
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => _saveUnidentified(work),
                          child: Text(l10n.catalogSaveUnidentified),
                        ),
                      TextButton(
                        onPressed: _busy ? null : _addProfile,
                        child: Text(l10n.catalogAddProfile),
                      ),
                    ],
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class UnidentifiedWorksView extends StatefulWidget {
  const UnidentifiedWorksView({super.key, required this.db});

  final AppDatabase db;

  @override
  State<UnidentifiedWorksView> createState() => _UnidentifiedWorksViewState();
}

class _UnidentifiedWorksViewState extends State<UnidentifiedWorksView> {
  late Future<List<Map<String, Object?>>> _works;
  bool _assigning = false;

  @override
  void initState() {
    super.initState();
    _works = widget.db.getUnidentifiedWorks();
  }

  Future<void> _assign(int workId) async {
    setState(() => _assigning = true);
    try {
      final card = await showCatalogCardPicker(context, widget.db);
      if (card?.id == null || !mounted) return;
      await widget.db.assignUnidentifiedWork(workId, card!.id!);
      if (mounted) setState(() => _works = widget.db.getUnidentifiedWorks());
    } on Object {
      if (mounted) {
        AppSnackBar.showError(
          context,
          AppLocalizations.of(context).scrapeFailed,
        );
      }
    } finally {
      if (mounted) setState(() => _assigning = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.catalogUnidentified)),
      body: FutureBuilder<List<Map<String, Object?>>>(
        future: _works,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text(l10n.loadFailedGeneric));
          }
          final works = snapshot.data ?? const [];
          if (works.isEmpty) return Center(child: Text(l10n.noData));
          return ListView.builder(
            itemCount: works.length,
            itemBuilder: (context, index) {
              final work = works[index];
              final id = work['id'] as int;
              return ListTile(
                key: ValueKey('unidentified-work-$id'),
                title: Text(work['title'] as String),
                subtitle: Text(work['code'] as String),
                onTap: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => WorkDetailView(db: widget.db, workId: id),
                  ),
                ),
                trailing: IconButton(
                  tooltip: l10n.catalogAssignWork,
                  onPressed: _assigning ? null : () => _assign(id),
                  icon: const Icon(Icons.person_add_alt_1_outlined),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
