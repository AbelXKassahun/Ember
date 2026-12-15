import 'package:flutter/material.dart';

import '../core/dates.dart';
import '../core/theme.dart';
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
