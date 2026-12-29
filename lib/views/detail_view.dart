import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';

import '../components/frame_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../components/perverzija_credit.dart';
import 'package:avaca/l10n/app_localizations.dart';
import '../components/aligned_app_bar_back_button.dart';
import '../components/adaptive_page_layout.dart';
import '../components/app_glass_components.dart';
import '../components/app_glass_menus.dart';
import '../components/app_scaffold.dart';
import '../components/app_snackbar.dart';
import '../controllers/detail_controller.dart';
import '../core/app_appearance.dart';
import '../core/app_motion.dart';
import '../core/database.dart';
import '../core/layout.dart';
import '../core/shapes.dart';
import 'actress_merge_view.dart';
import 'avatar_work_picker.dart';

part 'detail_birth_date_picker.dart';
part 'detail_dialogs.dart';
part 'detail_info_section.dart';
part 'detail_profile_section.dart';

const double _detailPickerOverlayRadius = 6.0;
const double _detailEditableRowHeight = 40.0;
const double _detailReadOnlyRowHeight = 28.0;
const double _detailEditableFieldGap = 8.0;

/// Card inner padding; section headings sit on this edge.
const double _detailCardPadding = 16.0;

/// Extra indent for sub-labels/content under a section heading, so
/// 次標 sits further from the card edge than its parent heading.
const double _detailSubIndent = 12.0;

/// Gap between the shared label column and the field column.
const double _detailLabelGap = 12.0;

enum _DetailMenuAction { edit, merge, delete }

enum _AvatarPhotoSource { importFile, workImage }

enum _DetailLayoutMode { compact, intermediate, wide }

ButtonStyle _detailOutlinedButtonStyle({
  Color? foregroundColor,
  double radius = AppShapeTokens.inputRadius,
}) {
  return OutlinedButton.styleFrom(
    foregroundColor: foregroundColor,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
  );
}

class DetailView extends StatefulWidget {
  const DetailView({
    super.key,
    required this.db,
    required this.actressId,
    this.now = DateTime.now,
  });

  final AppDatabase db;
  final int actressId;
  final DateTime Function() now;

  @override
  State<DetailView> createState() => _DetailViewState();
}

class _DetailViewState extends State<DetailView> {
  late final DetailController controller;
  late final Future<void> initFuture;

  final TextEditingController nameController = TextEditingController();
  final TextEditingController heightController = TextEditingController();
  final TextEditingController weightController = TextEditingController();
  final TextEditingController cupController = TextEditingController();
  final TextEditingController bwhController = TextEditingController();
  final TextEditingController memoController = TextEditingController();
  final FocusNode memoFocusNode = FocusNode();
  DateTime? birthDate;
  Object? _initError;
  bool _saving = false;

  final Set<String> selectedAttrs = <String>{};

  @override
  void initState() {
    super.initState();

    controller = DetailController(db: widget.db, actressId: widget.actressId);
    controller.addListener(_handleControllerChanged);

    initFuture = _initialize();
  }

  @override
  void dispose() {
    controller.removeListener(_handleControllerChanged);
    controller.dispose();

    nameController.dispose();
    heightController.dispose();
    weightController.dispose();
    cupController.dispose();
    bwhController.dispose();
    memoController.dispose();
    memoFocusNode.dispose();

    super.dispose();
  }

  Future<void> _initialize() async {
    try {
      await controller.init();
      _initError = null;
      _syncFieldsFromController();
    } on Object catch (error) {
      _initError = error;
      rethrow;
    }
  }

  void _retryInitialize() {
    setState(() {
      _initError = null;
      initFuture = _initialize();
    });
  }

  /// Lets the section extensions in part files trigger a rebuild
  /// without touching the protected [setState] directly.
  void _refreshState(VoidCallback fn) => setState(fn);

  void _handleControllerChanged() {
    if (!mounted) return;
    setState(() {});
  }

  void _syncFieldsFromController() {
    final data = controller.actressData;

    nameController.text = data.name;
    heightController.text = data.height;
    weightController.text = data.weight;
    cupController.text = data.cup;
    bwhController.text = data.bwh;
    memoController.text = data.memo;
    birthDate = _parseBirthDate(data.birthDate);

    selectedAttrs
      ..clear()
      ..addAll(controller.currentAttrs);
  }

  Future<void> _toggleEditMode() async {
    if (_saving) return;
    final wasEditing = controller.isEditing;
    if (wasEditing) setState(() => _saving = true);
    late DetailEditState editState;
    try {
      editState = await controller.toggleEditMode(context, _getFormData());
    } finally {
      if (mounted && wasEditing) setState(() => _saving = false);
    }

    selectedAttrs
      ..clear()
      ..addAll(editState.currentAttrs);

    if (!controller.isEditing) {
      _syncFieldsFromController();
    }
  }

  void _cancelEditMode() {
    if (_saving) return;
    _dismissKeyboard();
    controller.cancelEditMode();
    _syncFieldsFromController();
  }

  DetailFormData _getFormData() {
    return DetailFormData(
      name: nameController.text,
      imgPath: controller.actressData.imgPath,
      mainType: selectedAttrs.join(','),
      selectedAttrs: selectedAttrs.toList(growable: false),
      memo: memoController.text,
      height: heightController.text,
      weight: weightController.text,
      bwh: bwhController.text,
      cup: cupController.text,
      birthDate: birthDate == null ? null : _toIsoDate(birthDate!),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return FutureBuilder<void>(
      future: initFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const AppScaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasError || _initError != null) {
          return AppScaffold(
            appBar: AppBar(leading: const AlignedAppBarBackButton()),
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    (snapshot.error ?? _initError).toString(),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  FilledButton.tonalIcon(
                    onPressed: _retryInitialize,
                    icon: const Icon(Icons.refresh),
                    label: Text(AppLocalizations.of(context).reload),
                  ),
                ],
              ),
            ),
          );
        }

        return PopScope<void>(
          canPop: !controller.isEditing,
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop && controller.isEditing) {
              _cancelEditMode();
            }
          },
          child: AppScaffold(
            backgroundColor: colorScheme.surface,
            appBar: AppBar(
              centerTitle: true,
              backgroundColor: AppSurfaces.of(
                context,
              ).clearForGlass(colorScheme.surfaceContainerHighest),
              leading: controller.isEditing || Navigator.canPop(context)
                  ? AlignedAppBarBackButton(
                      onPressed: controller.isEditing ? _cancelEditMode : null,
                    )
                  : null,
              title: _buildAppBarTitle(),
              actions: controller.isEditing
                  ? [
                      IconButton(
                        key: const Key('detail-save-button'),
                        icon: _saving
                            ? const SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.save),
                        onPressed: _saving ? null : _toggleEditMode,
                      ),
                    ]
                  : [_buildOverflowMenu()],
            ),
            body: SafeArea(
              child: AdaptivePageLayout(
                padding: EdgeInsets.zero,
                compactBuilder: (context, tokens) =>
                    _buildDetailContent(tokens),
                expandedBuilder: (context, tokens) =>
                    _buildDetailContent(tokens),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDetailContent(AppLayoutTokens tokens) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(1);
        final mode = tokens.canUseWideDetail(constraints.maxWidth, textScale)
            ? _DetailLayoutMode.wide
            : tokens.canUseIntermediateDetail(constraints.maxWidth, textScale)
            ? _DetailLayoutMode.intermediate
            : _DetailLayoutMode.compact;

        final content = switch (mode) {
          _DetailLayoutMode.compact || _DetailLayoutMode.intermediate => Column(
            children: [
              _buildProfilePanel(tokens),
              SizedBox(height: tokens.sectionGap),
              _buildInfoPanel(tokens),
            ],
          ),
          _DetailLayoutMode.wide => Column(
            children: [
              _buildWideDetailRow(tokens),
              SizedBox(height: tokens.sectionGap),
              _buildNotesPanel(tokens),
            ],
          ),
        };

        return SingleChildScrollView(
          padding: tokens.pagePadding,
          child: content,
        );
      },
    );
  }

  Widget _buildWideDetailRow(AppLayoutTokens tokens) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(1);
        final gap = tokens.contentColumnGap;
        final leftWidth = tokens.detailImageMaxSize;
        final remaining = constraints.maxWidth - leftWidth - gap * 2;
        final middleMin = tokens.detailMiddleMinWidth * textScale;
        final middleWidth = math.max(middleMin, remaining / 2);
        final bodyWidth = remaining - middleWidth;

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: leftWidth,
              child: _buildWideProfileVisual(leftWidth, tokens),
            ),
            SizedBox(width: gap),
            SizedBox(width: middleWidth, child: _buildMetadataPanel(tokens)),
            SizedBox(width: gap),
            SizedBox(width: bodyWidth, child: _buildBodyPanel(tokens)),
          ],
        );
      },
    );
  }

  Widget _buildWideProfileVisual(double imageSize, AppLayoutTokens tokens) {
    final colorScheme = Theme.of(context).colorScheme;
    final name = controller.actressData.name;
    final isEditing = controller.isEditing;
    final inset = isEditing ? 0.0 : 8.0;

    return AppPanel(
      key: const Key('detail-profile-panel'),
      padding: EdgeInsets.all(inset),
      decoration: isEditing
          ? null
          : BoxDecoration(
              color: colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(tokens.cardRadius),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildProfileImage(
            imageSize - 2 * inset,
            radius: AppShapeTokens.insetRadius(tokens.cardRadius, inset),
          ),
          if (name.isNotEmpty) ...[
            const SizedBox(height: 12),
            _buildDisplayName(
              name,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildOverflowMenu() {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;

    return AppPopupMenuButton<_DetailMenuAction>(
      popUpAnimationStyle: AppMotion.instantIfReduced(context),
      key: const Key('detail-overflow-menu'),
      icon: const Icon(Icons.more_vert),
      onSelected: (action) {
        switch (action) {
          case _DetailMenuAction.edit:
            _toggleEditMode();
          case _DetailMenuAction.merge:
            unawaited(_openMergeFlow());
          case _DetailMenuAction.delete:
            _openDeleteDialog();
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem<_DetailMenuAction>(
          key: const Key('detail-edit-menu-item'),
          value: _DetailMenuAction.edit,
          child: Row(
            children: [
              const Icon(Icons.edit),
              const SizedBox(width: 12),
              Text(l10n.edit),
            ],
          ),
        ),
        PopupMenuItem<_DetailMenuAction>(
          key: const Key('detail-merge-menu-item'),
          value: _DetailMenuAction.merge,
          child: Row(
            children: [
              const Icon(Icons.merge_type),
              const SizedBox(width: 12),
              Text(l10n.mergeActressMenu),
            ],
          ),
        ),
        PopupMenuItem<_DetailMenuAction>(
          key: const Key('detail-delete-menu-item'),
          value: _DetailMenuAction.delete,
          child: Row(
            children: [
              Icon(Icons.delete_forever, color: colorScheme.error),
              const SizedBox(width: 12),
              Text(
                l10n.delete,
                key: const Key('detail-delete-menu-label'),
                style: TextStyle(color: colorScheme.error),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _openMergeFlow() async {
    final other = await showActressMergePicker(
      context,
      widget.db,
      excludeActressId: widget.actressId,
    );
    if (other == null || !mounted) return;
    final summaries = await widget.db.listActressCardSummaries();
    if (!mounted) return;
    final current = summaries
        .where((actress) => actress.id == widget.actressId)
        .firstOrNull;
    if (current == null) return;
    final survivorId = await showActressMergeDialog(
      context,
      widget.db,
      current,
      other,
    );
    if (survivorId == null || !mounted) return;
    if (survivorId == widget.actressId) {
      await controller.init();
      if (mounted) {
        _syncFieldsFromController();
        setState(() {});
      }
    } else {
      Navigator.of(context).pop();
    }
  }

  Widget _buildAppBarTitle() {
    if (controller.isEditing) {
      final inputRadius = BorderRadius.circular(AppShapeTokens.inputRadius);
      final colorScheme = Theme.of(context).colorScheme;
      return SizedBox(
        height: _detailEditableRowHeight,
        child: TextField(
          key: const Key('detail-name-field'),
          controller: nameController,
          textAlign: TextAlign.center,
          textAlignVertical: TextAlignVertical.center,
          decoration: InputDecoration(
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            border: OutlineInputBorder(
              borderRadius: inputRadius,
              borderSide: BorderSide(color: colorScheme.outline),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: inputRadius,
              borderSide: BorderSide(color: colorScheme.outline),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: inputRadius,
              borderSide: BorderSide(color: colorScheme.primary, width: 2),
            ),
          ),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
      );
    }

    return _buildDisplayName(
      controller.actressData.name,
      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
      singleLine: true,
    );
  }

  Widget _buildDisplayName(
    String name, {
    TextStyle? style,
    bool singleLine = false,
  }) {
    final l10n = AppLocalizations.of(context);
    final text = Text(
      name.isEmpty ? l10n.dataNotFound : name,
      textAlign: TextAlign.center,
      style: style,
      maxLines: singleLine ? 1 : null,
      overflow: singleLine ? TextOverflow.ellipsis : null,
    );
    if (name.isEmpty || controller.isEditing) return text;
    return Semantics(
      button: true,
      hint: l10n.copyActressName,
      child: InkWell(
        onTap: () async {
          await Clipboard.setData(ClipboardData(text: name));
          if (mounted) AppSnackBar.showSuccess(context, l10n.actressNameCopied);
        },
        child: text,
      ),
    );
  }

  Future<void> _openWorks() async {
    _dismissKeyboard();
    await Navigator.of(context).pushNamed('/works/${widget.actressId}');
    if (mounted) {
      if (controller.isEditing) {
        await controller.refreshWorkCount();
      } else {
        await controller.refresh();
        _syncFieldsFromController();
      }
    }
  }

  Future<void> _openAliases() async {
    _dismissKeyboard();
    await showDialog<void>(
      context: context,
      animationStyle: AppMotion.instantIfReduced(context),
      builder: (dialogContext) => _AliasesDialog(
        initialAliases: controller.getCurrentAliases(),
        onSave: (aliases) => controller.saveAliases(aliases),
      ),
    );
  }

  String get _ratingAverageLabel =>
      controller.actressData.ratingAverage?.toStringAsFixed(1) ??
      AppLocalizations.of(context).unrated;

  Future<void> _openRatings() async {
    _dismissKeyboard();
    final ratings = controller.actressData;
    await showDialog<void>(
      context: context,
      animationStyle: AppMotion.instantIfReduced(context),
      builder: (dialogContext) => _RatingsDialog(
        initialFace: ratings.faceRating,
        initialChest: ratings.chestRating,
        initialBody: ratings.bodyRating,
        initialCharm: ratings.charmRating,
        onSave: controller.saveRatings,
      ),
    );
  }

  void _dismissKeyboard() {
    FocusManager.instance.primaryFocus?.unfocus();
  }

  // 顯示身體資料與私人筆記。

  // 開啟刪除確認視窗，實際刪除流程交給 controller 處理。
  Future<void> _openDeleteDialog() async {
    _dismissKeyboard();
    await showDialog<void>(
      context: context,
      animationStyle: AppMotion.instantIfReduced(context),
      barrierDismissible: false,
      builder: (dialogContext) {
        return appAlertDialog(
          dialogContext,
          title: Text(AppLocalizations.of(context).confirmDeleteTitle),
          content: Text(AppLocalizations.of(context).deleteWarningWithPhoto),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
              },
              child: Text(AppLocalizations.of(context).cancel),
            ),
            TextButton(
              onPressed: () async {
                Navigator.of(dialogContext).pop();
                await controller.executeDelete(context);
              },
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
              child: Text(AppLocalizations.of(context).confirmDelete),
            ),
          ],
        );
      },
    );
  }
}
