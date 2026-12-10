import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// Sharm GO — "Red Sea Pop" design tokens (mirrors Website/design-system/tokens.css).
class SG {
  SG._();

  // ---- Colors ----
  static const purple = Color(0xFF823A96);
  static const purpleSoft = Color(0xFFF3EAF6);
  static const teal = Color(0xFF00AEBB);
  static const tealDark = Color(0xFF00727C);
  static const tealSoft = Color(0xFFE3F6F8);
  static const blue = Color(0xFF00338D);
  static const blueSoft = Color(0xFFE8EEF8);
  static const navy = Color(0xFF0E1A44);
  static const navy2 = Color(0xFF16224F);
  static const surface = Color(0xFFF4F6FB);
  static const line = Color(0xFFE4E8F2);
  static const line2 = Color(0xFFEEF1F7);
  static const text2 = Color(0xFF2E3A63);
  static const muted = Color(0xFF4A5478);
  static const onDark = Color(0xFFC9D2EC);
  static const danger = Color(0xFFB42318);
  static const dangerSoft = Color(0xFFFDECEA);
  static const warning = Color(0xFF9A4A12);
  static const warningSoft = Color(0xFFFFF1E4);
  static const white = Colors.white;

  // ---- Radii ----
  static const rPill = 999.0;
  static const rSm = 12.0;
  static const rMd = 18.0;
  static const rLg = 24.0;
  static const rXl = 28.0;

  /// The "play-button" motif: one oversized corner. In RTL it sits bottom-left.
  static BorderRadius signature([double r = 28, double big = 110]) =>
      BorderRadius.only(
        topLeft: Radius.circular(r),
        topRight: Radius.circular(r),
        bottomRight: Radius.circular(r),
        bottomLeft: Radius.circular(big),
      );

  static const cardShadow = [
    BoxShadow(color: Color(0x290E1A44), blurRadius: 40, offset: Offset(0, 18), spreadRadius: -24),
  ];
  static const searchShadow = [
    BoxShadow(color: Color(0x3D0E1A44), blurRadius: 50, offset: Offset(0, 24), spreadRadius: -26),
  ];

  // ---- Typography ----
  /// Headings, prices, stickers.
  static TextStyle display(double size, {FontWeight weight = FontWeight.w900, Color color = navy, double? height}) =>
      GoogleFonts.alexandria(fontSize: size, fontWeight: weight, color: color, height: height ?? 1.3);

  /// Body text.
  static TextStyle body(double size, {FontWeight weight = FontWeight.w400, Color color = navy, double? height}) =>
      GoogleFonts.ibmPlexSansArabic(fontSize: size, fontWeight: weight, color: color, height: height ?? 1.55);

  static TextStyle get screenTitle => display(28);
  static TextStyle get sectionTitle => display(22);
  static TextStyle get cardTitle => display(16, weight: FontWeight.w800);
  static TextStyle get meta => body(12, color: muted);

  static ThemeData theme() {
    final base = ThemeData(useMaterial3: true, brightness: Brightness.light);
    final textTheme = GoogleFonts.ibmPlexSansArabicTextTheme(base.textTheme).apply(bodyColor: navy, displayColor: navy);
    return base.copyWith(
      scaffoldBackgroundColor: Colors.white,
      primaryColor: purple,
      colorScheme: const ColorScheme.light(
        primary: purple,
        onPrimary: Colors.white,
        secondary: teal,
        onSecondary: navy,
        surface: Colors.white,
        onSurface: navy,
        error: danger,
      ),
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        foregroundColor: navy,
        titleTextStyle: display(18),
        systemOverlayStyle: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
      ),
      dividerTheme: const DividerThemeData(color: line, thickness: 1, space: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        hintStyle: body(15, color: muted),
        labelStyle: body(13, color: muted, weight: FontWeight.w600),
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(rMd), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(rMd), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(rMd), borderSide: const BorderSide(color: purple, width: 1.5)),
        errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(rMd), borderSide: const BorderSide(color: danger)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: purple,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(64, 54),
          shape: const StadiumBorder(),
          textStyle: body(16, weight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: blue, textStyle: body(14, weight: FontWeight.w700)),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: navy,
        contentTextStyle: body(14, color: Colors.white, weight: FontWeight.w600),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: purple,
        headerForegroundColor: Colors.white,
        rangeSelectionBackgroundColor: purpleSoft,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: purple),
    );
  }
}

/// Gradient "moods" used as image placeholders (tokens.css `.sg-img--*`).
enum SgMood { sea, lagoon, desert, dawn, night, party, fire, sunset, sand, room, warm, stone, studio, map }

extension SgMoodGradient on SgMood {
  Gradient get gradient {
    switch (this) {
      case SgMood.sea:
        return const RadialGradient(
          center: Alignment(0.5, -1), radius: 1.3,
          colors: [Color(0xFF5FE0E6), Color(0xFF12A7B5), Color(0xFF0B5E8C), Color(0xFF0E1A44)],
          stops: [0, .3, .7, 1],
        );
      case SgMood.lagoon:
        return const LinearGradient(
          begin: Alignment.topCenter, end: Alignment.bottomCenter,
          colors: [Color(0xFFBFEFF2), Color(0xFF5FD3DB), Color(0xFF0FA0B0), Color(0xFF0B5E8C)],
          stops: [0, .4, .75, 1],
        );
      case SgMood.desert:
        return const LinearGradient(
          begin: Alignment.topCenter, end: Alignment.bottomCenter,
          colors: [Color(0xFFFFD08A), Color(0xFFF09A5B), Color(0xFFC2566A), Color(0xFF5B2A6E)],
          stops: [0, .38, .72, 1],
        );
      case SgMood.dawn:
        return const LinearGradient(
          begin: Alignment.topCenter, end: Alignment.bottomCenter,
          colors: [Color(0xFF2B1D63), Color(0xFF8C4A8A), Color(0xFFF09A5B), Color(0xFFFFD08A)],
          stops: [0, .4, .8, 1],
        );
      case SgMood.night:
        return const RadialGradient(
          center: Alignment(-0.4, -0.8), radius: 1.1,
          colors: [Color(0xFF6A3D9A), Color(0xFF2B1D63), Color(0xFF0E1A44)],
          stops: [0, .45, 1],
        );
      case SgMood.party:
        return const RadialGradient(
          center: Alignment(0.4, -0.6), radius: 1,
          colors: [Color(0xFF00AEBB), Color(0xFF2B1D63), Color(0xFF120B33)],
          stops: [0, .55, 1],
        );
      case SgMood.fire:
        return const RadialGradient(
          center: Alignment(0, 0.6), radius: 1,
          colors: [Color(0xFFF09A5B), Color(0xFF8C3B5E), Color(0xFF1A1240)],
          stops: [0, .45, 1],
        );
      case SgMood.sunset:
        return const LinearGradient(
          begin: Alignment.topCenter, end: Alignment.bottomCenter,
          colors: [Color(0xFFFFD08A), Color(0xFFF09A5B), Color(0xFF2B7FA3)],
          stops: [0, .38, 1],
        );
      case SgMood.sand:
        return const LinearGradient(
          begin: Alignment.topCenter, end: Alignment.bottomCenter,
          colors: [Color(0xFF9BE3EA), Color(0xFFCDEFEF), Color(0xFFF3E2C4), Color(0xFFE8CFA6)],
          stops: [0, .45, .6, 1],
        );
      case SgMood.room:
        return const LinearGradient(
          begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [Color(0xFFF7EFE4), Color(0xFFE8D8C3), Color(0xFFBFD9DE)],
        );
      case SgMood.warm:
        return const LinearGradient(
          begin: Alignment(-0.3, -1), end: Alignment(0.3, 1),
          colors: [Color(0xFFFFE7C7), Color(0xFFF5C8A0), Color(0xFFD99A86)],
          stops: [0, .45, 1],
        );
      case SgMood.stone:
        return const LinearGradient(
          begin: Alignment(-0.3, -1), end: Alignment(0.3, 1),
          colors: [Color(0xFFF3DDB8), Color(0xFFD9AE7C), Color(0xFF9C6A4A)],
          stops: [0, .45, 1],
        );
      case SgMood.studio:
        return const RadialGradient(
          colors: [Color(0xFFFFFFFF), Color(0xFFE9EEF7), Color(0xFFD5DDEC)],
          stops: [0, .6, 1],
        );
      case SgMood.map:
        return const LinearGradient(colors: [SG.tealSoft, SG.tealSoft]);
    }
  }

  /// Mood that fits a service type, so placeholders look intentional.
  static SgMood forType(String? type, [int seed = 0]) {
    switch (type) {
      case 'hotel':
        return seed.isEven ? SgMood.sea : SgMood.room;
      case 'space':
        return SgMood.room;
      case 'boat':
        return seed.isEven ? SgMood.lagoon : SgMood.sea;
      case 'event':
        return seed.isEven ? SgMood.fire : SgMood.party;
      case 'museum':
        return SgMood.stone;
      case 'car':
        return SgMood.sunset;
      case 'flight':
        return SgMood.dawn;
      case 'visa':
        return SgMood.studio;
      case 'product':
        return SgMood.studio;
      default:
        const rot = [SgMood.sea, SgMood.desert, SgMood.lagoon, SgMood.dawn];
        return rot[seed.abs() % rot.length];
    }
  }
}
