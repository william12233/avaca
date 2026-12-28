part of 'detail_view.dart';

class _AliasesDialog extends StatefulWidget {
  const _AliasesDialog({required this.initialAliases, required this.onSave});

  final List<String> initialAliases;
  final Future<bool> Function(Iterable<String> aliases) onSave;

  @override
  State<_AliasesDialog> createState() => _AliasesDialogState();
}

class _AliasesDialogState extends State<_AliasesDialog> {
  late final List<String> aliases;
  final inputController = TextEditingController();
  var saving = false;

  @override
  void initState() {
    super.initState();
    aliases = widget.initialAliases.toList();
  }

  @override
  void dispose() {
    inputController.dispose();
    super.dispose();
  }

  Future<void> _addAlias() async {
    final value = inputController.text.trim();
    if (value.isEmpty ||
        saving ||
        aliases.any((alias) => alias.toLowerCase() == value.toLowerCase())) {
      return;
    }

    final previousInput = inputController.text;
    setState(() {
      aliases.add(value);
      inputController.clear();
      saving = true;
    });

    final success = await widget.onSave(List.unmodifiable(aliases));
    if (!mounted) return;
    if (success) {
      setState(() => saving = false);
      return;
    }

    setState(() {
      aliases.remove(value);
      inputController.text = previousInput;
      saving = false;
    });
    _showSaveError();
  }

  Future<void> _removeAlias(String alias) async {
    if (saving) return;

    final index = aliases.indexOf(alias);
    if (index == -1) return;

    final removed = aliases.removeAt(index);
    setState(() => saving = true);
    final success = await widget.onSave(List.unmodifiable(aliases));
    if (!mounted) return;
    if (success) {
      setState(() => saving = false);
      return;
    }

    setState(() {
      aliases.insert(index, removed);
      saving = false;
    });
    _showSaveError();
  }

  void _showSaveError() {
    AppSnackBar.showError(
      context,
      AppLocalizations.of(context).saveFailedDuplicateName,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final inputRadius = BorderRadius.circular(AppShapeTokens.inputRadius);
    return appAlertDialog(
      context,
      key: const Key('detail-aliases-dialog'),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(
          Radius.circular(AppShapeTokens.dialogRadius),
        ),
      ),
      title: Text(l10n.manageAliases),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('detail-alias-input'),
                      controller: inputController,
                      enabled: !saving,
                      decoration: InputDecoration(
                        hintText: l10n.aliasInputHint,
                        isDense: true,
                        border: OutlineInputBorder(borderRadius: inputRadius),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: inputRadius,
                          borderSide: BorderSide(color: colorScheme.outline),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: inputRadius,
                          borderSide: BorderSide(
                            color: colorScheme.primary,
                            width: 2,
                          ),
                        ),
                        disabledBorder: OutlineInputBorder(
                          borderRadius: inputRadius,
                          borderSide: BorderSide(
                            color: colorScheme.outline.withValues(alpha: 0.5),
                          ),
                        ),
                      ),
                      onSubmitted: (_) => _addAlias(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    key: const Key('detail-alias-add'),
                    tooltip: l10n.addAlias,
                    onPressed: saving ? null : _addAlias,
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (aliases.isEmpty)
                Text(l10n.noAliases)
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final alias in aliases)
                      InputChip(
                        label: Text(alias),
                        onDeleted: saving ? null : () => _removeAlias(alias),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RatingsDialog extends StatefulWidget {
  const _RatingsDialog({
    required this.initialFace,
    required this.initialChest,
    required this.initialBody,
    required this.initialCharm,
    required this.onSave,
  });

  final int? initialFace;
  final int? initialChest;
  final int? initialBody;
  final int? initialCharm;
  final Future<bool> Function({
    required int? face,
    required int? chest,
    required int? body,
    required int? charm,
  })
  onSave;

  @override
  State<_RatingsDialog> createState() => _RatingsDialogState();
}

class _RatingsDialogState extends State<_RatingsDialog> {
  late int? face = widget.initialFace;
  late int? chest = widget.initialChest;
  late int? body = widget.initialBody;
  late int? charm = widget.initialCharm;
  var saving = false;

  Future<void> _save() async {
    if (saving) return;
    setState(() => saving = true);
    final success = await widget.onSave(
      face: face,
      chest: chest,
      body: body,
      charm: charm,
    );
    if (!mounted) return;
    if (success) {
      Navigator.of(context).pop();
      return;
    }

    setState(() => saving = false);
    AppSnackBar.showError(
      context,
      AppLocalizations.of(context).ratingSaveFailed,
    );
  }

  Widget _buildRatingRow({
    required Key key,
    required String label,
    required int? value,
    required ValueChanged<int?> onChanged,
  }) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      key: key,
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(child: Text(label)),
              Text(
                value?.toString() ?? l10n.unrated,
                style: TextStyle(
                  color: value == null
                      ? colorScheme.onSurfaceVariant
                      : colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              IconButton(
                tooltip: l10n.clear,
                onPressed: saving || value == null
                    ? null
                    : () => onChanged(null),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          Slider(
            min: 1,
            max: 10,
            divisions: 9,
            value: (value ?? 5).toDouble(),
            label: value?.toString() ?? l10n.unrated,
            semanticFormatterCallback: (score) => score.round().toString(),
            onChanged: saving ? null : (score) => onChanged(score.round()),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final dialogRadius = BorderRadius.circular(AppShapeTokens.dialogRadius);
    return appAlertDialog(
      context,
      key: const Key('detail-ratings-dialog'),
      shape: RoundedRectangleBorder(borderRadius: dialogRadius),
      title: Text(l10n.ratingDialogTitle),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  l10n.ratingCharmDescription,
                  style: TextStyle(color: colorScheme.onSurfaceVariant),
                ),
              ),
              const SizedBox(height: 12),
              _buildRatingRow(
                key: const Key('detail-rating-face'),
                label: l10n.ratingFace,
                value: face,
                onChanged: (value) => setState(() => face = value),
              ),
              _buildRatingRow(
                key: const Key('detail-rating-chest'),
                label: l10n.ratingChest,
                value: chest,
                onChanged: (value) => setState(() => chest = value),
              ),
              _buildRatingRow(
                key: const Key('detail-rating-body'),
                label: l10n.ratingBody,
                value: body,
                onChanged: (value) => setState(() => body = value),
              ),
              _buildRatingRow(
                key: const Key('detail-rating-charm'),
                label: l10n.ratingCharm,
                value: charm,
                onChanged: (value) => setState(() => charm = value),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: saving ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: saving ? null : _save,
          child: saving
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(l10n.saveRating),
        ),
      ],
    );
  }
}
