import 'package:flutter/material.dart';

import '../theme/artwork_palette.dart';
import '../theme/expressive_theme.dart';

/// Silky 120Hz ambient color mesh driven by the active album artwork.
/// Uses pure GPU radial gradients without a redundant full-screen BackdropFilter,
/// eliminating scroll & animation stutters on mobile GPUs.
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
    final strength = (0.38 + 0.24 * blurIntensity).clamp(0.25, 0.72);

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
                    center: const Alignment(-0.78, -0.84),
                    radius: 1.35,
                    colors: [
                      colors.primary.withValues(alpha: strength),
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
                    center: const Alignment(0.88, -0.18),
                    radius: 1.28,
                    colors: [
                      colors.secondary.withValues(alpha: strength * 0.8),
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
                    center: const Alignment(0.12, 0.92),
                    radius: 1.35,
                    colors: [
                      colors.accent.withValues(alpha: strength * 0.6),
                      colors.accent.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
              const ColoredBox(color: Color(0x300A0A10)),
            ],
          ),
        ),
        child,
      ],
    );
  }
}
