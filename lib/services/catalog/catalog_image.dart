import 'dart:io';
import 'dart:typed_data';

import '../javbus/work_image_downloader.dart';
import '../safe_image.dart';

const _maxBytes = 15 * 1024 * 1024;

final class CatalogImage {
  const CatalogImage(this.bytes, this.dimensions, this.sourceUri);

  final Uint8List bytes;
  final ImageDimensions dimensions;
  final Uri sourceUri;

  int get pixels => dimensions.width * dimensions.height;

  Future<void> save(String path) async {
    final file = File(path);
    await file.parent.create(recursive: true);
    final staged = await file.parent.createTemp('.avaca-image-');
    try {
      final temp = await File(
        '${staged.path}/image',
      ).writeAsBytes(bytes, flush: true);
      await temp.rename(path);
    } finally {
      await staged.delete(recursive: true);
    }
  }
}

Future<CatalogImage?> bestCatalogImage(
  Iterable<Uri> urls, {
  BinaryTransport? transport,
  bool Function()? isCancelled,
}) async {
  CatalogImage? best;
  for (final uri in urls.toSet()) {
    if (isCancelled?.call() == true) break;
    if (uri.scheme != 'https' || uri.port != 443 || uri.userInfo.isNotEmpty) {
      continue;
    }
    final owned = transport == null
        ? HttpBinaryTransport(allowedHosts: {uri.host}, maxBytes: _maxBytes)
        : null;
    try {
      final response = await (transport ?? owned!).get(uri);
      if (response.statusCode != 200 || response.bodyBytes.length > _maxBytes) {
        continue;
      }
      final dimensions = safeImageDimensions(response.bytes);
      if (dimensions == null) continue;
      final next = CatalogImage(response.bytes, dimensions, uri);
      if (next.pixels > (best?.pixels ?? 0)) best = next;
    } on Exception {
      continue;
    } on RangeError {
      continue;
    } finally {
      owned?.close();
    }
  }
  return best;
}

Future<ImageDimensions?> localCatalogImageDimensions(String location) async {
  if (location.isEmpty) return null;
  try {
    final file = File(location);
    if (await file.length() > _maxBytes) return null;
    return safeImageDimensions(await file.readAsBytes());
  } on Exception {
    return null;
  } on RangeError {
    return null;
  }
}
