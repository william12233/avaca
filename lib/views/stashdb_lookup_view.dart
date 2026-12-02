import 'package:flutter/material.dart';

import '../components/app_snackbar.dart';
import '../core/database.dart';
import '../l10n/app_localizations.dart';
import '../models/catalog_identity.dart';
import '../models/scrape_source_settings.dart';
import '../services/catalog/confirmed_catalog_source.dart';
import '../services/catalog/stashdb_source.dart';
import '../services/scrape_job_coordinator.dart';
import 'catalog_card_picker.dart';

Future<bool> editStashDbKey(BuildContext context, AppDatabase db) async {
  final l10n = AppLocalizations.of(context);
  try {
    final current = await db.getSetting(stashDbApiKeySetting) ?? '';
    if (!context.mounted) return false;
    final value = await showCatalogTextDialog(
      context,
      title: l10n.catalogStashKey,
      label: l10n.catalogStashKey,
      action: l10n.catalogSave,
      initial: current,
      obscure: true,
    );
    if (value == null) return false;
    await db.setSetting(stashDbApiKeySetting, value);
    return true;
  } on Exception {
    if (context.mounted) {
      AppSnackBar.showError(context, l10n.scrapeSourceSaveFailed);
    }
    return false;
  }
}

class StashDbLookupView extends StatefulWidget {
  const StashDbLookupView({
    super.key,
    required this.db,
    required this.coordinator,
    required this.actressId,
    required this.name,
    required this.aliases,
  });

  final AppDatabase db;
  final ScrapeJobCoordinator coordinator;
  final int actressId;
  final String name;
  final List<String> aliases;

  @override
  State<StashDbLookupView> createState() => _StashDbLookupViewState();
}

class _StashDbLookupViewState extends State<StashDbLookupView> {
  late final _name = TextEditingController(text: widget.name);
  late final _saved = widget.db.getCatalogPerformers(widget.actressId);
  List<CatalogPerformer>? _results;
  bool _busy = false;
  String? _notice;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _search({String? alias}) async {
    if (_busy) return;
    if (alias != null) _name.text = alias;
    final name = _name.text.trim();
    if (name.isEmpty) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _notice = null;
      _results = null;
    });
    try {
      final key = (await widget.db.getSetting(stashDbApiKeySetting))?.trim();
      if (!mounted) return;
      if (key == null || key.isEmpty) {
        setState(() => _notice = l10n.catalogStashKeyNeeded);
        return;
      }
      final client = StashDbClient(key);
      try {
        final result = await client.search(name);
        if (mounted) setState(() => _results = result);
      } finally {
        client.close();
      }
    } on CatalogSourceException catch (error) {
      if (!mounted) return;
      setState(
        () => _notice = error.status == 401 || error.status == 403
            ? l10n.catalogStashKeyNeeded
            : l10n.catalogSourceIncomplete('StashDB'),
      );
    } on Exception {
      if (mounted) {
        setState(() => _notice = l10n.catalogSourceIncomplete('StashDB'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirm(CatalogPerformer person) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      final key = (await widget.db.getSetting(stashDbApiKeySetting))?.trim();
      if (!mounted) return;
      if (key == null || key.isEmpty) {
        setState(() => _notice = l10n.catalogStashKeyNeeded);
        return;
      }
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l10n.catalogConfirmImport),
          content: Text('${person.name} · StashDB\n${widget.name}'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.catalogImportWorks),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      await widget.db.confirmCatalogPerformers(
        actressId: widget.actressId,
        actressName: widget.name,
        performers: [person],
      );
      final job = await widget.coordinator.enqueueCatalog(
        actressId: widget.actressId,
        actressName: widget.name,
        performers: [person],
      );
      if (mounted) {
        await Navigator.pushReplacementNamed(context, '/scrape-job/${job.id}');
      }
    } on Object {
      if (mounted) AppSnackBar.showError(context, l10n.catalogBindingFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.catalogStashSearch),
        actions: [
          IconButton(
            tooltip: l10n.catalogStashKey,
            onPressed: _busy ? null : () => editStashDbKey(context, widget.db),
            icon: const Icon(Icons.key_outlined),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: FutureBuilder<List<CatalogPerformer>>(
            future: _saved,
            builder: (context, snapshot) {
              final stored = snapshot.data
                  ?.where((person) => person.source == ScrapeSourceId.stashdb)
                  .firstOrNull;
              final candidates = _results ?? [?stored];
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  TextField(
                    key: const Key('stashdb-performer-search'),
                    controller: _name,
                    enabled: !_busy,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _search(),
                    decoration: InputDecoration(
                      labelText: l10n.searchNameHint,
                      suffixIcon: IconButton(
                        tooltip: l10n.search,
                        onPressed: _busy ? null : () => _search(),
                        icon: const Icon(Icons.search),
                      ),
                    ),
                  ),
                  if (widget.aliases.isNotEmpty)
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final alias in widget.aliases)
                          ActionChip(
                            label: Text(alias),
                            onPressed: _busy
                                ? null
                                : () => _search(alias: alias),
                          ),
                      ],
                    ),
                  if (_busy) const LinearProgressIndicator(),
                  if (_notice case final String notice)
                    ListTile(
                      leading: const Icon(Icons.info_outline),
                      title: Text(notice),
                    ),
                  if (_results?.isEmpty == true)
                    ListTile(title: Text(l10n.dataNotFound)),
                  for (final person in candidates)
                    ListTile(
                      key: ValueKey('stashdb-${person.id}'),
                      leading: const Icon(Icons.person_outline),
                      title: Text(person.name),
                      subtitle:
                          [
                            person.description,
                            ...person.aliases,
                          ].whereType<String>().isEmpty
                          ? null
                          : Text(
                              [
                                ?person.description,
                                ...person.aliases,
                              ].join(' · '),
                            ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _busy ? null : () => _confirm(person),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
