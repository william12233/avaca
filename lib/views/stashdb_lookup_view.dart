import 'package:flutter/material.dart';

import '../components/app_snackbar.dart';
import '../components/website_verification_dialog.dart';
import '../core/database.dart';
import '../l10n/app_localizations.dart';
import '../models/catalog_identity.dart';
import '../models/scrape_source_settings.dart';
import '../services/catalog/confirmed_catalog_source.dart';
import '../services/catalog/stashdb_source.dart';
import '../services/website_verification.dart';

enum StashDbKeyUpdate { saved, removed }

Future<StashDbKeyUpdate?> editStashDbKey(
  BuildContext context,
  AppDatabase db,
) async {
  final l10n = AppLocalizations.of(context);
  try {
    final current = await db.getSetting(stashDbApiKeySetting) ?? '';
    if (!context.mounted) return null;
    final browser = WebsiteBrowserEnvironment.loadFor(context);
    return await showDialog<StashDbKeyUpdate>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          _StashDbKeyDialog(initial: current, browser: browser, database: db),
    );
  } on Exception {
    if (context.mounted) {
      AppSnackBar.showError(context, l10n.scrapeSourceSaveFailed);
    }
    return null;
  }
}

Future<void> _checkStashDbKey(String key) async {
  final client = StashDbClient(key);
  try {
    await client.checkConnection();
  } finally {
    client.close();
  }
}

class _StashDbKeyDialog extends StatefulWidget {
  const _StashDbKeyDialog({
    required this.initial,
    required this.browser,
    required this.database,
  });

  final String initial;
  final Future<WebsiteBrowserAvailability>? browser;
  final AppDatabase database;

  @override
  State<_StashDbKeyDialog> createState() => _StashDbKeyDialogState();
}

class _StashDbKeyDialogState extends State<_StashDbKeyDialog> {
  late final _key = TextEditingController(text: widget.initial);
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  Future<void> _save({bool remove = false}) async {
    final key = remove ? '' : _key.text.trim();
    if (_saving || (!remove && key.isEmpty)) return;
    FocusScope.of(context).unfocus();
    final l10n = AppLocalizations.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });

    String? error;
    try {
      if (!remove) {
        if (!RegExp(r'^[\x21-\x7e]+$').hasMatch(key)) {
          throw const CatalogSourceException(
            ScrapeSourceId.stashdb,
            'Invalid API key format.',
            status: 401,
          );
        }
        await _checkStashDbKey(key);
      }
    } on CatalogSourceException catch (failure) {
      error = switch (failure.status) {
        401 || 403 => l10n.catalogStashKeyRejected,
        429 => l10n.scrapeStatusRateLimited,
        _ => l10n.scrapeSourceConnectionFailed,
      };
    } on Exception {
      error = l10n.scrapeSourceConnectionFailed;
    }
    if (!mounted) return;
    if (error == null) {
      try {
        await widget.database.setSetting(stashDbApiKeySetting, key);
      } on Exception {
        error = l10n.scrapeSourceSaveFailed;
      }
      if (!mounted) return;
    }
    if (error == null) {
      Navigator.of(
        context,
      ).pop(remove ? StashDbKeyUpdate.removed : StashDbKeyUpdate.saved);
    } else {
      setState(() {
        _saving = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: !_saving,
      child: Dialog.fullscreen(
        child: Scaffold(
          appBar: AppBar(
            title: Text(l10n.catalogStashKey),
            leading: IconButton(
              icon: const Icon(Icons.close),
              tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
              onPressed: _saving ? null : () => Navigator.of(context).pop(),
            ),
          ),
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => Column(
                children: [
                  Expanded(
                    child: FutureBuilder<WebsiteBrowserAvailability>(
                      future: widget.browser,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        final browser = snapshot.data;
                        if (browser == null || !browser.embedded) {
                          return Center(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Text(l10n.catalogStashBrowserUnavailable),
                            ),
                          );
                        }
                        return WebsiteBrowser(
                          site: WebsiteVerificationSite.stashdb,
                          uri: Uri.https('stashdb.org', '/'),
                          environment: browser.environment,
                        );
                      },
                    ),
                  ),
                  if (_saving) const LinearProgressIndicator(),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: constraints.maxHeight * 0.7,
                    ),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(l10n.catalogStashKeyInstructions),
                          const SizedBox(height: 12),
                          TextField(
                            key: const Key('stashdb-api-key-input'),
                            controller: _key,
                            enabled: !_saving,
                            obscureText: true,
                            enableSuggestions: false,
                            autocorrect: false,
                            onChanged: (_) => setState(() => _error = null),
                            onSubmitted: (_) => _save(),
                            decoration: InputDecoration(
                              labelText: l10n.catalogStashKey,
                              errorText: _error,
                              errorMaxLines: 3,
                            ),
                          ),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: _saving || _key.text.trim().isEmpty
                                ? null
                                : _save,
                            child: Text(l10n.catalogStashVerifyAndSave),
                          ),
                          if (widget.initial.isNotEmpty)
                            TextButton(
                              onPressed: _saving
                                  ? null
                                  : () => _save(remove: true),
                              child: Text(l10n.catalogStashRemoveKey),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class StashDbLookupView extends StatefulWidget {
  const StashDbLookupView({
    super.key,
    required this.db,
    required this.name,
    required this.aliases,
  });

  final AppDatabase db;
  final String name;
  final List<String> aliases;

  @override
  State<StashDbLookupView> createState() => _StashDbLookupViewState();
}

class _StashDbLookupViewState extends State<StashDbLookupView> {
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
        title: Text(l10n.catalogStashSearch),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context),
            child: Text(l10n.catalogSkipSource),
          ),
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
          child: ListView(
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
              for (final person in _results ?? const <CatalogPerformer>[])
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
