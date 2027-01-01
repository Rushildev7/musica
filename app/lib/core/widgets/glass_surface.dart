import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/expressive_theme.dart';

/// Performance-tuned frosted glass container.
/// - Reserves real `BackdropFilter` for floating bars & sheets (`useBlur: true`),
///   with sigma capped for silky 120Hz scrolling on mobile GPUs.
/// - Scrolling list cards can pass `useBlur: false` for a crisp tonal glass look
///   at near-zero GPU cost.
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
  final bool useBlur;

  const GlassSurface({
    super.key,
    required this.child,
    this.borderRadius = ExpressiveRadii.lg,
    this.blurSigma = 16,
    this.opacity = 0.50,
    this.tint,
    this.padding,
    this.margin,
    this.border,
    this.onTap,
    this.useBlur = true,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final baseColor = (tint ?? scheme.surfaceContainerHigh).withValues(alpha: opacity);
    final radius = BorderRadius.circular(borderRadius);
    final effectiveSigma = blurSigma.clamp(0.0, 18.0);

    final box = Container(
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
    );

    final inner = useBlur && effectiveSigma > 0.5
        ? RepaintBoundary(
            child: ClipRRect(
              borderRadius: radius,
              child: BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: effectiveSigma,
                  sigmaY: effectiveSigma,
                ),
                child: box,
              ),
            ),
          )
        : box;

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
