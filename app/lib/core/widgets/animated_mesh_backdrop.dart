import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/artwork_palette.dart';
import '../theme/expressive_theme.dart';

/// Performance-isolated ambient blurred color mesh driven by the active album artwork.
class AnimatedMeshBackdrop extends StatelessWidget {
  final ArtworkColors colors;
  final double blurIntensity;
  final Widget child;

  const AnimatedMeshBackdrop({
    super.key,
    required this.colors,
    required this.child,
    this.blurIntensity = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    final sigma = 60.0 * blurIntensity.clamp(0.2, 1.8);

    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: Color(0xFF09090E)),
              AnimatedContainer(
                duration: ExpressiveMotion.ambient,
                curve: ExpressiveMotion.spatial,
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(-0.75, -0.82),
                    radius: 1.25,
                    colors: [
                      colors.primary.withValues(alpha: 0.56),
                      colors.primary.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
              AnimatedContainer(
                duration: ExpressiveMotion.ambient,
                curve: ExpressiveMotion.spatial,
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0.85, -0.15),
                    radius: 1.15,
                    colors: [
                      colors.secondary.withValues(alpha: 0.44),
                      colors.secondary.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
              AnimatedContainer(
                duration: ExpressiveMotion.ambient,
                curve: ExpressiveMotion.spatial,
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0.1, 0.92),
                    radius: 1.25,
                    colors: [
                      colors.accent.withValues(alpha: 0.32),
                      colors.accent.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
              BackdropFilter(
                filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
                child: ColoredBox(
                  color: const Color(0xFF0A0A10).withValues(alpha: 0.28),
                ),
              ),
            ],
          ),
        ),
        child,
      ],
    );
  }
}
