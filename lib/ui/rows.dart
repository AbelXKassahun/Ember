import 'dart:math';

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

/// A habit tile: dark until done, then it fills orange.
/// Top right ticks it. Below: the streak and a git-style commit chart.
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
    final bad = !done && streak == 0 && slip >= 2;
    final emoji = Text(habit.emoji, style: const TextStyle(fontSize: 22, height: 1.1));
    final time = habit.reminder == null ? '' : ' · ${RoutineRow._short(habit.reminder!)}';

    return Pressable(
      onTap: onTap,
      scale: .96,
      child: AnimatedContainer(
        duration: M.mid,
        curve: M.curve,
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 16),
        decoration: BoxDecoration(color: done ? C.orange : C.card, borderRadius: BorderRadius.circular(26)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: heroTag == null
                  ? emoji
                  : Hero(tag: heroTag!, child: Material(type: MaterialType.transparency, child: emoji)),
            ),
            const Spacer(),
            _CheckButton(done: done, enabled: canCheck, onTap: onCheck),
          ]),
          const SizedBox(height: 6),
          AnimatedDefaultTextStyle(
            duration: M.mid,
            style: T.h3.copyWith(color: fg, fontWeight: FontWeight.w600, height: 1.15),
            child: Text(habit.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          const SizedBox(height: 4),
          // The streak, big, like the pin's numbers.
          Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
            AnimatedDefaultTextStyle(
              duration: M.mid,
              style: T.big.copyWith(fontSize: 30, color: bad ? C.rust : fg),
              child: Text(bad ? '−$slip' : '$streak'),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: AnimatedDefaultTextStyle(
                duration: M.mid,
                style: T.small.copyWith(color: bad ? C.rust : sub, fontWeight: FontWeight.w600),
                child: Text(
                  bad ? 'days skipped$time' : 'day streak$time',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ]),
          const SizedBox(height: 10),
          CommitGrid(
            habit: habit,
            day: day,
            cell: wide ? 9 : 8,
            on: done ? C.onOrange : HabitColor.of(habit.color).strong,
            off: done ? C.onOrange.withValues(alpha: .14) : C.track,
          ),
        ]),
      ),
    );
  }
}

class _CheckButton extends StatelessWidget {
  final bool done, enabled;
  final VoidCallback onTap;
  const _CheckButton({required this.done, required this.enabled, required this.onTap});

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: enabled ? onTap : null,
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
                    decoration: BoxDecoration(color: enabled ? C.orange : C.faint, shape: BoxShape.circle),
                  ),
          ),
        ),
      );
}

/// Git-style commit chart for one habit: weeks as columns, Mon..Sun as rows.
/// Fits as many weeks as the width allows, ending with this week.
/// Done = [on]. Due but missed = [off]. Not due = a small dot.
class CommitGrid extends StatelessWidget {
  final Habit habit;
  final DateTime? day;
  final double cell, gap;
  final Color on, off;
  final ValueChanged<DateTime>? onTap;

  const CommitGrid({
    super.key,
    required this.habit,
    this.day,
    this.cell = 9,
    this.gap = 3,
    this.on = C.orange,
    this.off = C.track,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final weeks = max(1, ((box.maxWidth + gap) / (cell + gap)).floor());
        final now = today();
        final firstMonday = addDays(now, -(now.weekday - 1) - (weeks - 1) * 7);
        final size = Size(weeks * (cell + gap) - gap, 7 * (cell + gap) - gap);
        return GestureDetector(
          onTapUp: onTap == null
              ? null
              : (e) {
                  final w = (e.localPosition.dx / (cell + gap)).floor();
                  final d = (e.localPosition.dy / (cell + gap)).floor();
                  final hit = addDays(firstMonday, w * 7 + d);
                  if (w >= 0 && w < weeks && d >= 0 && d < 7 && !hit.isAfter(now)) onTap!(hit);
                },
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 700),
            builder: (_, t, _) => CustomPaint(
              size: size,
              painter: _CommitPainter(
                habit: habit,
                weeks: weeks,
                firstMonday: firstMonday,
                now: now,
                selected: day,
                cell: cell,
                gap: gap,
                on: on,
                off: off,
                t: t,
              ),
            ),
          ),
        );
      });
}

class _CommitPainter extends CustomPainter {
  final Habit habit;
  final int weeks;
  final DateTime firstMonday, now;
  final DateTime? selected;
  final double cell, gap, t;
  final Color on, off;

  _CommitPainter({
    required this.habit,
    required this.weeks,
    required this.firstMonday,
    required this.now,
    required this.selected,
    required this.cell,
    required this.gap,
    required this.on,
    required this.off,
    required this.t,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radius.circular(cell * .28);
    final fill = Paint();
    for (var w = 0; w < weeks; w++) {
      // Columns fade in left to right.
      final a = ((t * (weeks + 4) - w) / 4).clamp(0.0, 1.0);
      if (a == 0) continue;
      for (var d = 0; d < 7; d++) {
        final dayAt = addDays(firstMonday, w * 7 + d);
        if (dayAt.isAfter(now)) continue;
        final rect = Rect.fromLTWH(w * (cell + gap), d * (cell + gap), cell, cell);
        if (habit.isDone(dayAt)) {
          fill.color = on.withValues(alpha: on.a * a);
          canvas.drawRRect(RRect.fromRectAndRadius(rect, r), fill);
        } else if (dayAt.isBefore(habit.start) || !habit.isDue(dayAt)) {
          fill.color = off.withValues(alpha: off.a * a);
          canvas.drawCircle(rect.center, cell * .16, fill);
        } else {
          fill.color = off.withValues(alpha: off.a * a);
          canvas.drawRRect(RRect.fromRectAndRadius(rect, r), fill);
        }
        if (selected != null && sameDay(dayAt, selected!)) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect.inflate(1.2), Radius.circular(cell * .34)),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.2
              ..color = on.withValues(alpha: .7 * a),
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CommitPainter o) =>
      true; // habit data changes in place, so always repaint (cheap).
}
