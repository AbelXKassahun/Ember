import 'package:flutter/material.dart';

/// Dark + orange, from the "to become happier" habit app pin.
class C {
  static const bg = Color(0xFF0B0B0C);
  static const card = Color(0xFF1B1B1D);
  static const raised = Color(0xFF262628);
  static const ink = Color(0xFFF4F1EE);
  static const muted = Color(0xFF8D8A88);
  static const faint = Color(0xFF4C4A49);
  static const line = Color(0xFF2B2B2D);
  static const track = Color(0xFF29292B);
  static const hatch = Color(0xFF333335);

  static const orange = Color(0xFFF7782B);
  static const onOrange = Color(0xFF1A0C03);
  static const peach = Color(0xFF3B2416);
  static const peachSoft = Color(0xFF2A1D15);
  static const brown = orange;
  static const chocolate = Color(0xFFC9A27E);
  static const rust = Color(0xFFE2603A);
  static const olive = Color(0xFFB5C94A);
  static const sage = Color(0xFF242A17);
  static const pink = Color(0xFFE88AD3);
  static const pinkSoft = Color(0xFF2C1C29);

  /// Git-style heatmap steps, empty to full. Brighter = more.
  static const heat = [
    Color(0xFF222224),
    Color(0xFF4A2814),
    Color(0xFF8A4318),
    Color(0xFFD9651F),
    Color(0xFFFF9A52),
  ];
}

/// One color pair per habit: strong color + soft tile background.
class HabitColor {
  final Color strong;
  final Color soft;
  const HabitColor(this.strong, this.soft);

  static const all = [
    HabitColor(C.orange, C.peachSoft),
    HabitColor(C.olive, C.sage),
    HabitColor(C.pink, C.pinkSoft),
    HabitColor(C.rust, Color(0xFF2E1A14)),
    HabitColor(C.chocolate, Color(0xFF29221C)),
  ];

  static HabitColor of(int i) => all[i % all.length];
}

class T {
  static const font = 'Urbanist';

  static const h1 = TextStyle(
      fontFamily: font, fontSize: 30, fontWeight: FontWeight.w700, color: C.ink, height: 1.15, letterSpacing: -0.4);
  static const h2 = TextStyle(
      fontFamily: font, fontSize: 22, fontWeight: FontWeight.w700, color: C.ink, height: 1.2, letterSpacing: -0.2);
  static const h3 = TextStyle(fontFamily: font, fontSize: 17, fontWeight: FontWeight.w700, color: C.ink);
  static const body = TextStyle(fontFamily: font, fontSize: 15, fontWeight: FontWeight.w500, color: C.ink);
  static const small = TextStyle(fontFamily: font, fontSize: 12.5, fontWeight: FontWeight.w500, color: C.muted);
  static const tiny = TextStyle(fontFamily: font, fontSize: 11, fontWeight: FontWeight.w600, color: C.muted);
  static const label = TextStyle(fontFamily: font, fontSize: 14, fontWeight: FontWeight.w600, color: C.ink);
  static const button = TextStyle(fontFamily: font, fontSize: 15, fontWeight: FontWeight.w700, color: C.onOrange);

  /// Big light numbers, like "69.5%".
  static const big = TextStyle(
      fontFamily: font, fontSize: 40, fontWeight: FontWeight.w400, color: C.ink, height: 1.05, letterSpacing: -1.2);

  /// Small spaced capitals, like "TODAY SCORE".
  static const caps = TextStyle(
      fontFamily: font, fontSize: 10.5, fontWeight: FontWeight.w700, color: C.muted, letterSpacing: 1.1);
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: T.font,
    scaffoldBackgroundColor: C.bg,
    brightness: Brightness.dark,
    colorScheme: ColorScheme.fromSeed(
      seedColor: C.orange,
      brightness: Brightness.dark,
      primary: C.orange,
      surface: C.bg,
      onSurface: C.ink,
    ),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
  );
  return base.copyWith(
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: C.orange,
      selectionColor: C.peach,
      selectionHandleColor: C.orange,
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
    }),
  );
}

/// Shared motion values so every animation feels like one family.
class M {
  static const fast = Duration(milliseconds: 180);
  static const mid = Duration(milliseconds: 320);
  static const slow = Duration(milliseconds: 600);
  static const curve = Curves.easeOutCubic;
  static const spring = Curves.elasticOut;
}
