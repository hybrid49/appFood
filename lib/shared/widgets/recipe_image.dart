import 'dart:io';

import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';

/// Affiche une image réseau ou un fichier local (recettes perso).
class RecipeImage extends StatelessWidget {
  const RecipeImage({
    super.key,
    required this.source,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.borderRadius,
    this.placeholder,
  });

  final String? source;
  final BoxFit fit;
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;
  final Widget? placeholder;

  static bool isLocalPath(String? s) {
    if (s == null || s.isEmpty) return false;
    if (s.startsWith('http://') || s.startsWith('https://')) return false;
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final child = _buildContent(theme);

    if (borderRadius != null) {
      return ClipRRect(
        borderRadius: borderRadius!,
        child: SizedBox(width: width, height: height, child: child),
      );
    }
    return SizedBox(width: width, height: height, child: child);
  }

  Widget _buildContent(ThemeData theme) {
    final s = source?.trim();
    if (s == null || s.isEmpty) {
      return placeholder ??
          ColoredBox(
            color: theme.colorScheme.surfaceContainerHighest,
            child: Icon(Icons.restaurant, color: theme.colorScheme.outline),
          );
    }

    if (isLocalPath(s)) {
      final file = File(s);
      if (!file.existsSync()) {
        return placeholder ??
            ColoredBox(
              color: theme.colorScheme.surfaceContainerHighest,
              child: Icon(Icons.broken_image_outlined,
                  color: theme.colorScheme.outline),
            );
      }
      return Image.file(file, fit: fit, width: width, height: height);
    }

    return CachedNetworkImage(
      imageUrl: s,
      fit: fit,
      width: width,
      height: height,
      placeholder: (_, __) =>
          ColoredBox(color: theme.colorScheme.surfaceContainerHighest),
      errorWidget: (_, __, ___) =>
          placeholder ??
          ColoredBox(
            color: theme.colorScheme.surfaceContainerHighest,
            child: Icon(Icons.broken_image_outlined,
                color: theme.colorScheme.outline),
          ),
    );
  }
}
