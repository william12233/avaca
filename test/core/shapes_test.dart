import 'package:avaca/core/shapes.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('keeps the shared UI shape contract stable', () {
    expect(AppShapeTokens.defaultCardRadius, 12);
    expect(AppShapeTokens.inputRadius, AppShapeTokens.defaultCardRadius);
    expect(AppShapeTokens.popupMenuRadius, AppShapeTokens.defaultCardRadius);
    expect(AppShapeTokens.dialogRadius, 28);
  });

  test('derives shared corners from the actual edge inset', () {
    expect(AppShapeTokens.insetRadius(16, 0), 16);
    expect(AppShapeTokens.insetRadius(16, 8), 8);
    expect(AppShapeTokens.insetRadius(12, 5), 7);
    expect(AppShapeTokens.insetRadius(12, 12), 0);
    expect(AppShapeTokens.insetRadius(12, 16), 0);
  });
}
