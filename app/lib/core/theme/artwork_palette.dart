import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:palette_generator/palette_generator.dart';

class ArtworkColors {
  final Color primary;
  final Color secondary;
  final Color accent;

  const ArtworkColors({
    required this.primary,
    required this.secondary,
    required this.accent,
  });

  static const ArtworkColors fallback = ArtworkColors(
    primary: Color(0xFF7B61FF),
    secondary: Color(0xFF2EC4B6),
    accent: Color(0xFFFF6B9D),
  );
}

class ArtworkPaletteExtractor {
  ArtworkPaletteExtractor._();

  static final Map<String, ArtworkColors> _cache = {};

  static Future<ArtworkColors> extract(String? imageUrl) async {
    if (imageUrl == null || imageUrl.isEmpty) {
      return ArtworkColors.fallback;
    }
    final cached = _cache[imageUrl];
    if (cached != null) return cached;

    try {
      final palette = await PaletteGenerator.fromImageProvider(
        CachedNetworkImageProvider(imageUrl),
        size: const Size(96, 96),
        maximumColorCount: 16,
      );

      final primary = palette.vibrantColor?.color ??
          palette.lightVibrantColor?.color ??
          palette.dominantColor?.color ??
          ArtworkColors.fallback.primary;
      final secondary = palette.mutedColor?.color ??
          palette.darkVibrantColor?.color ??
          ArtworkColors.fallback.secondary;
      final accent = palette.lightVibrantColor?.color ??
          palette.darkMutedColor?.color ??
          ArtworkColors.fallback.accent;

      final result = ArtworkColors(
        primary: primary,
        secondary: secondary,
        accent: accent,
      );
      _cache[imageUrl] = result;
      return result;
    } catch (_) {
      return ArtworkColors.fallback;
    }
  }
}
