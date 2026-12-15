import 'package:flutter/material.dart';

/// Colors taken from the "Build Better Days" habit tracker pin.
class C {
  static const bg = Color(0xFFF6F1EC);
  static const card = Color(0xFFFFFFFF);
  static const ink = Color(0xFF2B2420);
  static const muted = Color(0xFF9A918B);
  static const faint = Color(0xFFC9C0B9);
  static const line = Color(0xFFEDE5DE);

  static const orange = Color(0xFFF47A20);
  static const peach = Color(0xFFFFD8BE);
  static const peachSoft = Color(0xFFFCE8DA);
  static const brown = Color(0xFF5B2A0F);
  static const chocolate = Color(0xFF4A2C25);
  static const rust = Color(0xFF9C4211);
  static const olive = Color(0xFF8FA229);
  static const sage = Color(0xFFE6EDCB);
  static const pink = Color(0xFFE486CF);
  static const pinkSoft = Color(0xFFF9DDF1);

  /// Git-style heatmap steps, empty to full.
  static const heat = [
    Color(0xFFEFE7E0),
    Color(0xFFFCD3B5),
    Color(0xFFF9A86A),
    Color(0xFFF47A20),
    Color(0xFFB84E0E),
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
    HabitColor(C.rust, Color(0xFFF5DDCD)),
    HabitColor(C.chocolate, Color(0xFFE9DFDB)),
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
  static const button = TextStyle(fontFamily: font, fontSize: 15, fontWeight: FontWeight.w700, color: Colors.white);
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: T.font,
    scaffoldBackgroundColor: C.bg,
    colorScheme: ColorScheme.fromSeed(
      seedColor: C.orange,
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
