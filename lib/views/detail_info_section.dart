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

  Widget _buildBodyPanel(AppLayoutTokens tokens) {
    final isEditing = controller.isEditing;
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
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: KeyedSubtree(
                    key: const Key('detail-attributes'),
                    child: _buildAttrEditRow(),
                  ),
                ),
                const SizedBox(height: _detailEditableFieldGap),
                _buildEditableBodyFields(radius: AppShapeTokens.inputRadius),
              ],
            )
          : _buildBodyViewFields(radius: AppShapeTokens.inputRadius),
    );
  }

  Widget _buildBodyViewFields({required double radius}) {
    return Column(
      children: [
        _buildBirthDateField(radius: radius),
        _buildStatField(
          fieldKey: const Key('detail-height-field'),
          label: AppLocalizations.of(context).heightCm,
          controller: heightController,
          radius: radius,
        ),
        _buildStatField(
          fieldKey: const Key('detail-cup-field'),
          label: AppLocalizations.of(context).cup,
          controller: cupController,
          radius: radius,
        ),
        _buildStatField(
          fieldKey: const Key('detail-measurements-field'),
          label: AppLocalizations.of(context).measurements,
          controller: bwhController,
          radius: radius,
        ),
        _buildAliasesField(),
      ],
    );
  }

  Widget _buildEditableBodyFields({required double radius}) {
    final l10n = AppLocalizations.of(context);
    final labelWidth = _editableLabelWidth([
      l10n.birthDate,
      l10n.heightCm,
      l10n.cup,
      l10n.measurements,
    ]);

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
        _buildAliasesField(),
      ],
    );
  }

  Widget _buildAliasesField() {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final visibleAliases = controller.aliases.take(2).join('、');
    final summary = visibleAliases.isEmpty ? l10n.noAliases : visibleAliases;

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: _detailReadOnlyRowHeight),
      child: Row(
        children: [
          SizedBox(
            width: 90,
            child: Text(
              l10n.aliases,
              style: TextStyle(fontSize: 13, color: colorScheme.onSurface),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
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
          TextButton(
            key: const Key('detail-aliases-ellipsis'),
            onPressed: _openAliases,
            style: TextButton.styleFrom(
              foregroundColor: colorScheme.onSurfaceVariant,
              minimumSize: const Size(28, _detailReadOnlyRowHeight),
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

    return maxWidth.ceilToDouble();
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
              minLines: 5,
              maxLines: 10,
              decoration: InputDecoration(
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
              width: 90,
              child: Text(
                label,
                style: TextStyle(fontSize: 13, color: colorScheme.onSurface),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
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
          padding: const WidgetStatePropertyAll(EdgeInsets.zero),
          minimumSize: const WidgetStatePropertyAll(Size.zero),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            selectedDate == null
                ? AppLocalizations.of(context).setBirthDate
                : _displayDate(selectedDate),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 14, color: colorScheme.onSurfaceVariant),
          ),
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
              width: 90,
              child: Text(
                label,
                style: TextStyle(fontSize: 13, color: colorScheme.onSurface),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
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
          contentPadding: const EdgeInsets.symmetric(horizontal: 8),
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
          const SizedBox(width: 6),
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
      padding: const EdgeInsets.all(16),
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
          const SizedBox(height: 18),
          child,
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
