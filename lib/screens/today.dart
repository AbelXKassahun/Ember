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
        backgroundColor: C.ink,
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 90),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: Text('Task removed', style: T.label.copyWith(color: Colors.white)),
        action: SnackBarAction(label: 'Undo', textColor: C.peach, onPressed: () => s.saveTask(t)),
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
                  // Greeting + Momo.
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${greeting()}${name.isEmpty ? '' : ', $name'}', style: T.h2.copyWith(fontSize: 26)),
                        const SizedBox(height: 4),
                        Text(longDate(DateTime.now()), style: T.small),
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
                            decoration: BoxDecoration(color: C.ink, borderRadius: BorderRadius.circular(14)),
                            child: Text(bubble ?? '', style: T.small.copyWith(color: Colors.white)),
                          ),
                        ),
                      ),
                    ]),
                  ]),
                  const SizedBox(height: 18),
                  WeekStrip(selected: day, onPick: (d) => setState(() => day = d), progressOf: s.progress),
                  const SizedBox(height: 16),
                  _HeroCard(day: day),
                  if (habits.isNotEmpty) SectionTitle('Daily routine', trailing: dayTitle(day)),
                  for (var i = 0; i < habits.length; i++)
                    Enter(
                      key: ValueKey('h${habits[i].id}${keyOf(day)}'),
                      delay: 30 * i,
                      child: RoutineRow(
                        emoji: habits[i].emoji,
                        title: habits[i].name,
                        color: HabitColor.of(habits[i].color),
                        subtitle: HabitSubtitle(
                          streak: habits[i].currentStreak(),
                          slipping: habits[i].slipping(),
                          fallback: habits[i].frequencyLabel,
                        ),
                        time: habits[i].reminder,
                        done: habits[i].isDone(day),
                        canCheck: canCheck,
                        first: i == 0,
                        last: i == habits.length - 1,
                        heroTag: sameDay(day, now) ? 'habit-${habits[i].id}' : null,
                        onCheck: () => _toggleHabit(habits[i]),
                        onTap: () => Navigator.of(context).push(fadeRoute(HabitDetail(id: habits[i].id))),
                      ),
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

/// The peach card. In the evening it asks you to plan tomorrow.
/// Otherwise it shows how the day is going.
class _HeroCard extends StatelessWidget {
  final DateTime day;
  const _HeroCard({required this.day});

  @override
  Widget build(BuildContext context) {
    final s = Store.i;
    final now = DateTime.now();
    final plan = Hm.tryParse(s.settings.planTime) ?? const Hm(21, 30);
    final evening = Hm.now().minutes >= plan.minutes - 90 || now.hour >= 20;
    final tomorrowEmpty = s.tasksOn(addDays(today(), 1)).isEmpty;
    final isToday = sameDay(day, today());

    Widget child;
    if (isToday && evening && tomorrowEmpty) {
      child = _card(
        key: 'plan',
        title: 'Plan tomorrow',
        text: 'Set up tomorrow before\nyou sleep. Momo will remind you.',
        button: 'Plan now',
        art: const _Bell(),
        onTap: () => Navigator.of(context).push(sheetRoute(const PlanTomorrow())),
      );
    } else {
      final (done, total) = s.score(day);
      final p = total == 0 ? 0.0 : done / total;
      final perfect = total > 0 && done == total;
      child = _card(
        key: 'progress-${keyOf(day)}',
        title: perfect ? 'Perfect day!' : (total == 0 ? 'A quiet day' : '$done of $total done'),
        text: perfect
            ? 'Everything ticked off.\nKeep the flame going.'
            : (total == 0 ? 'Nothing planned. Add a task?' : 'Day streak: ${s.dayStreak()} 🔥\nHalf a day keeps it alive.'),
        button: total == 0 ? 'Add task' : null,
        onTap: total == 0 ? () => addTask(context, day) : null,
        art: perfect
            ? const Panda(size: 92, mood: Mood.celebrate)
            : Ring(
                value: p,
                size: 84,
                stroke: 12,
                child: Text('${(p * 100).round()}%', style: T.label.copyWith(fontWeight: FontWeight.w800)),
              ),
      );
    }
    return AnimatedSwitcher(
      duration: M.slow,
      switchInCurve: Curves.easeOutBack,
      transitionBuilder: (c, a) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween(begin: .94, end: 1.0).animate(a), child: c),
      ),
      child: child,
    );
  }

  Widget _card({
    required String key,
    required String title,
    required String text,
    String? button,
    VoidCallback? onTap,
    required Widget art,
  }) =>
      Container(
        key: ValueKey(key),
        padding: const EdgeInsets.fromLTRB(20, 18, 14, 18),
        decoration: BoxDecoration(color: C.peach, borderRadius: BorderRadius.circular(26)),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: T.h3),
              const SizedBox(height: 4),
              Text(text, style: T.small.copyWith(color: C.ink.withValues(alpha: .65), height: 1.35)),
              if (button != null) ...[
                const SizedBox(height: 12),
                Pressable(
                  onTap: onTap,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                    decoration: BoxDecoration(color: C.brown, borderRadius: BorderRadius.circular(20)),
                    child: Text(button, style: T.button.copyWith(fontSize: 13)),
                  ),
                ),
              ],
            ]),
          ),
          art,
        ]),
      );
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
        width: 96,
        height: 88,
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, _) {
            final t = _c.value;
            // Ring hard for the first 40%, then rest.
            final ring = t < .4 ? sin(t / .4 * pi * 6) * (1 - t / .4) * .35 : 0.0;
            return Stack(alignment: Alignment.center, children: [
              for (final side in [-1.0, 1.0])
                Positioned(
                  left: side < 0 ? 4 : null,
                  right: side > 0 ? 4 : null,
                  child: Opacity(
                    opacity: t < .4 ? (1 - t / .4) : 0,
                    child: Text(side < 0 ? '((' : '))',
                        style: T.h3.copyWith(color: C.olive, fontWeight: FontWeight.w800, letterSpacing: -3)),
                  ),
                ),
              Transform.rotate(
                angle: ring,
                alignment: Alignment.topCenter,
                child: const Icon(Icons.notifications_rounded, size: 64, color: C.orange),
              ),
            ]);
          },
        ),
      );
}
