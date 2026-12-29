part of 'detail_view.dart';

/// Info/notes section of the actress detail page: body fields,
/// aliases, notes, birth-date field and stat fields. Split out
/// of detail_view.dart; behavior is unchanged.
extension _DetailInfoSection on _DetailViewState {
  Widget _buildInfoPanel(AppLayoutTokens tokens) {
    return Column(
      children: [
        _buildBodyPanel(tokens),
        SizedBox(height: tokens.sectionGap),
        _buildNotesPanel(tokens),
      ],
    );
  }

  /// One shared label-column width for every body row (view and
  /// edit), so labels share a left edge and fields/values share
  /// theirs across modes.
  double _bodyLabelWidth() {
    final l10n = AppLocalizations.of(context);
    return _editableLabelWidth([
      l10n.birthDate,
      l10n.heightCm,
      l10n.cup,
      l10n.measurements,
      l10n.aliases,
    ]);
  }

  Widget _buildBodyPanel(AppLayoutTokens tokens) {
    final isEditing = controller.isEditing;
    final labelWidth = _bodyLabelWidth();
    return _buildCard(
      title: AppLocalizations.of(context).bodyInfo,
      titleTrailing: isEditing
          ? null
          : KeyedSubtree(
              key: const Key('detail-attributes'),
              child: _buildAttrViewRow(),
            ),
      radius: tokens.cardRadius,
      child: isEditing
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Chips start on the field column's left edge.
                Padding(
                  padding: EdgeInsets.only(left: labelWidth + _detailLabelGap),
                  child: KeyedSubtree(
                    key: const Key('detail-attributes'),
                    child: _buildAttrEditRow(),
                  ),
                ),
                const SizedBox(height: 10),
                _buildEditableBodyFields(
                  labelWidth: labelWidth,
                  radius: AppShapeTokens.inputRadius,
                ),
              ],
            )
          : _buildBodyViewFields(
              labelWidth: labelWidth,
              radius: AppShapeTokens.inputRadius,
            ),
    );
  }

  Widget _buildBodyViewFields({
    required double labelWidth,
    required double radius,
  }) {
    return Column(
      children: [
        _buildBirthDateField(labelWidth: labelWidth, radius: radius),
        _buildStatField(
          fieldKey: const Key('detail-height-field'),
          label: AppLocalizations.of(context).heightCm,
          controller: heightController,
          labelWidth: labelWidth,
          radius: radius,
        ),
        _buildStatField(
          fieldKey: const Key('detail-cup-field'),
          label: AppLocalizations.of(context).cup,
          controller: cupController,
          labelWidth: labelWidth,
          radius: radius,
        ),
        _buildStatField(
          fieldKey: const Key('detail-measurements-field'),
          label: AppLocalizations.of(context).measurements,
          controller: bwhController,
          labelWidth: labelWidth,
          radius: radius,
        ),
        _buildAliasesField(labelWidth: labelWidth),
      ],
    );
  }

  Widget _buildEditableBodyFields({
    required double labelWidth,
    required double radius,
  }) {
    final l10n = AppLocalizations.of(context);

    return Column(
      children: [
        _buildBirthDateField(labelWidth: labelWidth, radius: radius),
        const SizedBox(height: _detailEditableFieldGap),
        _buildStatField(
          fieldKey: const Key('detail-height-field'),
          label: l10n.heightCm,
          controller: heightController,
          labelWidth: labelWidth,
          radius: radius,
        ),
        const SizedBox(height: _detailEditableFieldGap),
        _buildStatField(
          fieldKey: const Key('detail-cup-field'),
          label: l10n.cup,
          controller: cupController,
          labelWidth: labelWidth,
          radius: radius,
        ),
        const SizedBox(height: _detailEditableFieldGap),
        _buildStatField(
          fieldKey: const Key('detail-measurements-field'),
          label: l10n.measurements,
          controller: bwhController,
          labelWidth: labelWidth,
          radius: radius,
        ),
        const SizedBox(height: _detailEditableFieldGap),
        _buildAliasesField(labelWidth: labelWidth),
      ],
    );
  }

  Widget _buildAliasesField({required double labelWidth}) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final visibleAliases = controller.aliases.take(2).join('、');
    final summary = visibleAliases.isEmpty ? l10n.noAliases : visibleAliases;

    final rowHeight = controller.isEditing
        ? _detailEditableRowHeight
        : _detailReadOnlyRowHeight;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: rowHeight),
      child: Row(
        children: [
          SizedBox(
            width: labelWidth,
            child: Text(
              l10n.aliases,
              style: TextStyle(fontSize: 13, color: colorScheme.onSurface),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: _detailLabelGap),
          Expanded(
            child: Text(
              summary,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          // Right edge flush with the field column's right edge.
          TextButton(
            key: const Key('detail-aliases-ellipsis'),
            onPressed: _openAliases,
            style: TextButton.styleFrom(
              foregroundColor: colorScheme.onSurfaceVariant,
              minimumSize: Size(28, rowHeight),
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
            ),
            child: const Text('…', style: TextStyle(fontSize: 17)),
          ),
        ],
      ),
    );
  }

  double _editableLabelWidth(Iterable<String> labels) {
    final colorScheme = Theme.of(context).colorScheme;
    final style = TextStyle(fontSize: 13, color: colorScheme.onSurface);
    var maxWidth = 0.0;

    for (final label in labels) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      maxWidth = math.max(maxWidth, painter.width);
      painter.dispose();
    }

    // Buffer: painter metrics can differ slightly from the rendered
    // font, and an exact-fit label ellipsizes away entirely.
    return maxWidth.ceilToDouble() + 4;
  }

  Widget _buildNotesPanel(AppLayoutTokens tokens) {
    final l10n = AppLocalizations.of(context);
    final hasNotes = memoController.text.trim().isNotEmpty;
    final inputRadius = BorderRadius.circular(AppShapeTokens.inputRadius);

    return _buildCard(
      key: const Key('detail-notes-card'),
      title: l10n.privateNotes,
      radius: tokens.cardRadius,
      onTap: controller.isEditing ? null : _openNotesEditor,
      child: controller.isEditing
          ? TextField(
              key: const Key('detail-notes-field'),
              controller: memoController,
              focusNode: memoFocusNode,
              minLines: 4,
              maxLines: 10,
              decoration: InputDecoration(
                contentPadding: const EdgeInsets.all(12),
                border: OutlineInputBorder(borderRadius: inputRadius),
                enabledBorder: OutlineInputBorder(
                  borderRadius: inputRadius,
                  borderSide: BorderSide(
                    color: Theme.of(context).colorScheme.outline,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: inputRadius,
                  borderSide: BorderSide(
                    color: Theme.of(context).colorScheme.primary,
                    width: 2,
                  ),
                ),
              ),
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    hasNotes ? memoController.text : l10n.noNotes,
                    style: TextStyle(
                      fontSize: 14,
                      color: hasNotes
                          ? Theme.of(context).colorScheme.onSurface
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Icon(
                  Icons.chevron_right,
                  size: 20,
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurfaceVariant.withValues(alpha: 0.45),
                ),
              ],
            ),
    );
  }

  Future<void> _openNotesEditor() async {
    if (controller.isEditing) return;

    await _toggleEditMode();
    if (!mounted) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        memoFocusNode.requestFocus();
      }
    });
  }

  Widget _buildBirthDateField({double? labelWidth, required double radius}) {
    final selectedDate = birthDate;
    final label = AppLocalizations.of(context).birthDate;
    final colorScheme = Theme.of(context).colorScheme;

    if (!controller.isEditing) {
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _detailReadOnlyRowHeight),
        child: Row(
          children: [
            SizedBox(
              width: labelWidth,
              child: Text(
                label,
                style: TextStyle(fontSize: 13, color: colorScheme.onSurface),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: _detailLabelGap),
            if (selectedDate != null)
              Expanded(
                child: Text(
                  AppLocalizations.of(context).ageWithBirthDate(
                    _ageOn(selectedDate, widget.now()),
                    _displayDate(selectedDate),
                  ),
                  style: TextStyle(
                    fontSize: 14,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              )
            else
              Text(
                '—',
                style: TextStyle(
                  fontSize: 14,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      );
    }

    return _buildEditableLabelField(
      label: label,
      labelWidth: labelWidth,
      child: OutlinedButton(
        key: const Key('detail-birth-date-button'),
        onPressed: _openBirthDatePicker,
        style: _detailOutlinedButtonStyle(radius: radius).copyWith(
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 12),
          ),
          minimumSize: const WidgetStatePropertyAll(Size.zero),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                selectedDate == null
                    ? AppLocalizations.of(context).setBirthDate
                    : _displayDate(selectedDate),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            Icon(
              Icons.expand_more,
              size: 18,
              color: colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openBirthDatePicker() async {
    _dismissKeyboard();
    final result = await showAppModalBottomSheet<_BirthDatePickerResult>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _BirthDatePickerSheet(initialDate: birthDate),
    );

    if (!mounted || result == null) return;
    _refreshState(() {
      birthDate = result.clear ? null : result.date;
    });
  }

  DateTime? _parseBirthDate(String? value) {
    if (value == null || value.isEmpty) return null;
    return DateTime.tryParse(value);
  }

  String _toIsoDate(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  String _displayDate(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.day.toString().padLeft(2, '0')}';
  }

  int _ageOn(DateTime birthDate, DateTime today) {
    var age = today.year - birthDate.year;
    final birthdayPassed =
        today.month > birthDate.month ||
        (today.month == birthDate.month && today.day >= birthDate.day);
    if (!birthdayPassed) age--;
    return age;
  }

  Widget _buildStatField({
    required Key fieldKey,
    required String label,
    required TextEditingController controller,
    required double radius,
    double? labelWidth,
  }) {
    final isEditing = this.controller.isEditing;
    final colorScheme = Theme.of(context).colorScheme;

    if (!isEditing) {
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _detailReadOnlyRowHeight),
        child: Row(
          children: [
            SizedBox(
              width: labelWidth,
              child: Text(
                label,
                style: TextStyle(fontSize: 13, color: colorScheme.onSurface),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: _detailLabelGap),
            Expanded(
              child: Text(
                controller.text.isEmpty ? '—' : controller.text,
                style: TextStyle(
                  fontSize: 14,
                  color: colorScheme.onSurfaceVariant,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );
    }

    return _buildEditableLabelField(
      label: label,
      labelWidth: labelWidth,
      child: TextField(
        key: fieldKey,
        controller: controller,
        maxLines: 1,
        textAlign: TextAlign.left,
        textAlignVertical: TextAlignVertical.center,
        style: TextStyle(fontSize: 14, color: colorScheme.onSurfaceVariant),
        decoration: InputDecoration(
          isDense: false,
          constraints: BoxConstraints.tightFor(
            height: _detailEditableRowHeight,
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(radius),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(radius),
            borderSide: BorderSide(color: colorScheme.outline),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(radius),
            borderSide: BorderSide(color: colorScheme.primary, width: 2),
          ),
        ),
      ),
    );
  }

  Widget _buildEditableLabelField({
    required String label,
    double? labelWidth,
    required Widget child,
  }) {
    final colorScheme = Theme.of(context).colorScheme;

    return SizedBox(
      height: _detailEditableRowHeight,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (labelWidth == null)
            Flexible(
              fit: FlexFit.loose,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: colorScheme.onSurface),
                ),
              ),
            )
          else
            SizedBox(
              width: labelWidth,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: colorScheme.onSurface),
                ),
              ),
            ),
          const SizedBox(width: _detailLabelGap),
          Expanded(
            child: SizedBox(height: _detailEditableRowHeight, child: child),
          ),
        ],
      ),
    );
  }

  Widget _buildCard({
    Key? key,
    required String title,
    required Widget child,
    double radius = AppShapeTokens.defaultCardRadius,
    Widget? titleTrailing,
    VoidCallback? onTap,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final cardContent = Padding(
      padding: const EdgeInsets.all(_detailCardPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
              if (titleTrailing != null) ...[
                const SizedBox(width: 12),
                Flexible(
                  child: Align(
                    alignment: Alignment.topRight,
                    child: titleTrailing,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          // Sub-labels/content sit further from the card edge than
          // the section heading above them.
          Padding(
            padding: const EdgeInsets.only(left: _detailSubIndent),
            child: child,
          ),
        ],
      ),
    );

    if (onTap != null) {
      return SizedBox(
        width: double.infinity,
        child: AppSurfaceMaterial(
          key: key,
          color: colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(radius),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(radius),
            child: cardContent,
          ),
        ),
      );
    }

    return AppPanel(
      key: key,
      width: double.infinity,
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: cardContent,
    );
  }
}
