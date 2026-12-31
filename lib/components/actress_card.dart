import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;

import 'frame_image.dart';
import 'package:flutter/material.dart';
import 'package:avaca/l10n/app_localizations.dart';
import '../core/shapes.dart';
import 'app_glass_components.dart';

/// 顯示單一演員資料的卡片。
class ActressCard extends StatelessWidget {
  const ActressCard({
    super.key,
    required this.name,
    this.imgPath,
    this.rank,
    this.ratingLabel,
    this.labelColors = const [],
    this.onTap,
  });

  /// 演員名稱。
  final String name;

  /// 演員圖片的本機檔案路徑。
  final String? imgPath;

  /// Position in the currently selected rating ranking.
  final int? rank;

  /// Score for the selected ranking criterion.
  final String? ratingLabel;
  final List<Color> labelColors;

  /// 點擊卡片時執行的回呼。
  final VoidCallback? onTap;

  static const double _cardBorderRadius = AppShapeTokens.defaultCardRadius;
  static const double _labelBorderWidth = 2;
  static const double _labelSegmentLength = 21;
  // The stroke centerline of a quarter circle has the same length as a segment.
  static const double _labelCornerRadius =
      _labelBorderWidth / 2 + 2 * _labelSegmentLength / math.pi;
  static const _labeledBorderRadius = BorderRadius.only(
    topLeft: Radius.circular(_labelCornerRadius),
    topRight: Radius.circular(_cardBorderRadius),
    bottomLeft: Radius.circular(_cardBorderRadius),
    bottomRight: Radius.circular(_cardBorderRadius),
  );
  static const double _cardPadding = 5;
  static const double _spacingBetweenImageAndName = 5;
  static const double _placeholderIconSize = 40;
  static const double _placeholderTextSize = 10;
  static const double _nameTextSize = 16;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final borderRadius = labelColors.isEmpty
        ? const BorderRadius.all(Radius.circular(_cardBorderRadius))
        : _labeledBorderRadius;

    final card = AppCard(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      color: colorScheme.surfaceContainerHighest,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: borderRadius,
        side: BorderSide(width: 1, color: colorScheme.outline),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: borderRadius,
        child: Padding(
          padding: const EdgeInsets.all(_cardPadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildImageBox(context, borderRadius),
              const SizedBox(height: _spacingBetweenImageAndName),
              _buildNameText(context),
            ],
          ),
        ),
      ),
    );
    return Align(
      alignment: Alignment.topCenter,
      child: labelColors.isEmpty
          ? card
          : CustomPaint(
              foregroundPainter: _LabelBorderPainter(labelColors),
              child: card,
            ),
    );
  }

  /// 建立固定為正方形的圖片區塊。
  Widget _buildImageBox(BuildContext context, BorderRadius cardRadius) {
    final innerRadius = Radius.circular(
      AppShapeTokens.insetRadius(_cardBorderRadius, _cardPadding),
    );
    final imageRadius = BorderRadius.only(
      topLeft: Radius.circular(
        AppShapeTokens.insetRadius(cardRadius.topLeft.x, _cardPadding),
      ),
      topRight: innerRadius,
      bottomLeft: innerRadius,
      bottomRight: innerRadius,
    );
    return AspectRatio(
      aspectRatio: 1.0,
      child: ClipRRect(
        borderRadius: imageRadius,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _buildCoverContent(context),
            if (rank != null)
              Positioned(
                top: 4,
                left: 4,
                child: IgnorePointer(
                  child: _buildRankingBadge(context, '#$rank'),
                ),
              ),
            if (ratingLabel != null)
              Positioned(
                top: 4,
                right: 4,
                child: IgnorePointer(
                  child: _buildRankingBadge(context, ratingLabel!),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildRankingBadge(BuildContext context, String text) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: colorScheme.surface.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(AppShapeTokens.pillRadius),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: colorScheme.onSurface,
          fontSize: 10,
          height: 1,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  /// 根據圖片路徑決定顯示圖片或預設佔位內容。
  Widget _buildCoverContent(BuildContext context) {
    final path = imgPath;

    if (path != null && path.trim().isNotEmpty) {
      return FrameImage.file(
        path,
        fit: BoxFit.cover,
        alignment: avatarImageAlignment,
        errorBuilder: (context, error, stackTrace) {
          return _buildEmptyImagePlaceholder(context);
        },
      );
    }

    return _buildEmptyImagePlaceholder(context);
  }

  /// 建立沒有圖片或圖片讀取失敗時的佔位內容。
  Widget _buildEmptyImagePlaceholder(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    return Container(
      color: colorScheme.surfaceContainerHighest,
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            Icons.image_not_supported,
            size: _placeholderIconSize,
            color: colorScheme.onSurface,
          ),
          Text(
            l10n.noPhoto,
            style: TextStyle(
              fontSize: _placeholderTextSize,
              color: colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }

  /// 建立卡片底部的演員名稱文字。
  Widget _buildNameText(BuildContext context) {
    return Text(
      name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: _nameTextSize,
        height: 1.0,
        fontWeight: FontWeight.bold,
        color: Theme.of(context).colorScheme.onSurface,
      ),
    );
  }
}

class _LabelBorderPainter extends CustomPainter {
  const _LabelBorderPainter(this.colors);

  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    const width = ActressCard._labelBorderWidth;
    final outline = ActressCard._labeledBorderRadius
        .toRRect(Offset.zero & size)
        .scaleRadii();
    final corner = outline.tlRadiusX;
    final arcRadius = corner - width / 2;
    if (arcRadius <= 0) return;
    canvas.drawArc(
      Rect.fromCircle(center: Offset(corner, corner), radius: arcRadius),
      math.pi,
      math.pi / 2,
      false,
      Paint()
        ..color = colors.first
        ..style = PaintingStyle.stroke
        ..strokeWidth = width,
    );

    final available = size.width - corner - outline.trRadiusX;
    if (colors.length == 1 || available <= 0) return;
    final length = math.min(
      ActressCard._labelSegmentLength,
      available / (colors.length - 1),
    );
    final paint = Paint()..isAntiAlias = false;
    for (var index = 1; index < colors.length; index++) {
      canvas.drawRect(
        Rect.fromLTRB(
          corner + (index - 1) * length,
          0,
          corner + index * length,
          width,
        ),
        paint..color = colors[index],
      );
    }
  }

  @override
  bool shouldRepaint(_LabelBorderPainter oldDelegate) =>
      !listEquals(colors, oldDelegate.colors);
}
