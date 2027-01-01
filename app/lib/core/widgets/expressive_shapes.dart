import 'package:flutter/material.dart';

import '../theme/expressive_theme.dart';

/// Material 3 Expressive morphing Play/Pause button that transitions between
/// a full circle/pill (paused) and a bold rounded squircle (playing).
class ExpressivePlayButton extends StatelessWidget {
  final bool isPlaying;
  final bool isLoading;
  final double size;
  final VoidCallback onPressed;
  final Color? backgroundColor;
  final Color? foregroundColor;

  const ExpressivePlayButton({
    super.key,
    required this.isPlaying,
    required this.onPressed,
    this.isLoading = false,
    this.size = 76,
    this.backgroundColor,
    this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = backgroundColor ?? scheme.primaryContainer;
    final fg = foregroundColor ?? scheme.onPrimaryContainer;
    final radius = isPlaying ? size * 0.30 : size * 0.5;

    return GestureDetector(
      onTap: onPressed,
      child: AnimatedContainer(
        duration: ExpressiveMotion.medium,
        curve: ExpressiveMotion.spatial,
        width: isPlaying ? size * 1.12 : size,
        height: size,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(radius),
          boxShadow: [
            BoxShadow(
              color: bg.withValues(alpha: 0.42),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Center(
          child: isLoading
              ? SizedBox(
                  width: size * 0.38,
                  height: size * 0.38,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: fg,
                  ),
                )
              : AnimatedSwitcher(
                  duration: ExpressiveMotion.quick,
                  transitionBuilder: (child, anim) => ScaleTransition(
                    scale: anim,
                    child: child,
                  ),
                  child: Icon(
                    isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    key: ValueKey(isPlaying),
                    size: size * 0.52,
                    color: fg,
                  ),
                ),
        ),
      ),
    );
  }
}

/// Expressive pill chip with animated selection color and padding.
class ExpressivePillChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  const ExpressivePillChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: ExpressiveMotion.quick,
        curve: ExpressiveMotion.spatial,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? scheme.primaryContainer
              : Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(
            selected ? ExpressiveRadii.md : ExpressiveRadii.pill,
          ),
          border: Border.all(
            color: selected
                ? scheme.primary.withValues(alpha: 0.55)
                : Colors.white.withValues(alpha: 0.12),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 16,
                color: selected ? scheme.onPrimaryContainer : scheme.onSurface,
              ),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: selected ? scheme.onPrimaryContainer : scheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
