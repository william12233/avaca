import 'package:flutter/material.dart';

import '../components/frame_image.dart';

import '../components/app_snackbar.dart';
import '../components/perverzija_credit.dart';
import '../l10n/app_localizations.dart';
import '../models/catalog_identity.dart';
import '../models/scrape_source_settings.dart';
import '../services/catalog/confirmed_catalog_source.dart';
import '../services/catalog/catalog_image.dart';
import '../services/catalog/public_western_catalog.dart';

class CatalogPerformerLookupView extends StatefulWidget {
  const CatalogPerformerLookupView({
    super.key,
    required this.name,
    required this.aliases,
    required this.source,
  });

  final String name;
  final List<String> aliases;
  final ScrapeSourceId source;

  @override
  State<CatalogPerformerLookupView> createState() =>
      _CatalogPerformerLookupViewState();
}

class _CatalogPerformerLookupViewState
    extends State<CatalogPerformerLookupView> {
  String get _sourceLabel => widget.source.catalogLabel!;
  late final _name = TextEditingController(text: widget.name);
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
      final client = PublicWesternCatalogClient(widget.source);
      try {
        final result = await client.search(name);
        if (mounted) setState(() => _results = result);
      } finally {
        client.close();
      }
    } on CatalogSourceException catch (error) {
      if (!mounted) return;
      setState(
        () => _notice = switch (error.status) {
          429 => l10n.scrapeStatusRateLimited,
          _ => l10n.catalogSourceIncomplete(_sourceLabel),
        },
      );
    } on Exception {
      if (mounted) {
        setState(() => _notice = l10n.catalogSourceIncomplete(_sourceLabel));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirm(CatalogPerformer person) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      CatalogImage? portrait;
      final client = PublicWesternCatalogClient(widget.source);
      try {
        final uri = await client.portrait(person.id);
        if (uri != null) portrait = await bestCatalogImage([uri]);
      } on Exception {
        // A portrait preview is optional for confirming the listing.
      } finally {
        client.close();
      }
      if (!mounted) return;
      final preview = portrait;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l10n.catalogConfirmImport),
          scrollable: true,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${person.name} · $_sourceLabel\n${widget.name}'),
              if (preview != null) ...[
                const SizedBox(height: 8),
                FrameImage.memory(
                  preview.bytes,
                  height: 180,
                  fit: BoxFit.contain,
                ),
                Text(
                  '${preview.dimensions.width} × ${preview.dimensions.height}',
                ),
              ],
              if (widget.source == perverzijaSource) const PerverzijaCredit(),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(
                widget.source == adultEmbedSource
                    ? l10n.done
                    : l10n.catalogImportWorks,
              ),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      Navigator.pop(context, person);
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
        title: Text(_sourceLabel),
        actions: [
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
                key: Key('${widget.source.storageValue}-performer-search'),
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
                        onPressed: _busy ? null : () => _search(alias: alias),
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
              if (widget.source == perverzijaSource &&
                  _results?.isNotEmpty == true)
                const PerverzijaCredit(),
              for (final person in _results ?? const <CatalogPerformer>[])
                ListTile(
                  key: ValueKey('${widget.source.storageValue}-${person.id}'),
                  leading: const Icon(Icons.person_outline),
                  title: Text(person.name),
                  subtitle:
                      [
                        person.description,
                        ...person.aliases,
                      ].whereType<String>().every((item) => item.isEmpty)
                      ? null
                      : Text(
                          [?person.description, ...person.aliases].join(' · '),
                        ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _busy ? null : () => _confirm(person),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
