import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

/// Momo, the red panda. Drawn in code so it can blink, wave and dance.
enum Mood { happy, wave, celebrate, sleepy, sad }

class Panda extends StatefulWidget {
  final double size;
  final Mood mood;

  /// true: head, body, arms and tail. false: head only (for avatars).
  final bool body;
  final bool animate;

  const Panda({super.key, this.size = 120, this.mood = Mood.happy, this.body = true, this.animate = true});

  @override
  State<Panda> createState() => _PandaState();
}

class _PandaState extends State<Panda> with TickerProviderStateMixin {
  late final AnimationController _loop =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));
  late final AnimationController _blink =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 90));
  final _rnd = Random();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.animate) {
      _loop.repeat();
      _nextBlink();
    }
  }

  void _nextBlink() {
    _timer = Timer(Duration(milliseconds: 1600 + _rnd.nextInt(3400)), () async {
      if (!mounted) return;
      await _blink.forward();
      if (!mounted) return;
      await _blink.reverse();
      if (mounted) _nextBlink();
    });
  }

  @override
  void didUpdateWidget(covariant Panda old) {
    super.didUpdateWidget(old);
    if (widget.animate && !_loop.isAnimating) {
      _loop.repeat();
      _nextBlink();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _loop.dispose();
    _blink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.square(widget.size),
        painter: _PandaPainter(_loop, _blink, widget.mood, widget.body),
      ),
    );
  }
}

class _P {
  static const fur = Color(0xFFD2602A);
  static const furLight = Color(0xFFE48A4E);
  static const furDark = Color(0xFFA8431A);
  static const white = Color(0xFFFFF6EE);
  static const dark = Color(0xFF3D1A10);
  static const limb = Color(0xFF4E2214);
  static const tear = Color(0xFF8E3414);
  static const ring = Color(0xFFF3B07A);
  static const earIn = Color(0xFF6B2A12);
  static const blush = Color(0x66F59AA0);
  static const tongue = Color(0xFFF07C86);
}

class _PandaPainter extends CustomPainter {
  final Animation<double> loop, blink;
  final Mood mood;
  final bool body;

  _PandaPainter(this.loop, this.blink, this.mood, this.body) : super(repaint: Listenable.merge([loop, blink]));

  Paint _fill(Color c) => Paint()
    ..color = c
    ..isAntiAlias = true;

  Paint _stroke(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  @override
  void paint(Canvas canvas, Size size) {
    final p = loop.value * 2 * pi;
    canvas.save();
    canvas.scale(size.width / 200);

    if (!body) {
      // Head only: zoom so the head fills the box.
      canvas.translate(100, 104);
      canvas.scale(1.1);
      canvas.translate(-100, -88);
    } else {
      // Fit ears-to-feet (y 14..204) inside the box.
      canvas.translate(100, 6);
      canvas.scale(.92);
      canvas.translate(-100, -14);
    }

    final speed = mood == Mood.sleepy ? 0.5 : 1.0;
    final bounce = mood == Mood.celebrate ? -(sin(p * 2).abs()) * 10 : 0.0;
    canvas.translate(0, bounce);

    if (body) _body(canvas, p);

    // Head with a little bob and tilt.
    canvas.save();
    final bob = sin(p * speed) * (mood == Mood.sleepy ? 2.5 : 1.5);
    canvas.translate(0, bob);
    canvas.translate(100, 140);
    canvas.rotate(mood == Mood.sleepy ? 0.06 + sin(p * 0.5) * 0.03 : sin(p) * 0.03);
    canvas.translate(-100, -140);
    _head(canvas, p);
    canvas.restore();

    if (mood == Mood.sleepy) _zzz(canvas, p);
    canvas.restore();
  }

  // ---------------- body ----------------

  void _body(Canvas c, double p) {
    // Tail behind, swaying.
    final sway = sin(p) * 7;
    const a = Offset(146, 186);
    final ctrl = Offset(206 + sway * .3, 176);
    final end = Offset(188 + sway, 118);
    const rings = 7;
    for (var i = 0; i <= 26; i++) {
      final t = i / 26;
      final pt = _quad(a, ctrl, end, t);
      final r = 19 - t * 5;
      final band = (t * rings).floor();
      final col = t > .93 ? _P.limb : (band.isEven ? _P.fur : _P.ring);
      c.drawCircle(pt, r, _fill(col));
    }

    // Torso, breathing.
    final breathe = 1 + sin(p) * 0.012;
    c.save();
    c.translate(100, 220);
    c.scale(1, breathe);
    c.translate(-100, -220);
    // Feet, then a round sitting body, so Momo looks whole at any size.
    c.drawOval(Rect.fromCenter(center: const Offset(74, 196), width: 32, height: 15), _fill(_P.limb));
    c.drawOval(Rect.fromCenter(center: const Offset(126, 196), width: 32, height: 15), _fill(_P.limb));
    c.drawOval(Rect.fromCenter(center: const Offset(100, 168), width: 122, height: 64), _fill(_P.fur));
    c.drawOval(Rect.fromCenter(center: const Offset(100, 176), width: 66, height: 42), _fill(_P.limb));
    c.restore();

    // Arms.
    final arm = _stroke(_P.limb, 22);
    double left, right;
    switch (mood) {
      case Mood.wave:
        left = pi / 2 + 0.12;
        right = -1.15 + sin(p * 3) * 0.38;
      case Mood.celebrate:
        // Arms out wide, "ta-da".
        left = -pi + 0.3 + sin(p * 2) * 0.22;
        right = -0.3 - sin(p * 2) * 0.22;
      case Mood.sad:
        left = pi / 2 + 0.05;
        right = pi / 2 - 0.05;
      default:
        left = pi / 2 + 0.18;
        right = pi / 2 - 0.18;
    }
    const ls = Offset(60, 150), rs = Offset(140, 150);
    final len = mood == Mood.celebrate ? 46.0 : 32.0;
    final lp = ls + Offset(cos(left), sin(left)) * len;
    final rp = rs + Offset(cos(right), sin(right)) * len;
    c.drawLine(ls, lp, arm);
    c.drawLine(rs, rp, arm);
    // Little paw pads.
    c.drawCircle(lp, 4, _fill(const Color(0xFF6E3524)));
    c.drawCircle(rp, 4, _fill(const Color(0xFF6E3524)));
  }

  Offset _quad(Offset a, Offset b, Offset c, double t) {
    final u = 1 - t;
    return a * (u * u) + b * (2 * u * t) + c * (t * t);
  }

  // ---------------- head ----------------

  void _head(Canvas c, double p) {
    final earDroop = mood == Mood.sad ? 0.3 : (mood == Mood.sleepy ? 0.15 : 0.0);
    final twitch = blink.value * 0.08;

    _mirror(c, (c, right) => _ear(c, earDroop + (right ? 0 : twitch)));

    // Head.
    c.drawOval(Rect.fromCenter(center: const Offset(100, 92), width: 152, height: 118), _fill(_P.fur));
    c.drawOval(Rect.fromCenter(center: const Offset(100, 58), width: 70, height: 30), _fill(_P.furLight.withValues(alpha: .55)));

    _mirror(c, (c, _) {
      // Cheek fluff.
      c.drawOval(Rect.fromCenter(center: const Offset(44, 118), width: 46, height: 36), _fill(_P.white));
      final tuft = Path()
        ..moveTo(28, 108)
        ..lineTo(12, 124)
        ..lineTo(32, 133)
        ..close();
      c.drawPath(tuft, _fill(_P.white));
      // Tear mark.
      final tear = Path()
        ..moveTo(76, 100)
        ..quadraticBezierTo(72, 118, 58, 134);
      c.drawPath(tear, _stroke(_P.tear, 11));
      // Brow spot.
      c.drawOval(Rect.fromCenter(center: const Offset(73, 70), width: 22, height: 13), _fill(_P.white));
    });

    // Muzzle.
    c.drawOval(Rect.fromCenter(center: const Offset(100, 121), width: 66, height: 46), _fill(_P.white));

    _mirror(c, (c, _) {
      c.drawOval(Rect.fromCenter(center: const Offset(62, 112), width: 16, height: 9), _fill(_P.blush));
      _eye(c);
    });

    // Nose.
    c.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(100, 109), width: 19, height: 12), const Radius.circular(6)),
        _fill(_P.dark));
    c.drawOval(Rect.fromCenter(center: const Offset(97, 106.5), width: 5, height: 2.6), _fill(Colors.white.withValues(alpha: .6)));

    _mouth(c);
  }

  void _ear(Canvas c, double droop) {
    c.save();
    c.translate(62, 52);
    c.rotate(-droop);
    c.translate(-62, -52);
    Path tri(Offset a, Offset t, Offset b) => Path()
      ..moveTo(a.dx, a.dy)
      ..cubicTo(a.dx - 4, a.dy - 26, t.dx - 8, t.dy + 2, t.dx, t.dy)
      ..cubicTo(t.dx + 10, t.dy - 1, b.dx - 2, b.dy - 12, b.dx, b.dy)
      ..close();
    c.drawPath(tri(const Offset(36, 76), const Offset(38, 20), const Offset(88, 44)), _fill(_P.furDark));
    c.drawPath(tri(const Offset(46, 68), const Offset(45, 32), const Offset(78, 48)), _fill(_P.white));
    c.drawPath(tri(const Offset(52, 64), const Offset(51, 41), const Offset(70, 51)), _fill(_P.earIn));
    c.restore();
  }

  void _eye(Canvas c) {
    const ctr = Offset(77, 93);
    switch (mood) {
      case Mood.celebrate:
        c.drawPath(
            Path()
              ..moveTo(69, 96)
              ..quadraticBezierTo(77, 84, 85, 96),
            _stroke(_P.dark, 4));
        return;
      case Mood.sleepy:
        c.drawPath(
            Path()
              ..moveTo(69, 93)
              ..quadraticBezierTo(77, 99, 85, 93),
            _stroke(_P.dark, 3.4));
        return;
      default:
    }
    final h = 17 * (1 - blink.value * 0.9);
    if (h < 4) {
      c.drawLine(const Offset(70, 94), const Offset(84, 94), _stroke(_P.dark, 3));
      return;
    }
    c.drawOval(Rect.fromCenter(center: ctr, width: 14, height: h), _fill(_P.dark));
    if (h > 10) {
      c.drawCircle(ctr + const Offset(-2.5, -4), 3.3, _fill(Colors.white));
      c.drawCircle(ctr + const Offset(2.4, 3.5), 1.4, _fill(Colors.white.withValues(alpha: .8)));
    }
    if (mood == Mood.sad) {
      // Worried brow.
      c.drawLine(const Offset(66, 78), const Offset(82, 74), _stroke(_P.tear, 3));
    }
  }

  void _mouth(Canvas c) {
    final s = _stroke(_P.dark, 2.6);
    switch (mood) {
      case Mood.celebrate:
        final open = Path()
          ..moveTo(90, 118)
          ..quadraticBezierTo(100, 138, 110, 118)
          ..close();
        c.drawPath(open, _fill(_P.dark));
        c.drawOval(Rect.fromCenter(center: const Offset(100, 127.5), width: 10, height: 6), _fill(_P.tongue));
      case Mood.sad:
        c.drawLine(const Offset(100, 115), const Offset(100, 119), s);
        c.drawPath(
            Path()
              ..moveTo(92, 126)
              ..quadraticBezierTo(100, 119, 108, 126),
            s);
      case Mood.sleepy:
        c.drawLine(const Offset(100, 115), const Offset(100, 119), s);
        c.drawOval(Rect.fromCenter(center: const Offset(100, 123), width: 6, height: 5), _fill(_P.dark));
      default:
        c.drawLine(const Offset(100, 115), const Offset(100, 119), s);
        c.drawPath(
            Path()
              ..moveTo(100, 119)
              ..quadraticBezierTo(97, 126, 91, 122)
              ..moveTo(100, 119)
              ..quadraticBezierTo(103, 126, 109, 122),
            s);
    }
  }

  void _zzz(Canvas c, double p) {
    for (var i = 0; i < 3; i++) {
      final t = ((loop.value + i / 3) % 1);
      final tp = TextPainter(
        text: TextSpan(
          text: 'z',
          style: TextStyle(
            fontFamily: 'Urbanist',
            fontWeight: FontWeight.w800,
            fontSize: 12 + t * 10,
            color: const Color(0xFF9A918B).withValues(alpha: (1 - t)),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(c, Offset(156 + t * 18 + sin(t * 6) * 4, 56 - t * 36));
    }
  }

  /// Draws [f] on the left, then mirrored on the right.
  void _mirror(Canvas c, void Function(Canvas c, bool right) f) {
    f(c, false);
    c.save();
    c.translate(200, 0);
    c.scale(-1, 1);
    f(c, true);
    c.restore();
  }

  @override
  bool shouldRepaint(covariant _PandaPainter old) => old.mood != mood || old.body != body;
}
