import 'dart:math';

import 'package:flutter/material.dart';

import '../core/dates.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../ui/charts.dart';
import '../ui/kit.dart';
import '../ui/panda.dart';
import '../ui/rows.dart';
import 'editors.dart';
import 'habit_detail.dart';
import 'plan.dart';
import 'settings.dart';
import 'shell.dart';

class Today extends StatefulWidget {
  const Today({super.key});

  @override
  State<Today> createState() => _TodayState();
}

class _TodayState extends State<Today> {
  DateTime day = today();
  String? bubble;
  final _rnd = Random();

  Store get s => Store.i;

  Future<void> _toggleHabit(Habit h) async {
    final wasPerfect = s.progress(day) >= 1;
    final streak = s.toggleHabit(h, day);
    if (!mounted || !sameDay(day, today())) return;
    if (streak != null && isMilestone(streak)) {
      await celebrate(context, streak: streak, title: '$streak day streak!', subtitle: '${h.emoji} ${h.name}');
    } else if (!wasPerfect && s.progress(day) >= 1) {
      await celebrate(context, streak: s.dayStreak(), title: 'Perfect day!', subtitle: 'Everything done. Momo is proud.');
    }
  }

  void _toggleTask(Task t) {
    final wasPerfect = s.progress(day) >= 1;
    s.toggleTask(t);
    if (!wasPerfect && s.progress(day) >= 1 && sameDay(day, today())) {
      celebrate(context, streak: s.dayStreak(), title: 'Perfect day!', subtitle: 'Everything done. Momo is proud.');
    }
  }

  Future<void> _editTask(Task t) async {
    final r = await Navigator.of(context).push(sheetRoute(TaskEditor(task: t)));
    if (r is Task) s.saveTask(r);
    if (r == 'delete') _deleteTask(t);
  }

  void _deleteTask(Task t) {
    s.deleteTask(t.id);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: C.raised,
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 90),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: Text('Task removed', style: T.label),
        action: SnackBarAction(label: 'Undo', textColor: C.orange, onPressed: () => s.saveTask(t)),
      ));
  }

  void _poke() {
    setState(() => bubble = momoLine(_rnd, progress: s.progress(today())));
    Future.delayed(const Duration(milliseconds: 2200), () {
      if (mounted) setState(() => bubble = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final habits = s.dueOn(day);
        final tasks = s.tasksOn(day);
        final now = today();
        final canCheck = !day.isAfter(now);
        final name = s.settings.name;
        return CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverSafeArea(
              bottom: false,
              sliver: SliverPadding(
                padding: const EdgeInsets.fromLTRB(22, 14, 22, 0),
                sliver: SliverList.list(children: [
                  // Day title + Momo.
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${greeting()}${name.isEmpty ? '' : ', $name'}', style: T.small),
                        const SizedBox(height: 2),
                        Text.rich(
                          TextSpan(children: [
                            TextSpan(text: weekdayLong[DateTime.now().weekday - 1]),
                            TextSpan(
                              text: ' ${DateTime.now().day.toString().padLeft(2, '0')}',
                              style: const TextStyle(color: C.muted),
                            ),
                          ]),
                          style: T.h1.copyWith(fontWeight: FontWeight.w500, fontSize: 32, letterSpacing: -0.8),
                        ),
                      ]),
                    ),
                    Stack(clipBehavior: Clip.none, children: [
                      Pressable(
                        onTap: _poke,
                        onLongPress: () => Navigator.of(context).push(sheetRoute(const SettingsScreen())),
                        child: Container(
                          width: 54,
                          height: 54,
                          decoration: const BoxDecoration(color: C.peach, shape: BoxShape.circle),
                          child: ClipOval(child: Panda(size: 54, body: false, mood: bubble != null ? Mood.celebrate : Mood.happy)),
                        ),
                      ),
                      Positioned(
                        right: 0,
                        top: 60,
                        child: AnimatedScale(
                          duration: M.mid,
                          curve: Curves.easeOutBack,
                          alignment: Alignment.topRight,
                          scale: bubble == null ? 0 : 1,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(color: C.raised, borderRadius: BorderRadius.circular(14)),
                            child: Text(bubble ?? '', style: T.small.copyWith(color: C.ink)),
                          ),
                        ),
                      ),
                    ]),
                  ]),
                  const SizedBox(height: 14),
                  WeekStrip(selected: day, onPick: (d) => setState(() => day = d), progressOf: s.progress),
                  const SizedBox(height: 12),
                  _MissionCard(day: day),
                  _PlanNudge(day: day),
                  if (habits.isNotEmpty) SectionTitle('Daily routine', trailing: dayTitle(day)),
                  if (habits.isNotEmpty)
                    _HabitGrid(
                      habits: habits,
                      day: day,
                      canCheck: canCheck,
                      heroes: sameDay(day, now),
                      onCheck: _toggleHabit,
                      onTap: (h) => Navigator.of(context).push(fadeRoute(HabitDetail(id: h.id))),
                    ),
                  SectionTitle(
                    'Tasks',
                    trailing: tasks.isEmpty ? null : '${tasks.where((t) => t.done).length}/${tasks.length}',
                  ),
                  if (tasks.isEmpty)
                    _EmptyTasks(day: day)
                  else
                    for (var i = 0; i < tasks.length; i++)
                      Dismissible(
                        key: ValueKey('t${tasks[i].id}'),
                        direction: DismissDirection.endToStart,
                        onDismissed: (_) => _deleteTask(tasks[i]),
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 24),
                          child: const Icon(Icons.delete_outline_rounded, color: C.rust),
                        ),
                        child: Enter(
                          delay: 30 * (i + habits.length),
                          child: RoutineRow(
                            emoji: tasks[i].emoji,
                            title: tasks[i].title,
                            color: HabitColor.of(tasks[i].color),
                            subtitle: Text(
                              tasks[i].note.isEmpty ? (tasks[i].remind && tasks[i].time != null ? 'Reminder on' : 'Task') : tasks[i].note,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: T.small,
                            ),
                            time: tasks[i].time,
                            done: tasks[i].done,
                            strike: true,
                            first: i == 0,
                            last: i == tasks.length - 1,
                            onCheck: () => _toggleTask(tasks[i]),
                            onTap: () => _editTask(tasks[i]),
                          ),
                        ),
                      ),
                  if (habits.isEmpty && s.habits.isEmpty) ...[
                    const SizedBox(height: 12),
                    Pressable(
                      onTap: () => addHabit(context),
                      child: Box(
                        child: Row(children: [
                          const Panda(size: 56, body: false, mood: Mood.sad),
                          const SizedBox(width: 12),
                          Expanded(child: Text('No habits yet. Add one?', style: T.label)),
                          const Icon(Icons.add_rounded, color: C.orange),
                        ]),
                      ),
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

class _EmptyTasks extends StatelessWidget {
  final DateTime day;
  const _EmptyTasks({required this.day});

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: () => addTask(context, day),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: C.line, width: 1.5),
          ),
          child: Column(children: [
            const Icon(Icons.add_rounded, color: C.muted),
            const SizedBox(height: 4),
            Text('Add a task', style: T.small),
          ]),
        ),
      );
}

/// The big orange card from the pin: your mission, today's score, last 30 days.
class _MissionCard extends StatelessWidget {
  final DateTime day;
  const _MissionCard({required this.day});

  @override
  Widget build(BuildContext context) {
    final s = Store.i;
    final isToday = sameDay(day, today());
    final p = s.progress(day);
    final avg = s.average();
    final (done, total) = s.score(day);
    final perfect = total > 0 && done == total;
    final mission = s.settings.mission.trim().isEmpty ? 'to show up every day' : s.settings.mission.trim();
    final dim = C.onOrange.withValues(alpha: .55);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 16, 20),
      decoration: BoxDecoration(color: C.orange, borderRadius: BorderRadius.circular(28)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('MY MISSION', style: T.caps.copyWith(color: dim)),
              const SizedBox(height: 4),
              Text(mission,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: T.h2.copyWith(color: C.onOrange, fontWeight: FontWeight.w400, fontSize: 27, letterSpacing: -0.6)),
            ]),
          ),
          AnimatedSwitcher(
            duration: M.mid,
            transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
            child: perfect && isToday
                ? const SizedBox(key: ValueKey('momo'), width: 52, height: 48, child: Panda(size: 52, body: false, mood: Mood.celebrate))
                : Pressable(
                    key: const ValueKey('tune'),
                    onTap: () => Navigator.of(context).push(sheetRoute(const SettingsScreen())),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(Icons.tune_rounded, color: C.onOrange.withValues(alpha: .75), size: 22),
                    ),
                  ),
          ),
        ]),
        const SizedBox(height: 14),
        // Thin progress line under the mission.
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: Stack(children: [
            Container(height: 3, color: C.onOrange.withValues(alpha: .14)),
            TweenAnimationBuilder<double>(
              tween: Tween(end: p),
              duration: M.slow,
              curve: M.curve,
              builder: (_, v, _) => FractionallySizedBox(
                widthFactor: v.clamp(0.0, 1.0),
                child: Container(height: 3, color: C.onOrange),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: _Stat(label: isToday ? 'TODAY SCORE' : dayTitle(day).toUpperCase(), value: p * 100)),
          Expanded(child: _Stat(label: 'LAST 30 DAYS', value: avg * 100)),
        ]),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final double value;
  const _Stat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: T.caps.copyWith(color: C.onOrange.withValues(alpha: .55))),
        const SizedBox(height: 4),
        TweenAnimationBuilder<double>(
          tween: Tween(end: value),
          duration: const Duration(milliseconds: 900),
          curve: M.curve,
          builder: (_, v, _) {
            final whole = v.floor();
            final dec = ((v - whole) * 10).floor();
            return Text.rich(
              TextSpan(children: [
                TextSpan(text: '$whole'),
                TextSpan(text: '.$dec%', style: const TextStyle(fontSize: 26)),
              ]),
              style: T.big.copyWith(color: C.onOrange),
            );
          },
        ),
      ]);
}

/// In the evening, a dark card asks you to plan tomorrow.
class _PlanNudge extends StatelessWidget {
  final DateTime day;
  const _PlanNudge({required this.day});

  @override
  Widget build(BuildContext context) {
    final s = Store.i;
    final plan = Hm.tryParse(s.settings.planTime) ?? const Hm(21, 30);
    final evening = Hm.now().minutes >= plan.minutes - 90 || DateTime.now().hour >= 20;
    final show = sameDay(day, today()) && evening && s.tasksOn(addDays(today(), 1)).isEmpty;
    return AnimatedSize(
      duration: M.mid,
      curve: M.curve,
      child: !show
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Pressable(
                onTap: () => Navigator.of(context).push(sheetRoute(const PlanTomorrow())),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(18, 10, 14, 10),
                  decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(24)),
                  child: Row(children: [
                    const _Bell(),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Plan tomorrow', style: T.h3),
                        const SizedBox(height: 2),
                        Text('Set it up before you sleep.', style: T.small),
                      ]),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                      decoration: BoxDecoration(color: C.orange, borderRadius: BorderRadius.circular(20)),
                      child: Text('Plan', style: T.button.copyWith(fontSize: 13)),
                    ),
                  ]),
                ),
              ),
            ),
    );
  }
}

/// Habits as tiles. An odd count makes the first one wide.
class _HabitGrid extends StatelessWidget {
  final List<Habit> habits;
  final DateTime day;
  final bool canCheck, heroes;
  final ValueChanged<Habit> onCheck, onTap;
  const _HabitGrid({
    required this.habits,
    required this.day,
    required this.canCheck,
    required this.heroes,
    required this.onCheck,
    required this.onTap,
  });

  Widget _tile(int i, {bool wide = false}) => Enter(
        key: ValueKey('h${habits[i].id}${keyOf(day)}'),
        delay: 40 * i,
        child: HabitTile(
          habit: habits[i],
          day: day,
          wide: wide,
          canCheck: canCheck,
          heroTag: heroes ? 'habit-${habits[i].id}' : null,
          onCheck: () => onCheck(habits[i]),
          onTap: () => onTap(habits[i]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    var i = 0;
    if (habits.length.isOdd) {
      rows.add(IntrinsicHeight(child: _tile(0, wide: true)));
      i = 1;
    }
    for (; i < habits.length; i += 2) {
      // Same height for both tiles, even when one name wraps.
      rows.add(IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: _tile(i)),
          const SizedBox(width: 10),
          Expanded(child: _tile(i + 1)),
        ]),
      ));
    }
    return Column(children: [
      for (var r = 0; r < rows.length; r++) ...[if (r > 0) const SizedBox(height: 10), rows[r]],
    ]);
  }
}

/// Orange bell that swings and rings, from the pin.
class _Bell extends StatefulWidget {
  const _Bell();

  @override
  State<_Bell> createState() => _BellState();
}

class _BellState extends State<_Bell> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 58,
        height: 58,
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, _) {
            final t = _c.value;
            // Ring hard for the first 40%, then rest.
            final ring = t < .4 ? sin(t / .4 * pi * 6) * (1 - t / .4) * .35 : 0.0;
            return Stack(alignment: Alignment.center, children: [
              for (final side in [-1.0, 1.0])
                Positioned(
                  left: side < 0 ? -2 : null,
                  right: side > 0 ? -2 : null,
                  child: Opacity(
                    opacity: t < .4 ? (1 - t / .4) : 0,
                    child: Text(side < 0 ? '((' : '))',
                        style: T.h3.copyWith(color: C.olive, fontWeight: FontWeight.w800, letterSpacing: -3)),
                  ),
                ),
              Transform.rotate(
                angle: ring,
                alignment: Alignment.topCenter,
                child: const Icon(Icons.notifications_rounded, size: 38, color: C.orange),
              ),
            ]);
          },
        ),
      );
}
