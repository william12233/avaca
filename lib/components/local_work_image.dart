import 'dart:io';

import 'package:flutter/material.dart';

class LocalWorkImage extends StatelessWidget {
  const LocalWorkImage({
    super.key,
    required this.path,
    this.fallbackPath,
    this.fit = BoxFit.cover,
    this.showPlaceholder = true,
  });

  final String path;
  final String? fallbackPath;
  final BoxFit fit;
  final bool showPlaceholder;

  @override
  Widget build(BuildContext context) {
    final fallback = fallbackPath;
    return _image(path, () {
      if (fallback == null || fallback == path) return _placeholder(context);
      return _image(fallback, () => _placeholder(context));
    });
  }

  Widget _image(String imagePath, Widget Function() onUnavailable) {
    if (imagePath.isNotEmpty && File(imagePath).existsSync()) {
      return Image.file(
        File(imagePath),
        fit: fit,
        errorBuilder: (context, error, stackTrace) => onUnavailable(),
      );
    }
    return onUnavailable();
  }

  Widget _placeholder(BuildContext context) {
    if (!showPlaceholder) return const SizedBox.expand();
    final colorScheme = Theme.of(context).colorScheme;
    return ColoredBox(
      color: colorScheme.surfaceContainerHighest,
      child: Center(
        child: Icon(
          Icons.movie_outlined,
          color: colorScheme.onSurfaceVariant,
          size: 36,
        ),
      ),
    );
  }
}
