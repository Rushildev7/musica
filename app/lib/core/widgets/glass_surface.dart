import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/expressive_theme.dart';

/// Performance-optimized frosted glass container wrapped in RepaintBoundary
/// so BackdropFilter blur stays smooth at 120Hz during scrolling.
class GlassSurface extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final double blurSigma;
  final double opacity;
  final Color? tint;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final BorderSide? border;
  final VoidCallback? onTap;

  const GlassSurface({
    super.key,
    required this.child,
    this.borderRadius = ExpressiveRadii.lg,
    this.blurSigma = 22,
    this.opacity = 0.50,
    this.tint,
    this.padding,
    this.margin,
    this.border,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final baseColor = (tint ?? scheme.surfaceContainerHigh).withValues(alpha: opacity);
    final radius = BorderRadius.circular(borderRadius);

    final inner = RepaintBoundary(
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              color: baseColor,
              borderRadius: radius,
              border: Border.fromBorderSide(
                border ??
                    BorderSide(
                      color: Colors.white.withValues(alpha: 0.12),
                      width: 1,
                    ),
              ),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withValues(alpha: 0.10),
                  Colors.white.withValues(alpha: 0.02),
                ],
              ),
            ),
            child: child,
          ),
        ),
      ),
    );

    final wrapped = margin != null ? Padding(padding: margin!, child: inner) : inner;

    if (onTap == null) return wrapped;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: wrapped,
      ),
    );
  }
}
