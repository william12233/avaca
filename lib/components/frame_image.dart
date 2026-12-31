import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Alignment for actress avatar slots (square, [BoxFit.cover]).
///
/// Western catalog portraits are tall upper/full-body shots (sampled
/// Perverzija portraits are 400x518-600, face near the top), so a centered
/// square crop cuts off the head. Anchoring to the top keeps the face.
/// Square avatars (typical JP sources) have no overflow and are unaffected;
/// landscape images crop horizontally, where this is still centered.
const avatarImageAlignment = Alignment.topCenter;

/// Decodes a local image at the physical resolution of its preview.
class FrameImage extends StatelessWidget {
  FrameImage.file(
    String path, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.errorBuilder,
    this.frameBuilder,
    this.excludeFromSemantics = false,
  }) : source = FileImage(File(path));

  FrameImage.memory(
    Uint8List bytes, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.errorBuilder,
    this.frameBuilder,
    this.excludeFromSemantics = false,
  }) : source = MemoryImage(bytes);

  final ImageProvider<Object> source;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Alignment alignment;
  final ImageErrorWidgetBuilder? errorBuilder;
  final ImageFrameBuilder? frameBuilder;
  final bool excludeFromSemantics;

  @override
  Widget build(BuildContext context) {
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final frameWidth = constraints.constrainWidth(
          width ?? constraints.maxWidth,
        );
        final frameHeight = constraints.constrainHeight(
          height ?? constraints.maxHeight,
        );
        final targetWidth = _bucket(frameWidth, pixelRatio);
        final targetHeight = _bucket(frameHeight, pixelRatio);
        return Image(
          image: _FrameImageProvider((
            source: source,
            width: targetWidth,
            height: targetHeight,
            fit: fit,
          )),
          width: width,
          height: height,
          fit: fit,
          alignment: alignment,
          errorBuilder: errorBuilder,
          frameBuilder: frameBuilder,
          excludeFromSemantics: excludeFromSemantics,
        );
      },
    );
  }

  static int? _bucket(double logical, double pixelRatio) => logical.isFinite
      ? math.max(1, (logical * pixelRatio / 32).ceil()) * 32
      : null;
}

typedef _FrameImageKey = ({
  ImageProvider<Object> source,
  int? width,
  int? height,
  BoxFit fit,
});

class _FrameImageProvider extends ImageProvider<_FrameImageKey> {
  const _FrameImageProvider(this.key);

  final _FrameImageKey key;

  @override
  Future<_FrameImageKey> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(key);

  @override
  ImageStreamCompleter loadImage(
    _FrameImageKey key,
    ImageDecoderCallback decode,
  ) {
    final source = key.source;
    final cache = PaintingBinding.instance.imageCache;
    if (source is FileImage) {
      _fileImageCache = cache;
      // Only track loaded variants. Prune entries already removed by Flutter.
      if (_fileVariants.length >= _pruneAt) {
        _fileVariants.removeWhere(
          (variant) => !cache.statusForKey(variant).tracked,
        );
        _pruneAt = math.max(256, _fileVariants.length * 2);
      }
      _fileVariants.add(key);
    }
    final completer = source.loadImage(
      source,
      (buffer, {getTargetSize}) => decode(
        buffer,
        getTargetSize: (width, height) {
          final scale = _scale(key, width, height);
          if (scale >= 1) return const ui.TargetImageSize();
          return ui.TargetImageSize(
            width: math.max(1, (width * scale).ceil()),
            height: math.max(1, (height * scale).ceil()),
          );
        },
      ),
    );
    completer.addEphemeralErrorListener((_, _) {
      scheduleMicrotask(() {
        cache.evict(key);
        _fileVariants.remove(key);
      });
    });
    return completer;
  }

  static double _scale(_FrameImageKey key, int width, int height) {
    final widthScale = key.width == null ? null : key.width! / width;
    final heightScale = key.height == null ? null : key.height! / height;
    if (widthScale == null) return heightScale ?? 1;
    if (heightScale == null) return widthScale;
    return switch (key.fit) {
      BoxFit.contain || BoxFit.scaleDown => math.min(widthScale, heightScale),
      BoxFit.fitWidth => widthScale,
      BoxFit.fitHeight => heightScale,
      BoxFit.cover || BoxFit.fill => math.max(widthScale, heightScale),
      BoxFit.none => 1,
    };
  }
}

final _fileVariants = <_FrameImageKey>{};
ImageCache? _fileImageCache;
int _pruneAt = 256;

/// Invalidates all loaded preview sizes for a file that changed on disk.
void evictFrameFileImage(String path) {
  final source = FileImage(File(path));
  final cache = _fileImageCache;
  if (cache == null) return;
  cache.evict(source);
  _fileVariants.removeWhere((key) {
    if (key.source != source) return false;
    cache.evict(key);
    return true;
  });
}
