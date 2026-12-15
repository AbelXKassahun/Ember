import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/dates.dart';
import '../core/theme.dart';
import 'kit.dart';
import 'panda.dart';

// ======================= Git-style heatmap =======================

/// Weeks as columns, Mon..Sun as rows. Cells pop in column by column.
class Heatmap extends StatefulWidget {
  final int weeks;

  /// 0..4, or -1 for "not due" (drawn as a small dot).
  final int Function(DateTime day) level;
  final List<Color> palette;
  final ValueChanged<DateTime>? onTap;

  const Heatmap({super.key, required this.level, this.weeks = 17, this.palette = C.heat, this.onTap});

  static List<Color> paletteFor(Color strong) => [
        C.heat[0],
        Color.lerp(C.heat[0], strong, .3)!,
        Color.lerp(C.heat[0], strong, .55)!,
        Color.lerp(C.heat[0], strong, .8)!,
        strong,
      ];

  @override
  State<Heatmap> createState() => _HeatmapState();
}

class _HeatmapState extends State<Heatmap> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))
    ..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      const left = 18.0, top = 18.0, gap = 4.0;
      final cell = ((box.maxWidth - left) / widget.weeks) - gap;
      final h = top + 7 * (cell + gap);
      final now = today();
      final firstMonday = addDays(now, -(now.weekday - 1) - (widget.weeks - 1) * 7);
      final levels = <int>[];
      for (var w = 0; w < widget.weeks; w++) {
        for (var d = 0; d < 7; d++) {
          final day = addDays(firstMonday, w * 7 + d);
          levels.add(day.isAfter(now) ? -2 : widget.level(day));
        }
      }
      return GestureDetector(
        onTapUp: widget.onTap == null
            ? null
            : (e) {
                final w = ((e.localPosition.dx - left) / (cell + gap)).floor();
                final d = ((e.localPosition.dy - top) / (cell + gap)).floor();
                if (w < 0 || w >= widget.weeks || d < 0 || d > 6) return;
                final day = addDays(firstMonday, w * 7 + d);
                if (!day.isAfter(now)) widget.onTap!(day);
              },
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, _) => CustomPaint(
            size: Size(box.maxWidth, h),
            painter: _HeatPainter(
              t: _c.value,
              weeks: widget.weeks,
              levels: levels,
              firstMonday: firstMonday,
              cell: cell,
              gap: gap,
              left: left,
              top: top,
              palette: widget.palette,
              todayIndex: (widget.weeks - 1) * 7 + now.weekday - 1,
            ),
          ),
        ),
      );
    });
  }
}

class _HeatPainter extends CustomPainter {
  final double t, cell, gap, left, top;
  final int weeks, todayIndex;
  final List<int> levels;
  final DateTime firstMonday;
  final List<Color> palette;

  _HeatPainter({
    required this.t,
    required this.weeks,
    required this.levels,
    required this.firstMonday,
    required this.cell,
    required this.gap,
    required this.left,
    required this.top,
    required this.palette,
    required this.todayIndex,
  });

  void _text(Canvas c, String s, Offset at) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: T.tiny.copyWith(fontSize: 10)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, at);
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Weekday letters.
    for (final d in [0, 2, 4]) {
      _text(canvas, weekdayLetter[d], Offset(0, top + d * (cell + gap) + cell / 2 - 7));
    }
    // Month labels where a month starts.
    var lastMonth = -1;
    for (var w = 0; w < weeks; w++) {
      final day = addDays(firstMonday, w * 7);
      if (day.month != lastMonth) {
        if (w < weeks - 1 || lastMonth == -1) _text(canvas, monthShort[day.month - 1], Offset(left + w * (cell + gap), 0));
        lastMonth = day.month;
      }
    }
    for (var w = 0; w < weeks; w++) {
      final start = w / weeks * .6;
      final local = ((t - start) / .4).clamp(0.0, 1.0);
      final s = Curves.easeOutBack.transform(local);
      if (s <= 0) continue;
      for (var d = 0; d < 7; d++) {
        final i = w * 7 + d;
        final lv = levels[i];
        if (lv == -2) continue;
        final center = Offset(left + w * (cell + gap) + cell / 2, top + d * (cell + gap) + cell / 2);
        if (lv == -1) {
          canvas.drawCircle(center, 1.6 * s, Paint()..color = C.faint);
          continue;
        }
        final r = Rect.fromCenter(center: center, width: cell * s, height: cell * s);
        canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(cell * .28)), Paint()..color = palette[lv]);
        if (i == todayIndex) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(r.inflate(1.6), Radius.circular(cell * .34)),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.4
              ..color = C.ink,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _HeatPainter o) => o.t != t || o.levels != levels;
}

class HeatLegend extends StatelessWidget {
  final List<Color> palette;
  const HeatLegend({super.key, this.palette = C.heat});

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Text('Less', style: T.tiny),
        const SizedBox(width: 6),
        for (final c in palette)
          Container(
            width: 10,
            height: 10,
            margin: const EdgeInsets.symmetric(horizontal: 1.5),
            decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3)),
          ),
        const SizedBox(width: 6),
        Text('More', style: T.tiny),
      ]);
}

// ======================= Pill bars (from the pin) =======================

class PillBar {
  final String label;
  final String emoji;
  final double value;
  final Color color;
  final VoidCallback? onTap;
  const PillBar(this.label, this.emoji, this.value, this.color, {this.onTap});
}

class PillBars extends StatelessWidget {
  final List<PillBar> bars;
  final double height;
  const PillBars({super.key, required this.bars, this.height = 210});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height + 58,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: bars.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (_, i) {
          final b = bars[i];
          return Pressable(
            onTap: b.onTap,
            child: SizedBox(
              width: 64,
              child: Column(children: [
                SizedBox(
                  height: height,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: b.value),
                    duration: Duration(milliseconds: 900 + i * 120),
                    curve: Curves.easeOutBack,
                    builder: (_, v, _) => CustomPaint(
                      painter: _PillPainter(v.clamp(0, 1.05), b.color),
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text('${(v.clamp(0, 1) * 100).round()}%',
                              style: T.tiny.copyWith(color: v > .12 ? Colors.white : C.ink, fontWeight: FontWeight.w700)),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(b.emoji, style: const TextStyle(fontSize: 16)),
                Text(b.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.tiny.copyWith(color: C.ink)),
              ]),
            ),
          );
        },
      ),
    );
  }
}

class _PillPainter extends CustomPainter {
  final double v;
  final Color color;
  _PillPainter(this.v, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(size.width / 2));
    canvas.drawRRect(r, Paint()..color = const Color(0xFFF1EAE4));
    // Hatch lines like the pin.
    canvas.save();
    canvas.clipRRect(r);
    final hatch = Paint()
      ..color = const Color(0xFFE4DBD3)
      ..strokeWidth = 1.2;
    for (double x = -size.height; x < size.width; x += 7) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), hatch);
    }
    final fh = max(size.width, size.height * v);
    if (v > 0.005) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(0, size.height - fh, size.width, fh), Radius.circular(size.width / 2)),
        Paint()..color = color,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PillPainter o) => o.v != v || o.color != color;
}

// ======================= Big ring (from the Oasis pin) =======================

class Ring extends StatelessWidget {
  final double value;
  final double size;
  final double stroke;
  final Color color;
  final Widget? child;
  const Ring({super.key, required this.value, this.size = 180, this.stroke = 26, this.color = C.orange, this.child});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value),
        duration: const Duration(milliseconds: 1200),
        curve: Curves.easeOutCubic,
        builder: (_, v, child) => CustomPaint(
          size: Size.square(size),
          painter: _RingPainter(v, stroke, color),
          child: SizedBox.square(dimension: size, child: Center(child: child)),
        ),
        child: child,
      );
}

class _RingPainter extends CustomPainter {
  final double v, stroke;
  final Color color;
  _RingPainter(this.v, this.stroke, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(stroke / 2);
    canvas.drawCircle(rect.center, rect.width / 2, Paint()..color = C.card);
    canvas.drawArc(rect, 0, 2 * pi, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = const Color(0xFFF1EAE4));
    if (v > 0) {
      canvas.drawArc(rect, -pi / 2, 2 * pi * v.clamp(0, 1), false, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          startAngle: -pi / 2,
          endAngle: 3 * pi / 2,
          colors: [Color.lerp(color, Colors.white, .35)!, color],
          transform: const GradientRotation(-pi / 2),
        ).createShader(rect));
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter o) => o.v != v;
}

// ======================= Streak flame =======================

/// Flickering flame. Grey and small when the streak is 0.
class Flame extends StatefulWidget {
  final double size;
  final bool lit;
  const Flame({super.key, this.size = 28, this.lit = true});

  @override
  State<Flame> createState() => _FlameState();
}

class _FlameState extends State<Flame> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void initState() {
    super.initState();
    if (widget.lit) _c.repeat();
  }

  @override
  void didUpdateWidget(covariant Flame old) {
    super.didUpdateWidget(old);
    if (widget.lit && !_c.isAnimating) _c.repeat();
    if (!widget.lit) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(size: Size.square(widget.size), painter: _FlamePainter(_c, widget.lit)),
      );
}

class _FlamePainter extends CustomPainter {
  final Animation<double> a;
  final bool lit;
  _FlamePainter(this.a, this.lit) : super(repaint: a);

  Path _drop(Size s, double w, double h, double sway) {
    final cx = s.width / 2, base = s.height * .96;
    final top = base - s.height * h;
    final hw = s.width * w / 2;
    return Path()
      ..moveTo(cx + sway, top)
      ..cubicTo(cx + hw * .5 + sway, top + s.height * h * .3, cx + hw * 1.1, base - s.height * h * .4, cx + hw * .9, base - s.height * h * .18)
      ..cubicTo(cx + hw * .7, base, cx - hw * .7, base, cx - hw * .9, base - s.height * h * .18)
      ..cubicTo(cx - hw * 1.1, base - s.height * h * .4, cx - hw * .3 + sway, top + s.height * h * .4, cx + sway, top)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final p = a.value * 2 * pi;
    if (!lit) {
      canvas.drawPath(_drop(size, .62, .72, 0), Paint()..color = C.faint);
      return;
    }
    final s1 = sin(p) * size.width * .05;
    final s2 = sin(p * 2 + 1) * size.width * .06;
    final flick = 1 + sin(p * 3) * .04;
    canvas.drawPath(_drop(size, .78, .95 * flick, s1), Paint()..color = const Color(0xFFF2602A));
    canvas.drawPath(_drop(size, .56, .68 * flick, s2), Paint()..color = const Color(0xFFF9A23B));
    canvas.drawPath(_drop(size, .3, .36, s2 * .5), Paint()..color = const Color(0xFFFFE3A3));
  }

  @override
  bool shouldRepaint(covariant _FlamePainter o) => o.lit != lit;
}

/// Flame + number, used in habit rows. The number rolls when it changes.
class StreakBadge extends StatelessWidget {
  final int streak;
  final double size;
  const StreakBadge(this.streak, {super.key, this.size = 18});

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Flame(size: size, lit: streak > 0),
        const SizedBox(width: 2),
        RollingNumber(streak, style: T.small.copyWith(color: streak > 0 ? C.orange : C.muted, fontWeight: FontWeight.w800)),
      ]);
}

/// A number that slides up to its new value.
class RollingNumber extends StatelessWidget {
  final int value;
  final TextStyle style;
  final String suffix;
  const RollingNumber(this.value, {super.key, required this.style, this.suffix = ''});

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: M.mid,
        transitionBuilder: (child, a) {
          final inFromBelow = child.key == ValueKey(value);
          return ClipRect(
            child: SlideTransition(
              position: Tween(begin: Offset(0, inFromBelow ? .8 : -.8), end: Offset.zero)
                  .animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)),
              child: FadeTransition(opacity: a, child: child),
            ),
          );
        },
        child: Text('$value$suffix', key: ValueKey(value), style: style),
      );
}

/// Counts up from 0 on first show.
class CountUp extends StatelessWidget {
  final num value;
  final TextStyle style;
  final String suffix;
  final int ms;
  const CountUp(this.value, {super.key, required this.style, this.suffix = '', this.ms = 1000});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.toDouble()),
        duration: Duration(milliseconds: ms),
        curve: Curves.easeOutCubic,
        builder: (_, v, _) => Text('${v.round()}$suffix', style: style),
      );
}

// ======================= Celebration =======================

const _milestones = {3, 7, 14, 21, 30, 50, 75, 100, 150, 200, 250, 300, 365};

bool isMilestone(int streak) => _milestones.contains(streak) || (streak > 365 && streak % 50 == 0);

/// Full screen streak party: confetti, Momo dancing, the flame and the number rolling up.
Future<void> celebrate(BuildContext context, {required int streak, required String title, String? subtitle}) async {
  HapticFeedback.heavyImpact();
  await Navigator.of(context).push(PageRouteBuilder(
    opaque: false,
    barrierDismissible: true,
    transitionDuration: const Duration(milliseconds: 380),
    reverseTransitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (_, _, _) => _Celebration(streak: streak, title: title, subtitle: subtitle),
    transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
  ));
}

class _Celebration extends StatefulWidget {
  final int streak;
  final String title;
  final String? subtitle;
  const _Celebration({required this.streak, required this.title, this.subtitle});

  @override
  State<_Celebration> createState() => _CelebrationState();
}

class _CelebrationState extends State<_Celebration> with TickerProviderStateMixin {
  late final AnimationController _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
    ..forward();
  late final AnimationController _confetti = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))
    ..forward();
  late final List<_Bit> _bits = List.generate(70, (i) => _Bit(Random(i * 31 + widget.streak)));

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 420), () => HapticFeedback.lightImpact());
    Future.delayed(const Duration(milliseconds: 3200), () {
      if (mounted) Navigator.of(context).maybePop();
    });
  }

  @override
  void dispose() {
    _pop.dispose();
    _confetti.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.of(context).maybePop(),
      child: Material(
        color: C.bg.withValues(alpha: .94),
        child: Stack(children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _confetti,
              builder: (_, _) => CustomPaint(painter: _ConfettiPainter(_bits, _confetti.value)),
            ),
          ),
          Center(
            child: AnimatedBuilder(
              animation: _pop,
              builder: (_, _) {
                final s = Curves.elasticOut.transform(_pop.value);
                final f = Curves.easeOut.transform((_pop.value * 1.6).clamp(0, 1));
                return Column(mainAxisSize: MainAxisSize.min, children: [
                  Transform.scale(scale: s, child: const Panda(size: 170, mood: Mood.celebrate)),
                  const SizedBox(height: 8),
                  Transform.scale(
                    scale: s,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Flame(size: 56),
                      const SizedBox(width: 6),
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: max(0, widget.streak - 1).toDouble(), end: widget.streak.toDouble()),
                        duration: const Duration(milliseconds: 700),
                        curve: Curves.easeOutBack,
                        builder: (_, v, _) => Text('${v.round()}',
                            style: T.h1.copyWith(fontSize: 64, color: C.orange, fontWeight: FontWeight.w800, height: 1)),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 14),
                  Opacity(opacity: f, child: Text(widget.title, style: T.h2, textAlign: TextAlign.center)),
                  if (widget.subtitle != null) ...[
                    const SizedBox(height: 6),
                    Opacity(opacity: f, child: Text(widget.subtitle!, style: T.small, textAlign: TextAlign.center)),
                  ],
                ]);
              },
            ),
          ),
        ]),
      ),
    );
  }
}

class _Bit {
  final double x, vx, vy, spin, size, delay;
  final Color color;
  final bool round;
  _Bit(Random r)
      : x = r.nextDouble(),
        vx = (r.nextDouble() - .5) * .5,
        vy = .6 + r.nextDouble() * .9,
        spin = (r.nextDouble() - .5) * 14,
        size = 5 + r.nextDouble() * 6,
        delay = r.nextDouble() * .25,
        color = [C.orange, C.olive, C.pink, C.rust, const Color(0xFFF9A23B)][r.nextInt(5)],
        round = r.nextBool();
}

class _ConfettiPainter extends CustomPainter {
  final List<_Bit> bits;
  final double t;
  _ConfettiPainter(this.bits, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    for (final b in bits) {
      final lt = ((t - b.delay) / (1 - b.delay)).clamp(0.0, 1.0);
      if (lt <= 0) continue;
      final x = size.width * (b.x + b.vx * lt + sin(lt * 9 + b.x * 10) * .02);
      final y = -20 + size.height * (b.vy * lt + .35 * lt * lt);
      final paint = Paint()..color = b.color.withValues(alpha: (1 - lt * lt));
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(b.spin * lt);
      if (b.round) {
        canvas.drawCircle(Offset.zero, b.size / 2, paint);
      } else {
        canvas.drawRRect(
            RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: b.size, height: b.size * .5),
                const Radius.circular(1.5)),
            paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter o) => o.t != t;
}
