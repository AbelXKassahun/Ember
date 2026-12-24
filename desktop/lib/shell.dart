import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:ember/core/dates.dart';
import 'package:ember/core/theme.dart';
import 'package:ember/data/models.dart';
import 'package:ember/data/store.dart';
import 'package:ember/data/sync.dart';
import 'package:ember/screens/progress.dart';
import 'package:ember/screens/quit.dart';
import 'package:ember/screens/settings.dart';
import 'package:ember/screens/shell.dart' show addHabit;
import 'package:ember/screens/today.dart';
import 'package:ember/ui/kit.dart';
import 'package:ember/ui/mark.dart';
import 'demo.dart';
import 'reminders.dart';
import 'task_dialog.dart';
import 'week.dart';

/// The desktop app: a rail on the left, then the week planner or the habits.
class DesktopShell extends StatefulWidget {
  const DesktopShell({super.key});

  @override
  State<DesktopShell> createState() => _DesktopShellState();
}

class _DesktopShellState extends State<DesktopShell> {
  int tab = 0;
  bool _habitsSeen = false;
  final _week = GlobalKey<WeekPageState>();

  @override
  void initState() {
    super.initState();
    if (!Store.i.loaded) _load();
    Reminders.start();
  }

  Future<void> _load() async {
    await Store.i.load();
    // The demo starts fresh each time, in its own file (see disk.dart).
    if (const bool.fromEnvironment('DEMO') && mounted) {
      setState(() {
        Store.i.seedDemo();
        seedWeek(Store.i, today());
      });
    } else {
      Sync.i.start();
    }
  }

  @override
  void dispose() {
    Reminders.stop();
    super.dispose();
  }

  void _go(int i) => setState(() {
        tab = i;
        if (i == 1) _habitsSeen = true;
      });

  void _quickAdd() {
    _go(0);
    WidgetsBinding.instance.addPostFrameCallback((_) => _week.currentState?.quickFocus.requestFocus());
  }

  Future<void> _search() async {
    final t = await showDialog<Task>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: .6),
      builder: (_) => const _Search(),
    );
    if (t == null || !mounted) return;
    _go(0);
    if (!t.inInbox) _week.currentState?.goTo(parseKey(t.date));
    await openTask(context, t);
  }

  void _settings() => showDialog(
        context: context,
        barrierColor: Colors.black.withValues(alpha: .6),
        builder: (_) => Dialog(
          clipBehavior: Clip.antiAlias,
          backgroundColor: C.bg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28), side: const BorderSide(color: C.line)),
          child: const SizedBox(width: 460, height: 560, child: MouseDrag(child: SettingsScreen())),
        ),
      );

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.keyN, control: true): _quickAdd,
          const SingleActivator(LogicalKeyboardKey.keyF, control: true): _search,
          const SingleActivator(LogicalKeyboardKey.digit1, control: true): () => _go(0),
          const SingleActivator(LogicalKeyboardKey.digit2, control: true): () => _go(1),
          const SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true): () => _week.currentState?.step(-1),
          const SingleActivator(LogicalKeyboardKey.arrowRight, alt: true): () => _week.currentState?.step(1),
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            body: ListenableBuilder(
              listenable: Store.i,
              builder: (_, child) => Store.i.loaded ? child! : const Center(child: AppMark(size: 80)),
              child: Row(children: [
                _rail(),
                Expanded(
                  child: IndexedStack(index: tab, children: [
                    WeekPage(key: _week),
                    if (_habitsSeen) TickerMode(enabled: tab == 1, child: const HabitsPage()) else const SizedBox(),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      );

  Widget _rail() => Container(
        width: 68,
        decoration: const BoxDecoration(border: Border(right: BorderSide(color: C.line))),
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Column(children: [
          const AppMark(size: 30),
          const SizedBox(height: 28),
          _RailButton(Icons.calendar_view_week_rounded, 'Week', on: tab == 0, onTap: () => _go(0)),
          _RailButton(Icons.local_fire_department_rounded, 'Habits', on: tab == 1, onTap: () => _go(1)),
          const Spacer(),
          _RailButton(Icons.search_rounded, 'Search (Ctrl+F)', onTap: _search),
          _RailButton(Icons.tune_rounded, 'Settings', onTap: _settings),
        ]),
      );
}

class _RailButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool on;
  final VoidCallback onTap;
  const _RailButton(this.icon, this.label, {this.on = false, required this.onTap});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Tooltip(
          message: label,
          child: RoundIconButton(icon,
              onTap: onTap, bg: on ? C.orange : Colors.transparent, fg: on ? C.onOrange : C.muted, size: 46),
        ),
      );
}

/// Lets the phone screens' wheels and lists be dragged with a mouse.
class MouseDrag extends StatelessWidget {
  final Widget child;
  const MouseDrag({super.key, required this.child});

  @override
  Widget build(BuildContext context) => ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(dragDevices: PointerDeviceKind.values.toSet()),
        child: child,
      );
}

/// The phone's Today and Progress screens, side by side.
class HabitsPage extends StatefulWidget {
  const HabitsPage({super.key});

  @override
  State<HabitsPage> createState() => _HabitsPageState();
}

class _HabitsPageState extends State<HabitsPage> {
  final _left = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) => Center(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
            child: Row(children: [
              const Expanded(child: Text('Habits', style: T.h1)),
              Chip2('New habit', on: true, onTap: () => addHabit(_left.currentContext!)),
              const SizedBox(width: 8),
              Chip2('Quit a habit', on: false, onTap: () => addQuit(_left.currentContext!)),
            ]),
          ),
          Expanded(
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              _pane(const Today(), _left),
              const SizedBox(width: 12),
              _pane(const Progress(), null),
            ]),
          ),
        ]),
      );

  /// A phone-wide box with its own page stack, so editors open inside it and stay narrow.
  Widget _pane(Widget screen, GlobalKey<NavigatorState>? key) => Flexible(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: ClipRect(
            child: MouseDrag(
              child: Navigator(
                key: key,
                onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => Scaffold(body: screen)),
              ),
            ),
          ),
        ),
      );
}

class _Search extends StatefulWidget {
  const _Search();

  @override
  State<_Search> createState() => _SearchState();
}

class _SearchState extends State<_Search> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  List<Task> get _hits {
    final q = _c.text.trim().toLowerCase();
    if (q.isEmpty) return const [];
    bool has(String s) => s.toLowerCase().contains(q);
    return (Store.i.tasks.where((t) => has(t.title) || has(t.note) || t.subs.any((s) => has(s.title))).toList()
          ..sort((a, b) => b.date.compareTo(a.date)))
        .take(30)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final hits = _hits;
    return Dialog(
      alignment: const Alignment(0, -.5),
      backgroundColor: C.bg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28), side: const BorderSide(color: C.line)),
      child: SizedBox(
        width: 520,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Field(_c, hint: 'Search tasks and steps', autofocus: true, onChanged: (_) => setState(() {}),
                onSubmitted: (_) => hits.isEmpty ? null : Navigator.pop(context, hits.first)),
            if (_c.text.trim().isNotEmpty && hits.isEmpty)
              const Padding(padding: EdgeInsets.all(18), child: Text('No tasks match.', style: T.small)),
            if (hits.isNotEmpty)
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 360),
                child: ListView(shrinkWrap: true, padding: const EdgeInsets.only(top: 8), children: [
                  for (final t in hits)
                    Pressable(
                      scale: .98,
                      onTap: () => Navigator.pop(context, t),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                        child: Row(children: [
                          EmojiTile(t.emoji, bg: HabitColor.of(t.color).soft, size: 34),
                          const SizedBox(width: 12),
                          Expanded(child: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.label)),
                          Text(
                              t.inInbox
                                  ? 'Inbox'
                                  : '${parseKey(t.date).day} ${monthShort[parseKey(t.date).month - 1]}${t.done ? ', done' : ''}',
                              style: T.small),
                        ]),
                      ),
                    ),
                ]),
              ),
          ]),
        ),
      ),
    );
  }
}
