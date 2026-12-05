import 'dart:math';

import 'package:flutter/material.dart';

import '../core/database.dart';
import '../l10n/app_localizations.dart';

typedef CatalogCard = ({int? id, String name});

Future<CatalogCard?> showCatalogCardPicker(
  BuildContext context,
  AppDatabase db, {
  Set<int> suggestedIds = const {},
  String? newCardName,
}) async {
  final rows = await db.getAllActresses(sortBy: '名稱 (A-Z)');
  if (!context.mounted) return null;
  final l10n = AppLocalizations.of(context);
  final cards = [
    for (final suggested in [true, false])
      for (final row in rows)
        if (suggestedIds.contains(row['id']) == suggested)
          (id: row['id'] as int, name: row['name'] as String),
  ];
  var search = '';
  final selection = await showDialog<CatalogCard>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        final matches = cards
            .where((card) => card.name.toLowerCase().contains(search))
            .toList(growable: false);
        return AlertDialog(
          title: Text(l10n.catalogChooseCard),
          content: SizedBox(
            width: 440,
            height: min(360, MediaQuery.sizeOf(context).height * .45),
            child: Column(
              children: [
                TextField(
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    labelText: l10n.searchNameHint,
                  ),
                  onChanged: (value) =>
                      setState(() => search = value.trim().toLowerCase()),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: matches.isEmpty
                      ? Center(child: Text(l10n.noData))
                      : ListView.builder(
                          itemCount: matches.length,
                          itemBuilder: (context, index) {
                            final card = matches[index];
                            return ListTile(
                              leading: const Icon(Icons.person_outline),
                              title: Text(card.name),
                              subtitle: suggestedIds.contains(card.id)
                                  ? Text(l10n.catalogSuggestedCard)
                                  : null,
                              onTap: () => Navigator.pop(context, card),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.cancel),
            ),
            if (newCardName != null)
              TextButton(
                onPressed: () => Navigator.pop<CatalogCard>(context, (
                  id: null,
                  name: newCardName,
                )),
                child: Text(l10n.catalogNewCard),
              ),
          ],
        );
      },
    ),
  );
  if (selection == null || selection.id != null || !context.mounted) {
    return selection;
  }
  final name = await showCatalogTextDialog(
    context,
    title: l10n.catalogNewCard,
    label: l10n.actressNameRequired,
    action: l10n.catalogSave,
    initial: selection.name,
  );
  return name == null || name.isEmpty ? null : (id: null, name: name);
}

Future<String?> showCatalogTextDialog(
  BuildContext context, {
  required String title,
  required String label,
  required String action,
  String initial = '',
  String? supportingLabel,
  bool obscure = false,
}) {
  var value = initial;
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: TextFormField(
        initialValue: initial,
        obscureText: obscure,
        autocorrect: false,
        enableSuggestions: !obscure,
        decoration: InputDecoration(
          labelText: label,
          helperText: supportingLabel,
        ),
        onChanged: (text) => value = text,
        onFieldSubmitted: (_) => Navigator.pop(context, value.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(AppLocalizations.of(context).cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, value.trim()),
          child: Text(action),
        ),
      ],
    ),
  );
}
