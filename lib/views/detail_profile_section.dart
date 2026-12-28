part of 'detail_view.dart';

/// Avatar-side profile section of the actress detail page: the
/// works/rating/new-work-check controls beside the avatar, the
/// profile image and photo actions, and the attribute rows.
/// Split out of detail_view.dart; behavior is unchanged.
extension _DetailProfileSection on _DetailViewState {
  Widget _buildMetadataPanel(AppLayoutTokens tokens) {
    final colorScheme = Theme.of(context).colorScheme;
    final isEditing = controller.isEditing;
    const inset = AppLayoutTokens.settingsOptionGap;
    final controlRadius = AppShapeTokens.insetRadius(tokens.cardRadius, inset);

    return AppPanel(
      key: const Key('detail-metadata-panel'),
      padding: const EdgeInsets.all(inset),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(tokens.cardRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Same total height as the avatar image in the left panel
          // (panel width minus its 8dp insets), so the three controls
          // sit flush with the avatar top and bottom.
          _buildDetailActionsColumn(
            radius: controlRadius,
            totalHeight: tokens.detailImageMaxSize - 16,
          ),
          if (isEditing) ...[
            const SizedBox(height: 12),
            _buildPhotoEditRow(radius: controlRadius),
          ],
        ],
      ),
    );
  }

  /// Works / rating / new-work-check controls beside the avatar.
  /// All three share one height and, gaps included, exactly fill
  /// [totalHeight] (the avatar height), flush top and bottom at any
  /// width. The gap shrinks on narrow layouts so each control keeps
  /// as much height as possible.
  Widget _buildDetailActionsColumn({
    required double radius,
    required double totalHeight,
  }) {
    final gap = totalHeight >= 156 ? 12.0 : 8.0;
    final controlHeight = (totalHeight - gap * 2) / 3;
    return SizedBox(
      height: totalHeight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildDetailActionButton(
            buttonKey: const Key('detail-works-button'),
            countKey: const Key('detail-works-count'),
            label: AppLocalizations.of(context).works,
            value: '${controller.workCount}',
            onPressed: _openWorks,
            radius: radius,
            height: controlHeight,
          ),
          SizedBox(height: gap),
          _buildDetailActionButton(
            buttonKey: const Key('detail-rating-button'),
            countKey: const Key('detail-rating-average'),
            label: AppLocalizations.of(context).rating,
            value: _ratingAverageLabel,
            onPressed: _openRatings,
            radius: radius,
            height: controlHeight,
          ),
          SizedBox(height: gap),
          _buildTrackingSwitch(radius: radius, height: controlHeight),
        ],
      ),
    );
  }

  /// Per-actress opt-out for the batch new-work check, placed in the
  /// blank space under the works/rating actions. Default on; retired
  /// performers can be switched off. Applies from the next check.
  Widget _buildTrackingSwitch({
    required double radius,
    required double height,
  }) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      key: const Key('detail-tracking-switch-row'),
      height: height,
      padding: const EdgeInsets.only(left: 16, right: 8),
      decoration: BoxDecoration(
        border: Border.all(color: colorScheme.outline, width: 1.1),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              l10n.trackingIncludeActress,
              style: textTheme.bodyMedium,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Switch(
            key: const Key('detail-tracking-switch'),
            value: controller.actressData.trackingEnabled,
            // The row height is fixed by the avatar-flush layout; the
            // padded 48dp tap target would overflow it on narrow
            // screens. The switch itself stays full size.
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            onChanged: (value) =>
                unawaited(controller.setTrackingEnabled(value)),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailActionButton({
    required Key buttonKey,
    required Key countKey,
    required String label,
    required String value,
    required VoidCallback onPressed,
    required double radius,
    required double height,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final textStyle = Theme.of(context).textTheme.titleMedium!.copyWith(
      fontSize: 18,
      fontWeight: FontWeight.w500,
    );

    return SizedBox(
      height: height,
      child: OutlinedButton(
        key: buttonKey,
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: colorScheme.onSurface,
          minimumSize: Size(0, height),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          side: BorderSide(color: colorScheme.outline, width: 1.1),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radius),
          ),
          textStyle: textStyle,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: textStyle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(value, key: countKey, style: textStyle),
            const SizedBox(width: 6),
            Icon(
              Icons.chevron_right,
              size: 22,
              color: colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }

  // 顯示個人照片、照片操作與屬性內容。
  Widget _buildProfilePanel(AppLayoutTokens tokens) {
    final isEditing = controller.isEditing;
    final glass = AppSurfaces.of(context).glass > 0;
    final inset = glass ? AppLayoutTokens.settingsOptionGap : 0.0;
    final controlRadius = AppShapeTokens.insetRadius(tokens.cardRadius, inset);

    return AppPanel(
      key: const Key('detail-profile-panel'),
      padding: EdgeInsets.all(inset),
      decoration: glass
          ? BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(tokens.cardRadius),
            )
          : null,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final horizontalGap = isEditing && tokens.isCompact
              ? 12.0
              : tokens.contentColumnGap;
          final availableWidth = constraints.maxWidth - horizontalGap;
          final imageSize = isEditing
              ? (availableWidth * 5 / 12).clamp(0.0, tokens.detailImageMaxSize)
              : (availableWidth / 2).clamp(0.0, tokens.detailImageMaxSize);

          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: imageSize,
                child: _buildProfileImage(imageSize, radius: controlRadius),
              ),
              SizedBox(width: horizontalGap),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Exactly the avatar height: the three controls
                    // are equal height and flush with the avatar.
                    _buildDetailActionsColumn(
                      radius: controlRadius,
                      totalHeight: imageSize,
                    ),
                    if (isEditing) ...[
                      const SizedBox(height: 12),
                      _buildPhotoEditRow(radius: controlRadius),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildProfileImage(
    double imageSize, {
    double radius = AppShapeTokens.defaultCardRadius,
  }) {
    final imgPath = controller.actressData.imgPath;
    final colorScheme = Theme.of(context).colorScheme;

    if (imgPath.isEmpty) {
      return Container(
        key: const Key('detail-profile-image'),
        width: imageSize,
        height: imageSize,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(radius),
        ),
        child: Icon(
          Icons.person,
          size: 80,
          color: colorScheme.onSurfaceVariant,
        ),
      );
    }

    final portrait = ClipRRect(
      key: const Key('detail-profile-image'),
      borderRadius: BorderRadius.circular(radius),
      child: FrameImage.file(
        imgPath,
        width: imageSize,
        height: imageSize,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => SizedBox.square(
          dimension: imageSize,
          child: const Icon(Icons.person, size: 80),
        ),
      ),
    );
    if (!PerverzijaCredit.isPortrait(imgPath)) return portrait;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [portrait, const PerverzijaCredit()],
    );
  }

  Widget _buildPhotoEditRow({required double radius}) {
    final colorScheme = Theme.of(context).colorScheme;
    final actionTextStyle = Theme.of(
      context,
    ).textTheme.labelMedium!.copyWith(fontSize: 12);
    final changeStyle = OutlinedButton.styleFrom(
      foregroundColor: colorScheme.primary,
      padding: const EdgeInsets.symmetric(horizontal: 2),
      minimumSize: Size.zero,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      textStyle: actionTextStyle,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
      ),
    );
    final deleteStyle = OutlinedButton.styleFrom(
      foregroundColor: colorScheme.error,
      side: BorderSide(color: colorScheme.error),
      padding: const EdgeInsets.symmetric(horizontal: 2),
      minimumSize: Size.zero,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      textStyle: actionTextStyle,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
      ),
    );

    return Row(
      key: const Key('detail-photo-actions'),
      children: [
        Expanded(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 32),
            child: OutlinedButton(
              key: const Key('detail-change-photo-button'),
              onPressed: _saving ? null : _changePhoto,
              style: changeStyle,
              child: Text(
                AppLocalizations.of(context).changePhoto,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 32),
            child: OutlinedButton(
              key: const Key('detail-delete-photo-button'),
              onPressed: _saving ? null : controller.deletePhoto,
              style: deleteStyle,
              child: Text(
                AppLocalizations.of(context).deletePhoto,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _changePhoto() async {
    _dismissKeyboard();
    final l10n = AppLocalizations.of(context);
    final source = await showAppModalBottomSheet<_AvatarPhotoSource>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(l10n.avatarImportAndCrop),
              leading: const Icon(Icons.file_open_outlined),
              onTap: () =>
                  Navigator.pop(context, _AvatarPhotoSource.importFile),
            ),
            ListTile(
              title: Text(l10n.avatarCropFromWork),
              leading: const Icon(Icons.movie_outlined),
              onTap: () => Navigator.pop(context, _AvatarPhotoSource.workImage),
            ),
          ],
        ),
      ),
    );
    if (!mounted || source == null) return;
    if (source == _AvatarPhotoSource.importFile) {
      await controller.changePhoto(context);
      return;
    }
    final pickedPath = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) =>
            AvatarWorkPicker(db: widget.db, actressId: widget.actressId),
      ),
    );
    if (!mounted || pickedPath == null || !controller.isEditing) return;
    await controller.processPickedImage(
      context: context,
      pickedPath: pickedPath,
    );
  }

  Widget _buildAttrViewRow() {
    final colorScheme = Theme.of(context).colorScheme;

    if (controller.currentAttrs.isEmpty) {
      return Text(
        AppLocalizations.of(context).noAttributesSet,
        style: TextStyle(fontSize: 13, color: colorScheme.outline),
      );
    }

    return Wrap(
      alignment: WrapAlignment.end,
      spacing: 14,
      runSpacing: 6,
      children: controller.currentAttrs.map((attr) {
        return Text(
          attr,
          style: TextStyle(
            fontSize: 13,
            color: colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w500,
          ),
        );
      }).toList(),
    );
  }

  Widget _buildAttrEditRow() {
    final colorScheme = Theme.of(context).colorScheme;

    return Wrap(
      alignment: WrapAlignment.end,
      spacing: 4,
      runSpacing: 4,
      children: controller.getAttrOptions(context).map((option) {
        final selected = selectedAttrs.contains(option);

        return Padding(
          padding: const EdgeInsets.only(right: 4),
          child: FilterChip(
            label: Text(
              option,
              style: TextStyle(
                fontSize: 14,
                color: selected
                    ? colorScheme.onSurface
                    : colorScheme.onSurfaceVariant,
              ),
            ),
            labelPadding: const EdgeInsets.symmetric(horizontal: 2),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            visualDensity: const VisualDensity(horizontal: -2, vertical: -4),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            selected: selected,
            showCheckmark: false,
            selectedColor: colorScheme.primary.withValues(alpha: 0.28),
            onSelected: (selected) {
              _refreshState(() {
                selected
                    ? selectedAttrs.add(option)
                    : selectedAttrs.remove(option);
              });
            },
          ),
        );
      }).toList(),
    );
  }
}
