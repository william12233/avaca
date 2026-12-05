import 'dart:typed_data';

import 'package:image/image.dart' as image;

bool isDmmActressPortraitUri(Uri uri) {
  final path = uri.path.toLowerCase();
  return uri.scheme == 'https' &&
      uri.userInfo.isEmpty &&
      uri.host.toLowerCase() == 'pics.dmm.co.jp' &&
      uri.port == 443 &&
      RegExp(r'^/mono/actjpgs/[a-z0-9_-]+[.]jpg$').hasMatch(path);
}

bool isSafeDecodableImage(
  Uint8List bytes, {
  int maxDimension = 10000,
  int maxPixels = 25000000,
}) =>
    safeImageDimensions(
      bytes,
      maxDimension: maxDimension,
      maxPixels: maxPixels,
    ) !=
    null;

typedef ImageDimensions = ({int width, int height});

ImageDimensions? safeImageDimensions(
  Uint8List bytes, {
  int maxDimension = 10000,
  int maxPixels = 25000000,
}) {
  final decoder = image.findDecoderForData(bytes);
  if (decoder == null ||
      (decoder.format != image.ImageFormat.jpg &&
          decoder.format != image.ImageFormat.png &&
          decoder.format != image.ImageFormat.webp)) {
    return null;
  }

  final info = decoder.startDecode(bytes);
  if (info == null ||
      info.width < 1 ||
      info.height < 1 ||
      info.width > maxDimension ||
      info.height > maxDimension ||
      info.width * info.height > maxPixels) {
    return null;
  }

  return decoder.decodeFrame(0) == null
      ? null
      : (width: info.width, height: info.height);
}
