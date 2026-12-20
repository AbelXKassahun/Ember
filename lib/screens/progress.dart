import 'package:flutter/material.dart';

import '../core/dates.dart';
import '../core/theme.dart';
import '../data/store.dart';
import '../ui/charts.dart';
import '../ui/kit.dart';
import 'habit_detail.dart';
import 'settings.dart';
import '../ui/rows.dart';

class Progress extends StatelessWidget {
  const Progress({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Store.i;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final (done, total) = s.score(today());
        final p = total == 0 ? 0.0 : done / total;
        final habits = [...s.habits]..sort((a, b) => b.currentStreak().compareTo(a.currentStreak()));
        final weekDone = List.generate(7, (i) => s.score(addDays(today(), -i)).$1).fold(0, (a, b) => a + b);
        return CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverSafeArea(
              bottom: false,
              sliver: SliverPadding(
                padding: const EdgeInsets.fromLTRB(22, 14, 22, 0),
                sliver: SliverList.list(children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: Text('Your progress\nand insights', style: T.h1)),
                    RoundIconButton(Icons.tune_rounded,
                        onTap: () => Navigator.of(context).push(sheetRoute(const SettingsScreen()))),
                  ]),
                  const SizedBox(height: 20),

                  // Big ring, Oasis style.
                  Enter(
                    child: Box(
                      padding: const EdgeInsets.fromLTRB(16, 20, 20, 20),
                      radius: 28,
                      child: Row(children: [
                        Ring(
                          value: p,
                          size: 150,
                          stroke: 22,
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            CountUp((p * 100).round(), suffix: '%', style: T.h1.copyWith(fontWeight: FontWeight.w800)),
                            Text('today', style: T.tiny),
                          ]),
                        ),
                        const SizedBox(width: 18),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                            _Stat(value: s.dayStreak(), label: 'day streak', big: true, flame: true),
                            const SizedBox(height: 14),
                            _Stat(value: weekDone, label: 'done this week'),
                            const SizedBox(height: 10),
                            _Stat(value: s.totalChecks, label: 'all-time checks'),
                          ]),
                        ),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Git-style heatmap.
                  Enter(
                    delay: 80,
                    child: Box(
                      radius: 28,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(child: Text('Consistency', style: T.h3)),
                          const HeatLegend(),
                        ]),
                        const SizedBox(height: 14),
                        Heatmap(level: s.heatLevel, weeks: 18),
                      ]),
                    ),
                  ),

                  if (habits.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Enter(
                      delay: 160,
                      child: Box(
                        radius: 28,
                        padding: const EdgeInsets.fromLTRB(18, 18, 0, 14),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Last 30 days', style: T.h3),
                          const SizedBox(height: 16),
                          PillBars(
                            height: 180,
                            bars: [
                              for (final h in s.habits)
                                PillBar(
                                  h.name,
                                  h.emoji,
                                  h.rate(),
                                  HabitColor.of(h.color).strong,
                                  onTap: () => Navigator.of(context).push(fadeRoute(HabitDetail(id: h.id))),
                                ),
                            ],
                          ),
                        ]),
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text('Streaks', style: T.h3),
                    const SizedBox(height: 10),
                    for (var i = 0; i < habits.length; i++)
                      Enter(
                        delay: 200 + 40 * i,
                        child: _StreakRow(id: habits[i].id),
                      ),
                  ],
                  const SizedBox(height: 120),
                ]),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Stat extends StatelessWidget {
  final int value;
  final String label;
  final bool big, flame;
  const _Stat({required this.value, required this.label, this.big = false, this.flame = false});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          if (flame) Flame(size: big ? 26 : 16, lit: value > 0),
          CountUp(value,
              style: (big ? T.h1 : T.h3).copyWith(color: big ? C.orange : C.ink, fontWeight: FontWeight.w800)),
        ]),
        Text(label, style: T.tiny),
      ]);
}

/// One card per habit: name, streak, and its commit chart.
class _StreakRow extends StatelessWidget {
  final String id;
  const _StreakRow({required this.id});

  @override
  Widget build(BuildContext context) {
    final h = Store.i.habits.firstWhere((x) => x.id == id);
    final cur = h.currentStreak(), best = h.bestStreak(), slip = h.slipping();
    final bad = cur == 0 && slip >= 2;
    final col = HabitColor.of(h.color);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Pressable(
        onTap: () => Navigator.of(context).push(fadeRoute(HabitDetail(id: id))),
        scale: .97,
        child: Box(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          radius: 24,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(h.name, style: T.h3, maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Text(
                    bad ? 'Skipped $slip ${h.unit}s · best $best' : 'Best $best · ${(h.rate() * 100).round()}% last 30 days',
                    style: T.small.copyWith(color: bad ? C.rust : C.muted),
                  ),
                ]),
              ),
              const SizedBox(width: 10),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                CountUp(bad ? slip : cur, style: T.big.copyWith(fontSize: 32, color: bad ? C.rust : col.strong)),
                Text((bad ? '${h.unit}s skipped' : '${h.unit} streak').toUpperCase(), style: T.caps),
              ]),
            ]),
            const SizedBox(height: 12),
            CommitGrid(habit: h, cell: 11, gap: 3, on: col.strong),
          ]),
        ),
      ),
    );
  }
}
