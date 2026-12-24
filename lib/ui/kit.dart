import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/dates.dart';
import '../core/theme.dart';

/// Shrinks a bit while pressed, springs back on release. Used on almost every tap target.
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  final bool haptic;

  const Pressable({super.key, required this.child, this.onTap, this.onLongPress, this.scale = .95, this.haptic = true});

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 110),
    reverseDuration: const Duration(milliseconds: 420),
  );

  late final _curve = CurvedAnimation(parent: _c, curve: Curves.easeOut, reverseCurve: Curves.elasticIn);

  @override
  void dispose() {
    _curve.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: widget.onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
      child: _tap(),
    );
  }

  Widget _tap() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _c.forward(),
      onTapUp: (_) => _c.reverse(),
      onTapCancel: () => _c.reverse(),
      onTap: widget.onTap == null
          ? null
          : () {
              if (widget.haptic) HapticFeedback.selectionClick();
              widget.onTap!();
            },
      onLongPress: widget.onLongPress == null
          ? null
          : () {
              HapticFeedback.mediumImpact();
              _c.reverse();
              widget.onLongPress!();
            },
      child: ScaleTransition(
        scale: Tween(begin: 1.0, end: widget.scale).animate(_curve),
        child: widget.child,
      ),
    );
  }
}

class PrimaryButton extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;
  final Color color;
  final IconData? icon;
  const PrimaryButton(this.text, {super.key, this.onTap, this.color = C.orange, this.icon});

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: M.mid,
        height: 54,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: enabled ? color : C.faint,
          borderRadius: BorderRadius.circular(28),
          boxShadow: enabled
              ? [BoxShadow(color: color.withValues(alpha: .28), blurRadius: 18, offset: const Offset(0, 8))]
              : null,
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, color: C.onOrange, size: 20), const SizedBox(width: 8)],
          Text(text, style: T.button),
        ]),
      ),
    );
  }
}

class RoundIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final Color bg;
  final Color fg;
  final double size;
  const RoundIconButton(this.icon, {super.key, required this.onTap, this.bg = C.card, this.fg = C.ink, this.size = 44});

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        scale: .88,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
          child: Icon(icon, color: fg, size: size * .45),
        ),
      );
}

/// Pastel rounded square with an emoji, like the pin's routine icons.
class EmojiTile extends StatelessWidget {
  final String emoji;
  final Color bg;
  final double size;
  const EmojiTile(this.emoji, {super.key, required this.bg, this.size = 42});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(size * .3)),
        child: Text(emoji, style: TextStyle(fontSize: size * .48, height: 1.1)),
      );
}

/// Round check that fills with orange and draws its tick, with a small burst.
class CheckCircle extends StatefulWidget {
  final bool checked;
  final Color color;
  final double size;
  const CheckCircle({super.key, required this.checked, this.color = C.orange, this.size = 22});

  @override
  State<CheckCircle> createState() => _CheckCircleState();
}

class _CheckCircleState extends State<CheckCircle> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 520), value: widget.checked ? 1 : 0);

  @override
  void didUpdateWidget(covariant CheckCircle old) {
    super.didUpdateWidget(old);
    if (widget.checked != old.checked) {
      if (widget.checked) {
        _c.forward(from: 0);
      } else {
        _c.animateBack(0, duration: const Duration(milliseconds: 200));
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, _) => CustomPaint(
          size: Size.square(widget.size + 16),
          painter: _CheckPainter(_c.value, widget.color, widget.size),
        ),
      );
}

class _CheckPainter extends CustomPainter {
  final double t;
  final Color color;
  final double d;
  _CheckPainter(this.t, this.color, this.d);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = d / 2;
    // Burst dots.
    if (t > 0.15 && t < 1) {
      final bt = ((t - .15) / .85).clamp(0.0, 1.0);
      final paint = Paint()..color = color.withValues(alpha: (1 - bt));
      for (var i = 0; i < 8; i++) {
        final a = i * pi / 4;
        canvas.drawCircle(c + Offset(cos(a), sin(a)) * (r + 2 + bt * 7), 1.6 * (1 - bt) + .4, paint);
      }
    }
    final fill = Curves.easeOutBack.transform((t / .45).clamp(0, 1));
    canvas.drawCircle(c, r - 1, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = Color.lerp(C.faint, color, t.clamp(0, 1))!);
    if (fill > 0) canvas.drawCircle(c, (r - 1) * fill.clamp(0, 1.2), Paint()..color = color);
    // Tick drawn as it goes.
    final tick = ((t - .3) / .5).clamp(0.0, 1.0);
    if (tick > 0) {
      final path = Path()
        ..moveTo(c.dx - r * .42, c.dy + r * .02)
        ..lineTo(c.dx - r * .1, c.dy + r * .34)
        ..lineTo(c.dx + r * .46, c.dy - r * .3);
      final m = path.computeMetrics().first;
      canvas.drawPath(
        m.extractPath(0, m.length * Curves.easeOut.transform(tick)),
        Paint()
          ..color = C.onOrange
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CheckPainter o) => o.t != t || o.color != color;
}

/// Mon..Sun strip with the picked day in a dark circle that slides.
class WeekStrip extends StatelessWidget {
  final DateTime selected;
  final ValueChanged<DateTime> onPick;
  final double Function(DateTime day)? progressOf;
  const WeekStrip({super.key, required this.selected, required this.onPick, this.progressOf});

  @override
  Widget build(BuildContext context) {
    final monday = addDays(selected, -(selected.weekday - 1));
    final now = today();
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth / 7;
      final idx = selected.weekday - 1;
      return SizedBox(
        height: 74,
        child: Stack(children: [
          AnimatedPositioned(
            duration: M.mid,
            curve: Curves.easeOutBack,
            left: idx * w + (w - 38) / 2,
            top: 28,
            child: Container(
              width: 38,
              height: 38,
              decoration: const BoxDecoration(color: C.orange, shape: BoxShape.circle),
            ),
          ),
          Row(
            children: List.generate(7, (i) {
              final d = addDays(monday, i);
              final sel = sameDay(d, selected);
              final isToday = sameDay(d, now);
              final p = progressOf?.call(d) ?? 0;
              return SizedBox(
                width: w,
                child: Pressable(
                  onTap: () => onPick(d),
                  scale: .85,
                  child: Column(children: [
                    Text(weekdayShort[i],
                        style: T.small.copyWith(
                            color: isToday ? C.ink : C.muted, fontWeight: isToday ? FontWeight.w800 : FontWeight.w500)),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: 38,
                      height: 38,
                      child: Stack(alignment: Alignment.center, children: [
                        if (!sel)
                          Container(
                            decoration: const BoxDecoration(color: C.card, shape: BoxShape.circle),
                          ),
                        if (!sel && p > 0)
                          CustomPaint(size: const Size.square(38), painter: _MiniRing(p)),
                        AnimatedDefaultTextStyle(
                          duration: M.fast,
                          style: T.label.copyWith(color: sel ? C.onOrange : C.ink),
                          child: Text('${d.day}'),
                        ),
                      ]),
                    ),
                  ]),
                ),
              );
            }),
          ),
        ]),
      );
    });
  }
}

class _MiniRing extends CustomPainter {
  final double p;
  _MiniRing(this.p);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawArc(Offset.zero & size, -pi / 2, 2 * pi * p, false, Paint()
      ..color = C.orange
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(covariant _MiniRing o) => o.p != p;
}

/// M T W T F S S circles.
class DayPicker extends StatelessWidget {
  final Set<int> days;
  final ValueChanged<Set<int>> onChanged;
  const DayPicker({super.key, required this.days, required this.onChanged});

  @override
  Widget build(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: List.generate(7, (i) {
          final d = i + 1;
          final on = days.contains(d);
          return Pressable(
            scale: .8,
            onTap: () {
              final next = {...days};
              on ? next.remove(d) : next.add(d);
              if (next.isNotEmpty) onChanged(next);
            },
            child: AnimatedContainer(
              duration: M.mid,
              curve: Curves.easeOutBack,
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: on ? C.orange : C.card, shape: BoxShape.circle),
              child: Text(weekdayLetter[i], style: T.label.copyWith(color: on ? C.onOrange : C.muted)),
            ),
          );
        }),
      );
}

/// Every day / Weekdays / Weekends / Custom chips over the day picker.
class FrequencyPicker extends StatelessWidget {
  final Set<int> days;
  final ValueChanged<Set<int>> onChanged;
  const FrequencyPicker({super.key, required this.days, required this.onChanged});

  static const presets = {
    'Every day': {1, 2, 3, 4, 5, 6, 7},
    'Weekdays': {1, 2, 3, 4, 5},
    'Weekends': {6, 7},
  };

  bool _eq(Set<int> a, Set<int> b) => a.length == b.length && a.containsAll(b);

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: presets.entries.map((e) {
          final on = _eq(days, e.value);
          return Chip2(e.key, on: on, onTap: () => onChanged({...e.value}));
        }).toList(),
      ),
      const SizedBox(height: 14),
      DayPicker(days: days, onChanged: onChanged),
    ]);
  }
}

class Chip2 extends StatelessWidget {
  final String text;
  final bool on;
  final VoidCallback onTap;
  final Color color;
  const Chip2(this.text, {super.key, required this.on, required this.onTap, this.color = C.orange});

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        scale: .9,
        child: AnimatedContainer(
          duration: M.mid,
          curve: M.curve,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: on ? color : C.card,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(text, style: T.label.copyWith(color: on ? C.onOrange : C.ink, fontSize: 13)),
        ),
      );
}

/// Big scroll wheel for picking a time: hour, minutes, AM/PM.
class TimeWheel extends StatefulWidget {
  final Hm value;
  final ValueChanged<Hm> onChanged;
  final double height;
  const TimeWheel({super.key, required this.value, required this.onChanged, this.height = 150});

  @override
  State<TimeWheel> createState() => _TimeWheelState();
}

class _TimeWheelState extends State<TimeWheel> {
  // Hour as 0..11 for 1..12.
  late int hr = (widget.value.h % 12 == 0 ? 12 : widget.value.h % 12) - 1;
  late int m = (widget.value.m / 5).round() % 12;
  late int pm = widget.value.h >= 12 ? 1 : 0;
  late final _hc = FixedExtentScrollController(initialItem: hr);
  late final _mc = FixedExtentScrollController(initialItem: m);
  late final _pc = FixedExtentScrollController(initialItem: pm);

  @override
  void dispose() {
    _hc.dispose();
    _mc.dispose();
    _pc.dispose();
    super.dispose();
  }

  void _emit() => widget.onChanged(Hm((hr + 1) % 12 + pm * 12, m * 5));

  Widget _wheel(FixedExtentScrollController c, int count, int selected, String Function(int) label, ValueChanged<int> on,
      {bool loop = true, double width = 72}) {
    Widget item(int i) {
      final sel = i == selected;
      return Center(
        child: AnimatedDefaultTextStyle(
          duration: M.fast,
          style: TextStyle(
            fontFamily: T.font,
            fontSize: sel ? 34 : 24,
            fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
            color: sel ? C.ink : C.faint,
          ),
          child: Text(label(i)),
        ),
      );
    }

    final items = List.generate(count, item);
    return SizedBox(
      width: width,
      child: ListWheelScrollView.useDelegate(
        controller: c,
        itemExtent: 46,
        diameterRatio: 1.25,
        perspective: 0.004,
        physics: const FixedExtentScrollPhysics(),
        onSelectedItemChanged: (i) {
          HapticFeedback.selectionClick();
          setState(() => on(i % count));
          _emit();
        },
        childDelegate: loop ? ListWheelChildLoopingListDelegate(children: items) : ListWheelChildListDelegate(children: items),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      child: Stack(alignment: Alignment.center, children: [
        Container(
          height: 50,
          margin: const EdgeInsets.symmetric(horizontal: 24),
          decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(18)),
        ),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          _wheel(_hc, 12, hr, (i) => '${i + 1}', (v) => hr = v),
          Text(':', style: T.h1.copyWith(color: C.muted)),
          _wheel(_mc, 12, m, (i) => (i * 5).toString().padLeft(2, '0'), (v) => m = v),
          const SizedBox(width: 6),
          _wheel(_pc, 2, pm, (i) => i == 0 ? 'AM' : 'PM', (v) => pm = v, loop: false, width: 80),
        ]),
      ]),
    );
  }
}

/// Opens a sheet with a [TimeWheel]. Returns the picked time, or null.
Future<Hm?> pickTime(BuildContext context, {required Hm initial, String title = 'Pick a time', String done = 'Done'}) {
  var t = initial;
  FocusManager.instance.primaryFocus?.unfocus();
  return showModalBottomSheet<Hm>(
    context: context,
    backgroundColor: C.bg,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: T.h2),
        const SizedBox(height: 10),
        TimeWheel(value: initial, onChanged: (v) => t = v, height: 180),
        const SizedBox(height: 16),
        PrimaryButton(done, onTap: () => Navigator.pop(ctx, t)),
      ]),
    ),
  );
}

/// "−  3 times a week  +"
class Stepper2 extends StatelessWidget {
  final int value, min, max;
  final String Function(int) label;
  final ValueChanged<int> onChanged;
  const Stepper2(
      {super.key, required this.value, required this.min, required this.max, required this.label, required this.onChanged});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(26)),
        child: Row(children: [
          RoundIconButton(Icons.remove_rounded,
              onTap: () => value > min ? onChanged(value - 1) : null, bg: C.raised, fg: value > min ? C.ink : C.faint, size: 40),
          Expanded(
            child: AnimatedSwitcher(
              duration: M.fast,
              child: Text(label(value), key: ValueKey(value), textAlign: TextAlign.center, style: T.h3),
            ),
          ),
          RoundIconButton(Icons.add_rounded,
              onTap: () => value < max ? onChanged(value + 1) : null, bg: C.raised, fg: value < max ? C.ink : C.faint, size: 40),
        ]),
      );
}

/// Fades and lifts its child in, after [delay]. For staggered lists.
class Enter extends StatefulWidget {
  final Widget child;
  final int delay;
  final double dy;
  const Enter({super.key, required this.child, this.delay = 0, this.dy = 18});

  @override
  State<Enter> createState() => _EnterState();
}

class _EnterState extends State<Enter> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(milliseconds: widget.delay), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, child) {
          final v = Curves.easeOutCubic.transform(_c.value);
          return Opacity(
            opacity: v,
            child: Transform.translate(offset: Offset(0, widget.dy * (1 - v)), child: child),
          );
        },
        child: widget.child,
      );
}

/// Soft white card with generous padding.
class Box extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color color;
  final double radius;
  const Box({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.color = C.card, this.radius = 24});

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(radius)),
        child: child,
      );
}

class Field extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final int maxLines;
  final bool autofocus;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextCapitalization caps;
  const Field(this.controller,
      {super.key,
      required this.hint,
      this.maxLines = 1,
      this.autofocus = false,
      this.onChanged,
      this.onSubmitted,
      this.caps = TextCapitalization.sentences});

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        autofocus: autofocus,
        maxLines: maxLines,
        minLines: 1,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        textCapitalization: caps,
        style: T.body,
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: T.body.copyWith(color: C.faint),
          filled: true,
          fillColor: C.card,
          contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
        ),
      );
}

class Label extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const Label(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10, top: 4),
        child: Row(children: [
          Expanded(child: Text(text, style: T.small.copyWith(color: C.ink.withValues(alpha: .7)))),
          ?trailing,
        ]),
      );
}

/// Simple on/off switch in the app's colors.
class Toggle extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  const Toggle({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => Pressable(
        scale: .9,
        onTap: () => onChanged(!value),
        child: AnimatedContainer(
          duration: M.mid,
          curve: M.curve,
          width: 48,
          height: 28,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(color: value ? C.orange : C.faint, borderRadius: BorderRadius.circular(14)),
          child: AnimatedAlign(
            duration: M.mid,
            curve: Curves.easeOutBack,
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
                width: 22, height: 22, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle)),
          ),
        ),
      );
}

/// Card with a dashed orange border. For "add" slots.
class DottedCard extends StatelessWidget {
  final Widget child;
  final double radius;
  const DottedCard({super.key, required this.child, this.radius = 22});

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _DashPainter(radius),
        child: SizedBox(width: double.infinity, child: child),
      );
}

class _DashPainter extends CustomPainter {
  final double r;
  _DashPainter(this.r);

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(1), Radius.circular(r)));
    final p = Paint()
      ..color = C.orange.withValues(alpha: .5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 10) {
        canvas.drawPath(m.extractPath(d, d + 5), p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ---------------- routes ----------------

/// Fade + slight scale. For moving between big screens.
Route<R> fadeRoute<R>(Widget page) => PageRouteBuilder<R>(
      transitionDuration: const Duration(milliseconds: 520),
      reverseTransitionDuration: const Duration(milliseconds: 360),
      pageBuilder: (_, _, _) => page,
      transitionsBuilder: (_, a, _, child) {
        final v = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: v,
          child: ScaleTransition(scale: Tween(begin: .96, end: 1.0).animate(v), child: child),
        );
      },
    );

/// Slides up from the bottom. For editors and the evening planner.
Route<R> sheetRoute<R>(Widget page) => PageRouteBuilder<R>(
      transitionDuration: const Duration(milliseconds: 480),
      reverseTransitionDuration: const Duration(milliseconds: 320),
      pageBuilder: (_, _, _) => page,
      transitionsBuilder: (_, a, _, child) {
        final v = CurvedAnimation(parent: a, curve: Curves.easeOutQuart, reverseCurve: Curves.easeInCubic);
        return SlideTransition(
          position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(v),
          child: child,
        );
      },
    );
