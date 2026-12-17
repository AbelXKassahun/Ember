import 'package:flutter/material.dart';

import '../core/theme.dart';

/// The app's mark: a small 4×4 commit grid that gets brighter toward one corner.
/// [t] runs 0..1; the squares pop in corner to corner as it grows.
class AppMark extends StatelessWidget {
  final double size;
  final double t;
  const AppMark({super.key, this.size = 120, this.t = 1});

  /// Heat level (1..4) of each square, top-left to bottom-right.
  static const levels = [
    [1, 1, 2, 3],
    [1, 2, 3, 4],
    [2, 3, 4, 4],
    [3, 4, 4, 4],
  ];

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _MarkPainter(t));
}

/// Plays [AppMark] once when it first shows.
class AnimatedAppMark extends StatelessWidget {
  final double size;
  const AnimatedAppMark({super.key, this.size = 120});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 900),
        builder: (_, t, _) => AppMark(size: size, t: t),
      );
}

class _MarkPainter extends CustomPainter {
  final double t;
  _MarkPainter(this.t);

  @override
  void paint(Canvas canvas, Size s) {
    const n = 4;
    final gap = s.width * .06;
    final cell = (s.width - gap * (n - 1)) / n;
    final p = Paint();
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        // Diagonal wave: square (r, c) starts when t passes (r + c) / 10.
        final k = Curves.easeOutBack.transform(((t * 1.6 - (r + c) / 10) / .7).clamp(0.0, 1.0));
        if (k <= 0) continue;
        final center = Offset(c * (cell + gap) + cell / 2, r * (cell + gap) + cell / 2);
        final side = cell * k;
        p.color = C.heat[AppMark.levels[r][c]];
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: center, width: side, height: side), Radius.circular(side * .26)),
          p,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _MarkPainter o) => o.t != t;
}
