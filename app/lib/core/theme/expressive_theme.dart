import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Material 3 Expressive (Android 16/17 inspired) design tokens & motion curves.
class ExpressiveMotion {
  ExpressiveMotion._();

  /// Expressive spatial transition (bouncy-smooth deceleration).
  static const Curve spatial = Cubic(0.22, 1.0, 0.36, 1.0);

  /// Emphasized accelerate/decelerate curve for morphing controls.
  static const Curve emphasized = Cubic(0.2, 0.0, 0.0, 1.0);

  /// Fast micro-interaction spring feel.
  static const Duration quick = Duration(milliseconds: 220);

  /// Standard layout/morph transition.
  static const Duration medium = Duration(milliseconds: 380);

  /// Slow ambient color & backdrop crossfade.
  static const Duration ambient = Duration(milliseconds: 700);
}

class ExpressiveRadii {
  ExpressiveRadii._();

  static const double sm = 16;
  static const double md = 24;
  static const double lg = 28;
  static const double xl = 36;
  static const double pill = 999;
}

class ExpressiveTheme {
  ExpressiveTheme._();

  static const Color defaultSeed = Color(0xFF7B61FF);

  static ThemeData dark({ColorScheme? dynamicScheme, Color seed = defaultSeed}) {
    final colorScheme = dynamicScheme?.brightness == Brightness.dark
        ? dynamicScheme!
        : ColorScheme.fromSeed(
            seedColor: seed,
            brightness: Brightness.dark,
            contrastLevel: 0.0,
          );

    final baseText = GoogleFonts.plusJakartaSansTextTheme(
      ThemeData(brightness: Brightness.dark).textTheme,
    );

    final textTheme = baseText.copyWith(
      displaySmall: baseText.displaySmall?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.8,
      ),
      headlineMedium: baseText.headlineMedium?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.6,
      ),
      headlineSmall: baseText.headlineSmall?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
      ),
      titleLarge: baseText.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
      ),
      titleMedium: baseText.titleMedium?.copyWith(
        fontWeight: FontWeight.w600,
      ),
      labelLarge: baseText.labelLarge?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: 0.1,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: const Color(0xFF0A0A0F),
      textTheme: textTheme,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: colorScheme.surfaceContainerHigh.withValues(alpha: 0.55),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ExpressiveRadii.lg),
        ),
      ),
      sliderTheme: SliderThemeData(
        trackHeight: 6,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
        activeTrackColor: colorScheme.primary,
        inactiveTrackColor: colorScheme.onSurface.withValues(alpha: 0.18),
        thumbColor: colorScheme.primary,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(ExpressiveRadii.xl),
          ),
        ),
      ),
    );
  }
}
