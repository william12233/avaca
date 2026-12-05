import 'dart:async';
import 'dart:ui' as ui;

import 'package:avaca/components/frame_image.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  for (final (fit, width, height) in [
    (BoxFit.cover, 384, 192),
    (BoxFit.contain, 192, 96),
  ]) {
    testWidgets('decodes $fit at the frame’s physical pixel size', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.resetDevicePixelRatio);
      final bytes = img.encodeJpg(img.Image(width: 1024, height: 512));
      ui.Image? decoded;
      await tester.runAsync(() async {
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: SizedBox.square(
                dimension: 64,
                child: FrameImage.memory(bytes, fit: fit),
              ),
            ),
          ),
        );
        final image = tester.widget<Image>(find.byType(Image));
        final stream = image.image.resolve(ImageConfiguration.empty);
        decoded = await _readFrame(stream);
        addTearDown(decoded!.dispose);
      });
      expect(decoded?.width, width);
      expect(decoded?.height, height);
    });
  }
}

Future<ui.Image> _readFrame(ImageStream stream) async {
  final result = Completer<ui.Image>();
  final listener = ImageStreamListener((info, _) {
    result.complete(info.image);
  }, onError: result.completeError);
  stream.addListener(listener);
  try {
    return await result.future.timeout(const Duration(seconds: 5));
  } finally {
    stream.removeListener(listener);
  }
}
