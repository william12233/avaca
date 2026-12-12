import 'dart:math' as math;

/// Shared shape values for surfaces that do not have responsive layout tokens.
///
/// Responsive cards use the card radius from the layout policy. See
/// `docs/ui-guidelines.md` for the relationship between nested surfaces.
abstract final class AppShapeTokens {
  AppShapeTokens._();

  /// Material 3's large dialog shape, also used on the top of bottom sheets.
  static const double dialogRadius = 28;

  static const double defaultCardRadius = 12;
  static const double expandedCardRadius = 16;
  static const double inputRadius = defaultCardRadius;
  static const double popupMenuRadius = defaultCardRadius;
  static const double pillRadius = 30;
  static const double swatchRadius = 6;
  static const double thumbnailRadius = 8;

  /// Radius measured from edges that inset from a shared outer corner.
  static double insetRadius(double outerRadius, double inset) =>
      math.max(0, outerRadius - inset);
}
