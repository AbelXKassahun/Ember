import 'package:flutter/material.dart';

import 'package:ember/core/dates.dart';
import 'package:ember/core/theme.dart';
import 'package:ember/data/models.dart';
import 'package:ember/data/store.dart';
import 'package:ember/ui/charts.dart';
import 'package:ember/ui/kit.dart';
import 'package:ember/ui/task_card.dart';
import 'cards.dart';
import 'task_dialog.dart';

/// Left of the calendar: today at a glance, what is left over, and the inbox.
class SidePanel extends StatelessWidget {
  /// Today. Passed in, so the panel redraws with the calendar and rolls over at midnight.
  final DateTime now;
  const SidePanel({super.key, required this.now});

  Store get s => Store.i;

  void _move(BuildContext context, List<Task> list, DateTime day, String where) {
    final undo = s.moveTasks(list, day);
    toast(context, '${list.length} ${list.length == 1 ? 'task' : 'tasks'} moved to $where', undo: undo);
  }

  @override
  Widget build(BuildContext context) {
    final tasks = s.tasksOn(now);
    final open = tasks.where((t) => !t.done).toList();
    final habits = s.dueOn(now);
    final late = s.late;
    final inbox = s.inbox;
    return SizedBox(
      width: 268,
      child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        Box(
          padding: const EdgeInsets.all(16),
          radius: 22,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Today', style: T.h3),
                  const SizedBox(height: 2),
                  Text(tasks.isEmpty ? 'No tasks yet' : '${tasks.length - open.length} of ${tasks.length} tasks done',
                      style: T.small),
                ]),
              ),
              Ring(value: tasks.isEmpty ? 0 : 1 - open.length / tasks.length, size: 40, stroke: 6),
            ]),
            if (habits.isNotEmpty) ...[
              const SizedBox(height: 14),
              Wrap(spacing: 8, runSpacing: 8, children: [for (final h in habits) _HabitDot(h)]),
            ],
            if (open.isNotEmpty) ...[
              const SizedBox(height: 14),
              _MoveButton('Move ${open.length} left to tomorrow', () => _move(context, open, addDays(now, 1), 'tomorrow')),
            ],
          ]),
        ),
        if (late.isNotEmpty) ...[
          _Head('Not finished', late.length),
          for (final t in late) _Item(t, showDay: true),
          _MoveButton('Move all to today', () => _move(context, late, now, 'today')),
        ],
        _Head('Inbox', inbox.length),
        DragTarget<Task>(
          onWillAcceptWithDetails: (d) => !d.data.inInbox,
          onAcceptWithDetails: (d) => s.placeTask(d.data, null),
          builder: (_, over, _) => AnimatedContainer(
            duration: M.fast,
            constraints: const BoxConstraints(minHeight: 90),
            decoration: BoxDecoration(
              color: over.isEmpty ? Colors.transparent : C.peachSoft,
              borderRadius: BorderRadius.circular(16),
              border: inbox.isEmpty || over.isNotEmpty ? Border.all(color: over.isEmpty ? C.line : C.orange) : null,
            ),
            child: inbox.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text('Tasks with no day land here. Drag them onto the week when you know when.', style: T.small),
                  )
                : Column(children: [for (final t in inbox) _Item(t)]),
          ),
        ),
      ]),
    );
  }
}

class _Head extends StatelessWidget {
  final String text;
  final int count;
  const _Head(this.text, this.count);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
        child: Row(children: [
          Text(text, style: T.h3.copyWith(fontSize: 15)),
          const SizedBox(width: 8),
          if (count > 0) Text('$count', style: T.small),
        ]),
      );
}

class _MoveButton extends StatelessWidget {
  final String text;
  final VoidCallback onTap;
  const _MoveButton(this.text, this.onTap);

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        scale: .97,
        child: Container(
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: C.raised, borderRadius: BorderRadius.circular(19)),
          child: Text(text, style: T.label.copyWith(fontSize: 13)),
        ),
      );
}

/// A habit due today. Click to tick it.
class _HabitDot extends StatelessWidget {
  final Habit h;
  const _HabitDot(this.h);

  @override
  Widget build(BuildContext context) {
    final n = h.count(today());
    return Tooltip(
      message: h.perDay > 1 ? '${h.name}, $n of ${h.perDay}' : (n > 0 ? '${h.name}, done' : h.name),
      child: Pressable(
        scale: .85,
        onTap: () => Store.i.toggleHabit(h, today()),
        child: SizedBox.square(
          dimension: 40,
          child: Stack(alignment: Alignment.center, children: [
            Ring(value: n / h.perDay, size: 40, stroke: 3, color: HabitColor.of(h.color).strong),
            Text(h.emoji, style: const TextStyle(fontSize: 16)),
          ]),
        ),
      ),
    );
  }
}

/// A task in the panel. Opens its steps in place, and drags onto the week.
class _Item extends StatefulWidget {
  final Task t;
  final bool showDay;
  _Item(this.t, {this.showDay = false}) : super(key: ValueKey(t.id));

  @override
  State<_Item> createState() => _ItemState();
}

class _ItemState extends State<_Item> {
  bool open = false;

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final color = HabitColor.of(t.color).strong;
    final day = widget.showDay ? parseKey(t.date) : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DragTask(
        task: t,
        size: const Size(150, 56),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: () => openTask(context, t),
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 9, 8, 9),
              decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(14)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Tick(on: t.done, color: color, label: 'Done: ${t.title}', onTap: () => Store.i.toggleTask(t)),
                  const SizedBox(width: 6),
                  Expanded(child: Text(t.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.label.copyWith(fontSize: 13.5))),
                  if (day != null) Text('${weekdayShort[day.weekday - 1]} ${day.day}', style: T.tiny),
                  if (t.subs.isNotEmpty)
                    MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => setState(() => open = !open),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Row(children: [
                            Text('${t.subsDone}/${t.subs.length}', style: T.tiny),
                            AnimatedRotation(
                              duration: M.fast,
                              turns: open ? .5 : 0,
                              child: const Icon(Icons.expand_more_rounded, size: 18, color: C.muted),
                            ),
                          ]),
                        ),
                      ),
                    ),
                ]),
                if (open)
                  Padding(
                    padding: const EdgeInsets.only(left: 26, top: 6),
                    child: Column(children: [for (final s in t.subs) StepLine(task: t, step: s, color: C.ink)]),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
