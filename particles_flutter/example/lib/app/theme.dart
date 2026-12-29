import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Design tokens of the playground: a near-black ground, translucent
/// panels, one violet-to-amber accent and three typefaces.
abstract final class Pg {
  // Ground and surfaces.
  static const bg = Color(0xFF07080D);
  static const surface = Color(0x0DFFFFFF);
  static const surfaceRaised = Color(0x14FFFFFF);
  static const surfaceActive = Color(0x1FFFFFFF);
  static const border = Color(0x17FFFFFF);
  static const borderStrong = Color(0x33FFFFFF);

  /// Ground for chips and buttons that sit on top of a running effect.
  static const scrim = Color(0xEB0A0B11);

  /// Ground for wells inside a panel (code, inputs).
  static const well = Color(0x59000000);

  // Type.
  static const text = Color(0xFFF3F4F8);
  static const textMuted = Color(0xFFA3A8BA);
  static const textFaint = Color(0xFF6E7388);

  // Accent.
  static const violet = Color(0xFF8B5CF6);
  static const pink = Color(0xFFEC4899);
  static const amber = Color(0xFFF59E0B);

  /// The accent as a single color, for small marks: slider, switch, focus.
  static const accent = Color(0xFFA78BFA);

  static const accentGradient = LinearGradient(
    colors: [violet, pink, amber],
    stops: [0, 0.58, 1],
  );

  // Code.
  static const codeText = Color(0xFFD9DCE8);
  static const codeKeyword = Color(0xFFB69CFF);
  static const codeType = Color(0xFFF3A5D4);
  static const codeNumber = Color(0xFFF6C56F);
  static const codeString = Color(0xFF9FE3C3);
  static const codeComment = Color(0xFF6E7388);

  // Shape and motion.
  static const radius = 16.0;
  static const radiusSmall = 10.0;
  static const gap = 12.0;
  static const fast = Duration(milliseconds: 160);
  static const medium = Duration(milliseconds: 220);

  /// Layouts switch from stacked to side panels at this width.
  static const wideBreakpoint = 900.0;

  /// Headings: Space Grotesk.
  static TextStyle display({
    double size = 22,
    FontWeight weight = FontWeight.w600,
    Color color = text,
    double? height,
  }) =>
      GoogleFonts.spaceGrotesk(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: height,
        letterSpacing: -0.02 * size,
      );

  /// Interface text: Inter.
  static TextStyle ui({
    double size = 13,
    FontWeight weight = FontWeight.w400,
    Color color = text,
    double? height,
    double? letterSpacing,
  }) =>
      GoogleFonts.inter(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
      );

  /// Code and numbers: JetBrains Mono.
  static TextStyle mono({
    double size = 12.5,
    FontWeight weight = FontWeight.w400,
    Color color = codeText,
    double? height,
  }) =>
      GoogleFonts.jetBrainsMono(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: height,
      );

  /// Small capitals above a group of controls.
  static TextStyle overline({Color color = textFaint}) => ui(
        size: 10.5,
        weight: FontWeight.w600,
        color: color,
        letterSpacing: 1.1,
      );

  static ThemeData theme() {
    final base = ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      scaffoldBackgroundColor: bg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: violet,
        brightness: Brightness.dark,
        surface: bg,
      ),
    );
    return base.copyWith(
      textTheme: GoogleFonts.interTextTheme(base.textTheme),
      splashFactory: NoSplash.splashFactory,
      hoverColor: const Color(0x0DFFFFFF),
      highlightColor: const Color(0x0AFFFFFF),
      sliderTheme: SliderThemeData(
        trackHeight: 3,
        activeTrackColor: accent,
        inactiveTrackColor: const Color(0x1FFFFFFF),
        thumbColor: Colors.white,
        overlayColor: accent.withValues(alpha: 0.16),
        thumbShape: const RoundSliderThumbShape(
          enabledThumbRadius: 7,
          elevation: 0,
          pressedElevation: 0,
        ),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
        trackShape: const RoundedRectSliderTrackShape(),
        padding: const EdgeInsets.symmetric(horizontal: 7),
      ),
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 400),
        decoration: BoxDecoration(
          color: const Color(0xFF1B1D27),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: border),
        ),
        textStyle: ui(size: 12),
      ),
      scrollbarTheme: const ScrollbarThemeData(
        thickness: WidgetStatePropertyAll(4),
        radius: Radius.circular(4),
        thumbColor: WidgetStatePropertyAll(Color(0x33FFFFFF)),
      ),
    );
  }
}
