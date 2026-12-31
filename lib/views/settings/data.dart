part of '../settings_view.dart';

extension _DataManagementSettings on _SettingsViewState {
  Widget _buildDataManagementSettings(
    BuildContext context,
    AppLayoutTokens tokens,
  ) {
    return ListenableBuilder(
      listenable: dataTransferController,
      builder: (context, _) {
        final localizations = AppLocalizations.of(context);
        final isBusy = dataTransferController.isBusy;
        final progressText = switch (dataTransferController.phase) {
          DataTransferPhase.preparing => localizations.dataTransferPreparing,
          DataTransferPhase.reviewingDuplicates =>
            localizations.dataTransferDuplicateProgress,
          DataTransferPhase.writing => localizations.dataTransferWriting,
          _ => null,
        };
        return ListView(
          padding: EdgeInsets.zero,
          children: [
            _settingsExpansionCard(
              tokens: tokens,
              context: context,
              feedbackId: 'data-transfer-export',
              title: localizations.dataTransferExportTitle,
              child: Column(
                children: [
                  for (final scope in DataTransferExportScope.values)
                    ListTile(
                      key: ValueKey('data-transfer-export-${scope.name}'),
                      contentPadding: EdgeInsets.zero,
                      minTileHeight: tokens.controlHeight,
                      title: Text(switch (scope) {
                        DataTransferExportScope.singleActressImages =>
                          localizations.dataTransferExportSingleActressImages,
                        DataTransferExportScope.collection =>
                          localizations.dataTransferExportCollection,
                        DataTransferExportScope.allActressImages =>
                          localizations.dataTransferExportAllActressImages,
                      }),
                      subtitle:
                          isBusy &&
                              _activeExportScope == scope &&
                              progressText != null
                          ? Text(progressText)
                          : null,
                      trailing: isBusy && _activeExportScope == scope
                          ? const CenteredSettingsControl(
                              child: _TransferProgressIndicator(),
                            )
                          : null,
                      enabled: !isBusy,
                      onTap: isBusy ? null : () => _exportData(scope),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppLayoutTokens.settingsOptionGap),
            _settingsActionCard(
              tokens: tokens,
              context: context,
              feedbackId: 'data-transfer-import',
              title: localizations.dataTransferImportTitle,
              statusText: isBusy && _activeExportScope == null
                  ? progressText
                  : null,
              enabled: !isBusy,
              trailing: isBusy && _activeExportScope == null
                  ? const _TransferProgressIndicator()
                  : null,
              onTap: _importData,
            ),
            const SizedBox(height: AppLayoutTokens.settingsOptionGap),
            _settingsActionCard(
              tokens: tokens,
              context: context,
              feedbackId: 'data-health-entry',
              title: localizations.settingsDataHealthTitle,
              enabled: true,
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (_) => DataHealthView(
                    db: widget.db,
                    coordinator: widget.scrapeJobCoordinator,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _exportData(DataTransferExportScope scope) async {
    int? actressId;
    if (scope == DataTransferExportScope.singleActressImages) {
      actressId = await _chooseExportActress();
      if (actressId == null) return;
    }
    if (!mounted || dataTransferController.isBusy) return;
    _activeExportScope = scope;
    final result = await dataTransferController.exportData(
      scope: scope,
      actressId: actressId,
    );
    _activeExportScope = null;
    if (!mounted || result.cancelled) return;
    final localizations = AppLocalizations.of(context);
    final skippedImages = result.summary?.skippedImages ?? 0;
    final message = result.error != null
        ? _dataTransferErrorMessage(localizations, result.error!.code)
        : skippedImages > 0
        ? localizations.dataTransferExportSuccessWithSkippedImages(
            skippedImages,
          )
        : localizations.dataTransferExportSuccess;
    _showDataTransferMessage(message, isError: result.error != null);
  }

  Future<int?> _chooseExportActress() {
    return showDialog<int>(
      context: context,
      animationStyle: AppMotion.instantIfReduced(context),
      builder: (context) => _ExportActressPicker(
        loadActresses: dataTransferController.listExportActresses,
      ),
    );
  }

  Future<void> _importData() async {
    final result = await dataTransferController.importData(
      resolveDuplicate: _showDuplicateChooser,
    );
    if (!mounted || result.cancelled) return;
    final localizations = AppLocalizations.of(context);
    final message = result.error != null
        ? _dataTransferErrorMessage(localizations, result.error!.code)
        : localizations.dataTransferImportSuccess;
    _showDataTransferMessage(message, isError: result.error != null);
  }

  Future<DataTransferDuplicateResolution?> _showDuplicateChooser(
    DataTransferDuplicateCandidate candidate,
  ) async {
    DataTransferDuplicateResolution? selected;
    return showDialog<DataTransferDuplicateResolution>(
      context: context,
      animationStyle: AppMotion.instantIfReduced(context),
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final localizations = AppLocalizations.of(context);
          return appAlertDialog(
            context,
            shape: _outlinedCardShape(
              context,
              radius: AppShapeTokens.dialogRadius,
            ),
            title: Text(localizations.dataTransferDuplicateTitle),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(localizations.dataTransferDuplicateExplanation),
                    const SizedBox(height: 16),
                    RadioGroup<DataTransferDuplicateResolution>(
                      groupValue: selected,
                      onChanged: (value) =>
                          setDialogState(() => selected = value),
                      child: Column(
                        children: [
                          _duplicateChoice(
                            context: context,
                            value: DataTransferDuplicateResolution.keepExisting,
                            title: localizations.dataTransferKeepExisting,
                            name: candidate.existingName,
                            workCount: candidate.existingWorkCount,
                            image: _existingAvatar(candidate.existingImagePath),
                          ),
                          _duplicateChoice(
                            context: context,
                            value: DataTransferDuplicateResolution.useImported,
                            title: localizations.dataTransferUseImported,
                            name: candidate.imported.name,
                            workCount: candidate.importedWorkCount,
                            image: _importedAvatar(
                              candidate.importedAvatarBytes,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(localizations.cancel),
              ),
              FilledButton(
                onPressed: selected == null
                    ? null
                    : () => Navigator.pop(dialogContext, selected),
                child: Text(localizations.dataTransferContinue),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _duplicateChoice({
    required BuildContext context,
    required DataTransferDuplicateResolution value,
    required String title,
    required String name,
    required int workCount,
    required Widget image,
  }) {
    final localizations = AppLocalizations.of(context);
    return AppCard(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      color: Theme.of(context).colorScheme.surfaceContainer,
      shape: _outlinedCardShape(context),
      child: RadioListTile<DataTransferDuplicateResolution>(
        value: value,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        secondary: image,
        title: Text(title),
        subtitle: Text(
          '$name\n${localizations.dataTransferWorkCount(workCount)}',
        ),
      ),
    );
  }

  Widget _existingAvatar(String? imagePath) {
    if (imagePath == null || imagePath.trim().isEmpty) {
      return const _TransferAvatarPlaceholder();
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppShapeTokens.thumbnailRadius),
      child: FrameImage.file(
        imagePath,
        width: 64,
        height: 64,
        fit: BoxFit.cover,
        alignment: avatarImageAlignment,
        errorBuilder: (_, _, _) => const _TransferAvatarPlaceholder(),
      ),
    );
  }

  Widget _importedAvatar(Uint8List? bytes) {
    if (bytes == null || bytes.isEmpty) {
      return const _TransferAvatarPlaceholder();
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppShapeTokens.thumbnailRadius),
      child: FrameImage.memory(
        bytes,
        width: 64,
        height: 64,
        fit: BoxFit.cover,
        alignment: avatarImageAlignment,
        errorBuilder: (_, _, _) => const _TransferAvatarPlaceholder(),
      ),
    );
  }

  String _dataTransferErrorMessage(
    AppLocalizations localizations,
    String code,
  ) {
    return switch (code) {
      'archive_too_large' => localizations.dataTransferArchiveTooLarge,
      'unsafe_archive' => localizations.dataTransferUnsafeArchive,
      'corrupt_archive' => localizations.dataTransferCorruptArchive,
      'file_unreadable' => localizations.dataTransferFileUnreadable,
      'actor_name_conflict' => localizations.dataTransferActorNameConflict,
      'no_work_images' => localizations.dataTransferNoWorkImages,
      'busy' => localizations.dataTransferBusy,
      _ => localizations.dataTransferFailed,
    };
  }

  void _showDataTransferMessage(String message, {required bool isError}) {
    if (isError) {
      AppSnackBar.showError(context, message);
    } else {
      AppSnackBar.showSuccess(context, message);
    }
  }
}

class _ExportActressPicker extends StatefulWidget {
  const _ExportActressPicker({required this.loadActresses});

  final Future<List<DataTransferActressChoice>> Function() loadActresses;

  @override
  State<_ExportActressPicker> createState() => _ExportActressPickerState();
}

class _ExportActressPickerState extends State<_ExportActressPicker> {
  late final _actresses = widget.loadActresses();
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return appAlertDialog(
      context,
      title: Text(l10n.dataTransferExportSingleActressImages),
      content: SizedBox(
        width: 400,
        height: 320,
        child: Column(
          children: [
            TextField(
              decoration: InputDecoration(hintText: l10n.searchNameHint),
              onChanged: (value) =>
                  setState(() => _query = value.trim().toLowerCase()),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: FutureBuilder<List<DataTransferActressChoice>>(
                future: _actresses,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Center(child: Text(l10n.dataTransferFailed));
                  }
                  if (!snapshot.hasData) {
                    return const Center(child: _TransferProgressIndicator());
                  }
                  final matches = snapshot.requireData
                      .where((item) => item.name.toLowerCase().contains(_query))
                      .toList(growable: false);
                  if (matches.isEmpty) {
                    return Center(child: Text(l10n.dataNotFound));
                  }
                  return LayoutBuilder(
                    builder: (context, constraints) {
                      const gap = AppLayoutTokens.settingsOptionGap;
                      final columns = ((constraints.maxWidth + gap) / 84)
                          .floor()
                          .clamp(2, 4);
                      final cardWidth =
                          (constraints.maxWidth - (columns - 1) * gap) /
                          columns;
                      return GridView.builder(
                        primary: false,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: columns,
                          crossAxisSpacing: gap,
                          mainAxisSpacing: gap,
                          mainAxisExtent:
                              cardWidth +
                              MediaQuery.textScalerOf(context).scale(16) +
                              8,
                        ),
                        itemCount: matches.length,
                        itemBuilder: (context, index) {
                          final item = matches[index];
                          return ActressCard(
                            key: ValueKey('data-transfer-actress-${item.id}'),
                            name: item.name,
                            imgPath: item.imagePath,
                            onTap: () => Navigator.of(context).pop(item.id),
                          );
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
      ],
    );
  }
}

class _TransferProgressIndicator extends StatelessWidget {
  const _TransferProgressIndicator();

  @override
  Widget build(BuildContext context) {
    return const SizedBox.square(
      dimension: 22,
      child: CircularProgressIndicator(strokeWidth: 2),
    );
  }
}

class _TransferAvatarPlaceholder extends StatelessWidget {
  const _TransferAvatarPlaceholder();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppShapeTokens.thumbnailRadius),
        border: Border.all(color: Theme.of(context).colorScheme.outline),
      ),
      child: const SizedBox(
        width: 64,
        height: 64,
        child: Icon(Icons.person_outline),
      ),
    );
  }
}
