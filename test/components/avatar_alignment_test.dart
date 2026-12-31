import 'dart:io';

import 'package:avaca/components/actress_card.dart';
import 'package:avaca/components/frame_image.dart';
import 'package:avaca/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

/// Western catalog portraits are tall upper/full-body shots (Perverzija
/// samples: 400x518-600, face near the top). The square avatar slot must
/// anchor the cover crop to the top or the head is cut off; square JP
/// avatars have no overflow and must look unchanged.
void main() {
  late Directory dir;
  late Map<String, String> paths;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('avatar_alignment');
    // Top band red ("face"), rest blue: a centered crop of the portrait
    // fixture would push the red band out of the square slot.
    img.Image fixture(int width, int height) {
      final image = img.Image(width: width, height: height);
      img.fill(image, color: img.ColorRgb8(30, 80, 200));
      img.fillRect(
        image,
        x1: 0,
        y1: 0,
        x2: width - 1,
        y2: height ~/ 5,
        color: img.ColorRgb8(220, 40, 40),
      );
      return image;
    }

    paths = {};
    for (final (name, width, height) in [
      ('portrait', 400, 560),
      ('landscape', 560, 400),
      ('square', 400, 400),
    ]) {
      final file = File('${dir.path}/$name.png');
      await file.writeAsBytes(img.encodePng(fixture(width, height)));
      paths[name] = file.path;
    }
  });

  tearDown(() async {
    await dir.delete(recursive: true);
  });

  for (final brightness in Brightness.values) {
    testWidgets('actress card anchors avatar crop to top ($brightness)', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Row(
                children: [
                  for (final name in ['portrait', 'landscape', 'square'])
                    SizedBox(
                      width: 120,
                      child: ActressCard(name: name, imgPath: paths[name]),
                    ),
                ],
              ),
            ),
          ),
        );
        // File images decode asynchronously; let them land before the golden.
        await Future<void>.delayed(const Duration(milliseconds: 500));
      });
      await tester.pump();
      final images = tester.widgetList<Image>(find.byType(Image)).toList();
      expect(images, hasLength(3));
      for (final image in images) {
        expect(image.fit, BoxFit.cover);
        expect(image.alignment, Alignment.topCenter);
      }
      await expectLater(
        find.byType(Row),
        matchesGoldenFile('goldens/avatar_alignment_${brightness.name}.png'),
      );
    });
  }

  testWidgets('FrameImage defaults to centered alignment', (tester) async {
    final bytes = img.encodePng(img.Image(width: 10, height: 10));
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: FrameImage.memory(bytes),
      ),
    );
    expect(
      tester.widget<Image>(find.byType(Image)).alignment,
      Alignment.center,
    );
  });
}
