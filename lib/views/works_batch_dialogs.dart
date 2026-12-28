part of 'works_view.dart';

/// Batch storage editor: every field starts at "keep" and only fields
/// the user explicitly changes are returned in the [WorkStoragePatch].
class _BatchStorageDialog extends StatefulWidget {
  const _BatchStorageDialog({required this.count});

  final int count;

  @override
  State<_BatchStorageDialog> createState() => _BatchStorageDialogState();
}

class _BatchStorageDialogState extends State<_BatchStorageDialog> {
  final Map<WorkStorageOption, bool> _optionChanges = {};
  var _qualityChanged = false;
  String? _quality;
  var _frameRateChanged = false;
  int? _frameRate;

  WorkStoragePatch get _patch => WorkStoragePatch(
    optionChanges: Map.unmodifiable(_optionChanges),
    qualityChanged: _qualityChanged,
    quality: _quality,
    frameRateChanged: _frameRateChanged,
    frameRate: _frameRate,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return appAlertDialog(
      context,
      key: const Key('works-batch-storage-dialog'),
      title: Text(l10n.batchStorageTitle(widget.count)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.batchStorageHint,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Text(l10n.workStorageOptions),
            const SizedBox(height: 4),
            for (final option in WorkStorageOption.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _optionLabel(option, l10n),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    SegmentedButton<bool?>(
                      key: Key('batch-storage-option-${option.storageValue}'),
                      showSelectedIcon: false,
                      style: const ButtonStyle(
                        visualDensity: VisualDensity(vertical: -2),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      segments: [
                        ButtonSegment<bool?>(
                          value: null,
                          label: Text(l10n.batchUnchanged),
                        ),
                        ButtonSegment<bool?>(
                          value: true,
                          label: Text(l10n.batchOptionOn),
                        ),
                        ButtonSegment<bool?>(
                          value: false,
                          label: Text(l10n.batchOptionOff),
                        ),
                      ],
                      selected: {_optionChanges[option]},
                      onSelectionChanged: (selection) => setState(() {
                        final value = selection.first;
                        if (value == null) {
                          _optionChanges.remove(option);
                        } else {
                          _optionChanges[option] = value;
                        }
                      }),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Text(l10n.workStorageQuality),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                ChoiceChip(
                  key: const Key('batch-storage-quality-keep'),
                  label: Text(l10n.batchUnchanged),
                  selected: !_qualityChanged,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: const VisualDensity(vertical: -2),
                  onSelected: (_) => setState(() {
                    _qualityChanged = false;
                    _quality = null;
                  }),
                ),
                for (final value in WorkStorageRecord.qualities)
                  ChoiceChip(
                    key: Key('batch-storage-quality-$value'),
                    label: Text(value),
                    selected: _qualityChanged && _quality == value,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: const VisualDensity(vertical: -2),
                    onSelected: (_) => setState(() {
                      _qualityChanged = true;
                      _quality = value;
                    }),
                  ),
                ChoiceChip(
                  key: const Key('batch-storage-quality-clear'),
                  label: Text(l10n.clear),
                  selected: _qualityChanged && _quality == null,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: const VisualDensity(vertical: -2),
                  onSelected: (_) => setState(() {
                    _qualityChanged = true;
                    _quality = null;
                  }),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(l10n.workStorageFrameRate),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                ChoiceChip(
                  key: const Key('batch-storage-frame-rate-keep'),
                  label: Text(l10n.batchUnchanged),
                  selected: !_frameRateChanged,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: const VisualDensity(vertical: -2),
                  onSelected: (_) => setState(() {
                    _frameRateChanged = false;
                    _frameRate = null;
                  }),
                ),
                for (final value in WorkStorageRecord.frameRates)
                  ChoiceChip(
                    key: Key('batch-storage-frame-rate-$value'),
                    label: Text('$value'),
                    selected: _frameRateChanged && _frameRate == value,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: const VisualDensity(vertical: -2),
                    onSelected: (_) => setState(() {
                      _frameRateChanged = true;
                      _frameRate = value;
                    }),
                  ),
                ChoiceChip(
                  key: const Key('batch-storage-frame-rate-clear'),
                  label: Text(l10n.clear),
                  selected: _frameRateChanged && _frameRate == null,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: const VisualDensity(vertical: -2),
                  onSelected: (_) => setState(() {
                    _frameRateChanged = true;
                    _frameRate = null;
                  }),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: const Key('works-batch-storage-save'),
          onPressed: _patch.isEmpty
              ? null
              : () => Navigator.of(context).pop(_patch),
          child: Text(l10n.workStorageSave),
        ),
      ],
    );
  }

  String _optionLabel(WorkStorageOption option, AppLocalizations l10n) {
    return switch (option) {
      WorkStorageOption.cracked => l10n.workStorageCracked,
      WorkStorageOption.original => l10n.workStorageOriginal,
      WorkStorageOption.subtitles => l10n.workStorageSubtitles,
    };
  }
}
