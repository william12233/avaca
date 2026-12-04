import 'package:flutter/material.dart';

import '../components/app_snackbar.dart';
import '../core/database.dart';
import '../l10n/app_localizations.dart';
import '../models/catalog_identity.dart';
import '../services/catalog/fc2_source.dart';
import '../services/scrape/scrape_models.dart';
import '../services/works_scrape_service.dart';
import '../services/website_session_manager.dart';
import 'catalog_card_picker.dart';
import 'work_detail_view.dart';

class Fc2LookupView extends StatefulWidget {
  const Fc2LookupView({super.key, required this.db, this.lookupProduct});

  final AppDatabase db;
  final Future<Fc2Lookup> Function(String productId)? lookupProduct;

  @override
  State<Fc2LookupView> createState() => _Fc2LookupViewState();
}

class _Fc2LookupViewState extends State<Fc2LookupView> {
  final _number = TextEditingController();
  Fc2Lookup? _lookup;
  bool _busy = false;
  bool _confirming = false;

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
    });
    try {
      final result = await (widget.lookupProduct ?? _lookupProduct)(productId);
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

  Future<Fc2Lookup> _lookupProduct(String productId) async {
    final client = _client();
    try {
      return await client.lookup(productId, includeOtherCovers: true);
    } finally {
      client.close();
    }
  }

  Future<void> _saveWork(
    ScrapeWorkDetails work, {
    String? newCardName,
    String? selectedPerformerName,
  }) async {
    final service = WorksScrapeService(db: widget.db, sources: const {});
    try {
      await service.saveFc2Work(
        work,
        newCardName: newCardName,
        selectedPerformerName: selectedPerformerName,
      );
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

  Future<void> _createCard(
    CatalogPerformer person,
    ScrapeWorkDetails work,
  ) async {
    if (_busy || _confirming) return;
    final l10n = AppLocalizations.of(context);
    _confirming = true;
    try {
      final name = await showCatalogTextDialog(
        context,
        title: l10n.catalogNewCard,
        label: l10n.actressNameRequired,
        action: l10n.catalogSave,
        initial: person.name,
        supportingLabel: l10n.attrFc2,
      );
      if (name == null || name.isEmpty || !mounted) return;
      setState(() => _busy = true);
      await _saveWork(
        work,
        newCardName: name,
        selectedPerformerName: person.name,
      );
      if (mounted) Navigator.pop(context);
    } on DuplicateActressNameException {
      if (mounted) AppSnackBar.showInfo(context, l10n.alreadyInCollection);
    } on Exception {
      if (mounted) AppSnackBar.showError(context, l10n.scrapeFailed);
    } finally {
      _confirming = false;
      if (mounted && _busy) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lookup = _lookup;
    final work = lookup?.work;
    final people = {
      for (final person in lookup?.performers ?? const <CatalogPerformer>[])
        (person.source, person.id): person,
    }.values;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.catalogFc2Lookup)),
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
              ],
              if (work != null) ...[
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(work.title),
                  subtitle: Text(
                    [
                      [work.code, ?work.releaseDate].join(' · '),
                      if (work.publisher case final seller?)
                        '${l10n.fc2Seller}：$seller',
                      if (work.durationMinutes case final minutes?)
                        '${l10n.workRuntime}：${l10n.durationMinutes(minutes)}',
                    ].join('\n'),
                  ),
                ),
                const Divider(),
              ],
              if (work != null && people.isEmpty) Text(l10n.catalogNoCast),
              if (work != null) ...[
                if (people.isNotEmpty) Text(l10n.workActresses),
                for (final person in people)
                  ListTile(
                    key: ValueKey(
                      'fc2-${person.source.storageValue}-${person.id}',
                    ),
                    title: Text(person.name),
                    subtitle: Text(person.source.catalogLabel!),
                    trailing: const Icon(Icons.person_add_alt_1_outlined),
                    onTap: _busy ? null : () => _createCard(person, work),
                  ),
                if (people.isEmpty)
                  TextButton(
                    onPressed: _busy ? null : () => _saveUnidentified(work),
                    child: Text(l10n.catalogSaveUnidentified),
                  ),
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
