
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/dates.dart';
import '../core/theme.dart';
import '../data/bridge.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../ui/kit.dart';
import 'editors.dart';
import 'habit_detail.dart';
import 'plan.dart';
import 'progress.dart';
import 'quit.dart';
import 'today.dart';
import 'week.dart';

/// Holds the three tabs, the floating nav and the + button.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;
  bool fabOpen = false;

  @override
  void initState() {
    super.initState();
    LaunchActions.pending.addListener(_onAction);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final a = await Bridge.takeLaunchAction();
      if (a != null) LaunchActions.push(a);
      _onAction();
    });
  }

  @override
  void dispose() {
    LaunchActions.pending.removeListener(_onAction);
    super.dispose();
  }

  void _onAction() {
    final a = LaunchActions.take();
    if (a == null || !mounted) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    switch (a) {
      case 'addTask':
        addTask(context);
      case 'addHabit':
        addHabit(context);
      case 'addQuit':
        addQuit(context);
      case 'plan':
        Navigator.of(context).push(sheetRoute(const PlanTomorrow()));
      case 'progress':
        setState(() => tab = 2);
      case 'today':
        setState(() => tab = 0);
      default:
        // "habit:<id>" from a card on the Habit commits widget.
        if (a.startsWith('habit:')) {
          final id = a.substring(6);
          if (Store.i.habits.any((h) => h.id == id)) {
            Navigator.of(context).push(fadeRoute(HabitDetail(id: id)));
          }
        }
        // "quit:<id>" opens a quit.
        if (a.startsWith('quit:')) {
          final id = a.substring(5);
          if (Store.i.quits.any((q) => q.id == id)) {
            Navigator.of(context).push(fadeRoute(QuitDetail(id: id)));
          }
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      body: Stack(children: [
        Positioned.fill(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 420),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, a) => FadeTransition(
              opacity: a,
              child: SlideTransition(
                position: Tween(begin: const Offset(0, .03), end: Offset.zero).animate(a),
                child: child,
              ),
            ),
            child: switch (tab) {
              0 => const Today(key: ValueKey('today')),
              1 => const WeekPlan(key: ValueKey('week')),
              _ => const Progress(key: ValueKey('progress')),
            },
          ),
        ),
        // Fade behind the status bar, so scrolled content doesn't run under the clock.
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: MediaQuery.paddingOf(context).top + 14,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [C.bg, C.bg.withValues(alpha: .92), C.bg.withValues(alpha: 0)],
                  stops: const [0, .7, 1],
                ),
              ),
            ),
          ),
        ),
        // Scrim when the + menu is open.
        IgnorePointer(
          ignoring: !fabOpen,
          child: GestureDetector(
            onTap: () => setState(() => fabOpen = false),
            child: AnimatedContainer(
              duration: M.mid,
              color: fabOpen ? C.bg.withValues(alpha: .85) : Colors.transparent,
            ),
          ),
        ),
        Positioned(
          left: 20,
          bottom: bottom + 16,
          child: _Nav(tab: tab, onTab: (i) => setState(() => tab = i)),
        ),
        Positioned(
          right: 20,
          bottom: bottom + 16,
          child: _Fab(
            open: fabOpen,
            onToggle: () => setState(() => fabOpen = !fabOpen),
            onHabit: () {
              setState(() => fabOpen = false);
              addHabit(context);
            },
            onTask: () {
              setState(() => fabOpen = false);
              addTask(context);
            },
            onPlan: () {
              setState(() => fabOpen = false);
              Navigator.of(context).push(sheetRoute(const PlanTomorrow()));
            },
            onQuit: () {
              setState(() => fabOpen = false);
              addQuit(context);
            },
          ),
        ),
      ]),
    );
  }
}

Future<void> addHabit(BuildContext context) async {
  final r = await Navigator.of(context).push(sheetRoute(const HabitEditor()));
  if (r is Habit) Store.i.saveHabit(r);
}

Future<void> addTask(BuildContext context, [DateTime? day]) async {
  final r = await Navigator.of(context).push(sheetRoute(TaskEditor(day: day)));
  if (r is Task) Store.i.saveTask(r);
}

class _Nav extends StatelessWidget {
  final int tab;
  final ValueChanged<int> onTab;
  const _Nav({required this.tab, required this.onTab});

  @override
  Widget build(BuildContext context) {
    const icons = [Icons.wb_sunny_rounded, Icons.calendar_view_week_rounded, Icons.insights_rounded];
    return Container(
      height: 60,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: C.line, width: 1.5),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .5), blurRadius: 24, offset: const Offset(0, 8))],
      ),
      child: Stack(children: [
        AnimatedPositioned(
          duration: M.mid,
          curve: Curves.easeOutBack,
          left: tab * 56.0,
          top: 0,
          bottom: 0,
          child: Container(width: 48, decoration: const BoxDecoration(color: C.orange, shape: BoxShape.circle)),
        ),
        Row(children: [
          for (var i = 0; i < icons.length; i++)
            Padding(
              padding: EdgeInsets.only(right: i == icons.length - 1 ? 0 : 8),
              child: Pressable(
                scale: .8,
                onTap: () => onTab(i),
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: AnimatedSwitcher(
                    duration: M.fast,
                    child: Icon(icons[i], key: ValueKey(tab == i), color: tab == i ? C.onOrange : C.muted, size: 22),
                  ),
                ),
              ),
            ),
        ]),
      ]),
    );
  }
}

/// The + that fans out into Task / Habit / Quit / Plan tomorrow.
class _Fab extends StatelessWidget {
  final bool open;
  final VoidCallback onToggle, onHabit, onTask, onPlan, onQuit;
  const _Fab(
      {required this.open,
      required this.onToggle,
      required this.onHabit,
      required this.onTask,
      required this.onPlan,
      required this.onQuit});

  Widget _item(int i, String text, IconData icon, VoidCallback onTap) {
    return AnimatedSlide(
      duration: Duration(milliseconds: 260 + i * 60),
      curve: open ? Curves.easeOutBack : Curves.easeInCubic,
      offset: open ? Offset.zero : const Offset(0, .6),
      child: AnimatedOpacity(
        duration: Duration(milliseconds: 180 + i * 50),
        opacity: open ? 1 : 0,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Pressable(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 18, 12),
              decoration: BoxDecoration(
                color: C.card,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: C.line),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .5), blurRadius: 16, offset: const Offset(0, 6))],
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, size: 18, color: C.orange),
                const SizedBox(width: 8),
                Text(text, style: T.label),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
      IgnorePointer(
        ignoring: !open,
        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          _item(3, 'Plan tomorrow', Icons.nightlight_round, onPlan),
          _item(2, 'Quit a habit', Icons.hourglass_bottom_rounded, onQuit),
          _item(1, 'New habit', Icons.local_fire_department_rounded, onHabit),
          _item(0, 'New task', Icons.check_circle_outline_rounded, onTask),
        ]),
      ),
      Pressable(
        scale: .85,
        onTap: () {
          HapticFeedback.lightImpact();
          onToggle();
        },
        child: Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            color: C.raised,
            shape: BoxShape.circle,
            border: Border.all(color: C.line, width: 1.5),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .5), blurRadius: 18, offset: const Offset(0, 8))],
          ),
          child: AnimatedRotation(
            duration: M.mid,
            curve: Curves.easeOutBack,
            turns: open ? .125 : 0,
            child: const Icon(Icons.add_rounded, color: C.ink, size: 30),
          ),
        ),
      ),
    ]);
  }
}

String dayTitle(DateTime d) {
  final t = today();
  if (sameDay(d, t)) return 'Today';
  if (sameDay(d, addDays(t, 1))) return 'Tomorrow';
  if (sameDay(d, addDays(t, -1))) return 'Yesterday';
  return '${weekdayShort[d.weekday - 1]} ${d.day}';
}
