import 'package:flutter/material.dart';

import '../core/dates.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../ui/charts.dart';
import '../ui/kit.dart';
import 'editors.dart';

class HabitDetail extends StatelessWidget {
  final String id;
  const HabitDetail({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    final s = Store.i;
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: s,
          builder: (context, _) {
            final h = s.habits.where((x) => x.id == id).firstOrNull;
            if (h == null) return const SizedBox();
            final col = HabitColor.of(h.color);
            final cur = h.currentStreak(), best = h.bestStreak(), slip = h.slipping();
            final todayDone = h.isDone(today());
            final ticks = h.count(today());
            return ListView(
              padding: const EdgeInsets.fromLTRB(22, 10, 22, 30),
              physics: const BouncingScrollPhysics(),
              children: [
                Row(children: [
                  RoundIconButton(Icons.arrow_back_rounded, onTap: () => Navigator.pop(context)),
                  const Spacer(),
                  RoundIconButton(Icons.edit_rounded, onTap: () => _edit(context, h)),
                ]),
                const SizedBox(height: 18),
                Center(child: Hero(tag: 'habit-$id', child: EmojiTile(h.emoji, bg: col.soft, size: 92))),
                const SizedBox(height: 14),
                Center(child: Text(h.name, style: T.h1, textAlign: TextAlign.center)),
                const SizedBox(height: 4),
                Center(
                  child: Text(
                    '${h.frequencyLabel}${h.reminder != null ? ' · ${h.remindersLabel}' : ''}',
                    style: T.small,
                  ),
                ),
                const SizedBox(height: 24),

                // Big streak.
                Enter(
                  child: Box(
                    radius: 28,
                    padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 18),
                    child: Row(children: [
                      Flame(size: 64, lit: cur > 0),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          RollingNumber(cur,
                              suffix: cur == 1 ? ' ${h.unit}' : ' ${h.unit}s',
                              style: T.h1.copyWith(color: cur > 0 ? C.orange : C.muted, fontWeight: FontWeight.w800)),
                          Text(h.weekly ? 'week streak · ${h.doneInWeek(today())}/${h.perWeek} this week' : 'current streak',
                              style: T.small),
                        ]),
                      ),
                      Pressable(
                        onTap: () async {
                          final streak = s.toggleHabit(h, today());
                          if (streak != null && isMilestone(streak) && context.mounted) {
                            await celebrate(context, streak: streak, title: '$streak ${h.unit} streak!', subtitle: h.name);
                          }
                        },
                        child: AnimatedContainer(
                          duration: M.mid,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          decoration: BoxDecoration(
                            color: todayDone ? col.soft : C.orange,
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: Text(todayDone ? 'Done ✓' : (h.perDay > 1 ? 'Do it · $ticks/${h.perDay}' : 'Do it'),
                              style: T.button.copyWith(color: todayDone ? C.ink : C.onOrange)),
                        ),
                      ),
                    ]),
                  ),
                ),
                const SizedBox(height: 12),
                Enter(
                  delay: 60,
                  child: Row(children: [
                    _Mini(label: 'best', value: '$best'),
                    const SizedBox(width: 10),
                    _Mini(label: '30-day', value: '${(h.rate() * 100).round()}%'),
                    const SizedBox(width: 10),
                    _Mini(label: 'total', value: '${h.done.length}'),
                  ]),
                ),

                if (slip >= 2) ...[
                  const SizedBox(height: 12),
                  Enter(
                    delay: 100,
                    child: Box(
                      color: C.peach,
                      radius: 24,
                      child: Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('Skipped $slip ${h.unit}s', style: T.h3),
                            const SizedBox(height: 2),
                            Text('Just 2 minutes today restarts the flame.',
                                style: T.small.copyWith(color: C.ink.withValues(alpha: .65))),
                          ]),
                        ),
                      ]),
                    ),
                  ),
                ],

                const SizedBox(height: 12),
                Enter(
                  delay: 140,
                  child: Box(
                    radius: 28,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text('History', style: T.h3)),
                        HeatLegend(palette: Heatmap.paletteFor(col.strong)),
                      ]),
                      const SizedBox(height: 14),
                      Heatmap(
                        weeks: 18,
                        palette: Heatmap.paletteFor(col.strong),
                        level: (d) {
                          final n = h.count(d);
                          if (n >= h.perDay) return 4;
                          if (n > 0) return 2;
                          return h.isDue(d) || (h.weekly && !d.isBefore(h.start)) ? 0 : -1;
                        },
                        onTap: (d) => s.toggleHabitDay(h, d),
                      ),
                      const SizedBox(height: 8),
                      Text('Tap a day to fix a missed check.', style: T.tiny),
                    ]),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _edit(BuildContext context, Habit h) async {
    final r = await Navigator.of(context).push(sheetRoute(HabitEditor(habit: h)));
    if (r is Habit) Store.i.saveHabit(r);
    if (r == 'delete' && context.mounted) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          backgroundColor: C.bg,
          title: Text('Delete ${h.name}?', style: T.h3),
          content: Text('Its streak and history go too.', style: T.body),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: Text('Keep', style: T.label)),
            TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text('Delete', style: T.label.copyWith(color: C.rust))),
          ],
        ),
      );
      if (ok == true && context.mounted) {
        Navigator.pop(context);
        Store.i.deleteHabit(h.id);
      }
    }
  }
}

class _Mini extends StatelessWidget {
  final String label, value;
  const _Mini({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Expanded(
        child: Box(
          padding: const EdgeInsets.symmetric(vertical: 14),
          radius: 20,
          child: Column(children: [
            Text(value, style: T.h2.copyWith(fontWeight: FontWeight.w800)),
            Text(label, style: T.tiny),
          ]),
        ),
      );
}
