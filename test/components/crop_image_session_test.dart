import 'dart:io';

import 'package:avaca/components/crop_image_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as path;

void main() {
  test('creates a small preview and crops the oriented original', () async {
    final directory = await Directory.systemTemp.createTemp('avaca-crop-test-');
    addTearDown(() => directory.delete(recursive: true));
    final input = File(path.join(directory.path, 'input.jpg'));
    final source = img.Image(width: 800, height: 400);
    source.exif.imageIfd.orientation = 6;
    await input.writeAsBytes(img.encodeJpg(source));

    final session = CropImageSession(input.path);
    addTearDown(session.close);
    final preview = await session.preview(128);
    final decoded = img.decodeJpg(preview.bytes)!;
    expect((preview.width, preview.height), (400, 800));
    expect((decoded.width, decoded.height), (64, 128));

    final output = File(path.join(directory.path, 'output.jpg'));
    await session.crop(outputPath: output.path, zoom: 2, x: 1, y: 1);
    final crop = img.decodeJpg(await output.readAsBytes())!;
    expect((crop.width, crop.height), (200, 200));
  });
}
