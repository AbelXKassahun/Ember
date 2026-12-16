import 'package:flutter/material.dart';

import '../core/dates.dart';
import '../core/theme.dart';
import '../data/models.dart';
import 'charts.dart';
import 'kit.dart';

/// One routine row like the pin: check on a dotted timeline, then a white card.
class RoutineRow extends StatelessWidget {
  final String emoji;
  final String title;
  final Widget subtitle;
  final String? time;
  final bool done;
  final bool canCheck;
  final bool first, last;
  final HabitColor color;
  final VoidCallback onCheck;
  final VoidCallback onTap;
  final bool strike;
  final Object? heroTag;

  const RoutineRow({
    super.key,
    required this.emoji,
    required this.title,
    required this.subtitle,
    required this.time,
    required this.done,
    required this.onCheck,
    required this.onTap,
    required this.color,
    this.canCheck = true,
    this.first = false,
    this.last = false,
    this.strike = false,
    this.heroTag,
  });

  @override
  Widget build(BuildContext context) {
    final tile = EmojiTile(emoji, bg: color.soft, size: 40);
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 38,
          child: Stack(alignment: Alignment.center, children: [
            Positioned.fill(
              child: CustomPaint(painter: _Timeline(first: first, last: last)),
            ),
            Pressable(
              onTap: canCheck ? onCheck : null,
              scale: .75,
              child: Container(
                color: C.bg,
                child: CheckCircle(checked: done, color: color.strong == C.chocolate ? C.orange : C.orange, size: 20),
              ),
            ),
          ]),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Pressable(
              onTap: onTap,
              scale: .97,
              child: AnimatedOpacity(
                duration: M.mid,
                opacity: done ? .62 : 1,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
                  decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(18)),
                  child: Row(children: [
                    heroTag == null ? tile : Hero(tag: heroTag!, child: tile),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                        AnimatedDefaultTextStyle(
                          duration: M.mid,
                          style: T.label.copyWith(
                            decoration: strike && done ? TextDecoration.lineThrough : TextDecoration.none,
                            decorationColor: C.muted,
                          ),
                          child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                        const SizedBox(height: 2),
                        subtitle,
                      ]),
                    ),
                    if (time != null) ...[
                      Container(width: 1, height: 30, color: C.line, margin: const EdgeInsets.symmetric(horizontal: 10)),
                      Column(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.schedule_rounded, size: 15, color: C.ink),
                        const SizedBox(height: 2),
                        Text(_short(time!), style: T.tiny.copyWith(fontSize: 10)),
                      ]),
                    ],
                  ]),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  static String _short(String hm) {
    final t = Hm.tryParse(hm)!;
    final h = t.h % 12 == 0 ? 12 : t.h % 12;
    return '$h:${t.m.toString().padLeft(2, '0')}${t.h < 12 ? 'a' : 'p'}';
  }
}

class _Timeline extends CustomPainter {
  final bool first, last;
  _Timeline({required this.first, required this.last});

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2;
    final p = Paint()
      ..color = C.faint
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    final top = first ? size.height / 2 : 0.0;
    final bottom = last ? size.height / 2 : size.height;
    for (double y = top; y < bottom; y += 6) {
      canvas.drawLine(Offset(x, y), Offset(x, (y + 2.5).clamp(0, bottom)), p);
    }
  }

  @override
  bool shouldRepaint(covariant _Timeline o) => o.first != first || o.last != last;
}

/// "🔥 4 day streak", or "Skipped 3 days" when it is slipping.
class HabitSubtitle extends StatelessWidget {
  final int streak, slipping;
  final String fallback;
  const HabitSubtitle({super.key, required this.streak, required this.slipping, required this.fallback});

  @override
  Widget build(BuildContext context) {
    if (streak > 0) {
      return Row(children: [
        StreakBadge(streak, size: 14),
        Flexible(child: Text(' day streak', style: T.small, maxLines: 1, overflow: TextOverflow.clip)),
      ]);
    }
    if (slipping >= 2) {
      return Text('Skipped $slipping days', style: T.small.copyWith(color: C.rust, fontWeight: FontWeight.w600));
    }
    return Text(fallback, style: T.small, maxLines: 1, overflow: TextOverflow.ellipsis);
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  final String? trailing;
  final VoidCallback? onTrailing;
  const SectionTitle(this.text, {super.key, this.trailing, this.onTrailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 8),
        child: Row(children: [
          Expanded(child: Text(text, style: T.h3)),
          if (trailing != null)
            Pressable(
              onTap: onTrailing,
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Text(trailing!, style: T.small.copyWith(color: C.ink, fontWeight: FontWeight.w700)),
              ),
            ),
        ]),
      );
}

/// A habit tile from the pin: dark until done, then it fills orange.
/// The round button in the corner ticks it. Tap the rest to open it.
class HabitTile extends StatelessWidget {
  final Habit habit;
  final DateTime day;
  final bool wide, canCheck;
  final Object? heroTag;
  final VoidCallback onCheck, onTap;

  const HabitTile({
    super.key,
    required this.habit,
    required this.day,
    required this.onCheck,
    required this.onTap,
    this.wide = false,
    this.canCheck = true,
    this.heroTag,
  });

  @override
  Widget build(BuildContext context) {
    final done = habit.isDone(day);
    final fg = done ? C.onOrange : C.ink;
    final sub = done ? C.onOrange.withValues(alpha: .6) : C.muted;
    final streak = habit.currentStreak();
    final slip = habit.slipping();
    final emoji = Text(habit.emoji, style: const TextStyle(fontSize: 22, height: 1.1));

    final subtitle = streak > 0
        ? '🔥 $streak day streak'
        : (slip >= 2 ? 'Skipped $slip days' : habit.frequencyLabel);

    return Pressable(
      onTap: onTap,
      scale: .96,
      child: AnimatedContainer(
        duration: M.mid,
        curve: M.curve,
        constraints: BoxConstraints(minHeight: wide ? 136 : 150),
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 12),
        decoration: BoxDecoration(color: done ? C.orange : C.card, borderRadius: BorderRadius.circular(26)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            heroTag == null ? emoji : Hero(tag: heroTag!, child: Material(type: MaterialType.transparency, child: emoji)),
            const Spacer(),
            if (habit.reminder != null)
              AnimatedDefaultTextStyle(
                duration: M.mid,
                style: T.tiny.copyWith(color: sub),
                child: Text(RoutineRow._short(habit.reminder!)),
              ),
          ]),
          const SizedBox(height: 8),
          AnimatedDefaultTextStyle(
            duration: M.mid,
            style: T.h3.copyWith(color: fg, fontWeight: FontWeight.w600, height: 1.15),
            child: Text(habit.name, maxLines: wide ? 1 : 2, overflow: TextOverflow.ellipsis),
          ),
          const SizedBox(height: 2),
          AnimatedDefaultTextStyle(
            duration: M.mid,
            style: T.small.copyWith(
              color: !done && streak == 0 && slip >= 2 ? C.rust : sub,
              fontWeight: !done && slip >= 2 ? FontWeight.w600 : FontWeight.w500,
            ),
            child: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          const Spacer(),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            if (wide) Expanded(child: _Last14(habit: habit, day: day, done: done)) else const Spacer(),
            const SizedBox(width: 8),
            Pressable(
              onTap: canCheck ? onCheck : null,
              scale: .8,
              child: AnimatedContainer(
                duration: M.mid,
                curve: Curves.easeOutBack,
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: done ? C.onOrange.withValues(alpha: .12) : C.raised,
                  shape: BoxShape.circle,
                  border: Border.all(color: done ? C.onOrange.withValues(alpha: .25) : C.line),
                ),
                child: AnimatedSwitcher(
                  duration: M.mid,
                  switchInCurve: Curves.easeOutBack,
                  transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                  child: done
                      ? const Icon(Icons.check_rounded, key: ValueKey(1), color: C.onOrange, size: 20)
                      : Container(
                          key: const ValueKey(0),
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: canCheck ? C.orange : C.faint,
                            shape: BoxShape.circle,
                          ),
                        ),
                ),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}

/// Last 14 days as small dots, newest on the right.
class _Last14 extends StatelessWidget {
  final Habit habit;
  final DateTime day;
  final bool done;
  const _Last14({required this.habit, required this.day, required this.done});

  @override
  Widget build(BuildContext context) {
    final on = done ? C.onOrange : C.orange;
    final off = done ? C.onOrange.withValues(alpha: .15) : C.track;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(children: [
        for (var i = 13; i >= 0; i--) ...[
          Flexible(
            child: AspectRatio(
              aspectRatio: 1,
              child: AnimatedContainer(
                duration: M.mid,
                constraints: const BoxConstraints(maxWidth: 12),
                decoration: BoxDecoration(
                  color: habit.isDone(addDays(day, -i)) ? on : off,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
          if (i > 0) const SizedBox(width: 4),
        ],
      ]),
    );
  }
}
