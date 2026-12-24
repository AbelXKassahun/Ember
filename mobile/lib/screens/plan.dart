import 'package:flutter/material.dart';

import '../core/dates.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../ui/kit.dart';
import 'editors.dart';

/// The before-bed screen: line up tomorrow's tasks, see tomorrow's habits.
class PlanTomorrow extends StatelessWidget {
  const PlanTomorrow({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Store.i;
    final day = addDays(today(), 1);
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: s,
          builder: (context, _) {
            final tasks = s.tasksOn(day);
            final habits = s.dueOn(day);
            final left = s.tasksOn(today()).where((t) => !t.done).toList();
            final inbox = s.inbox;
            return Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 16, 0),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Tomorrow', style: T.h1),
                      const SizedBox(height: 2),
                      Text(longDate(day), style: T.small),
                    ]),
                  ),
                  RoundIconButton(Icons.close_rounded, onTap: () => Navigator.pop(context)),
                ]),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
                  physics: const BouncingScrollPhysics(),
                  children: [
                    for (var i = 0; i < tasks.length; i++)
                      Enter(
                        key: ValueKey(tasks[i].id),
                        delay: 40 * i,
                        child: _PlanRow(task: tasks[i], index: i + 1),
                      ),
                    Pressable(
                      onTap: () async {
                        final r = await Navigator.of(context).push(sheetRoute(TaskEditor(day: day)));
                        if (r is Task) s.saveTask(r);
                      },
                      child: SizedBox(
                        height: 64,
                        child: DottedCard(
                          radius: 20,
                          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                            const Icon(Icons.add_rounded, color: C.orange),
                            const SizedBox(width: 6),
                            Text(tasks.isEmpty ? 'Add your first task' : 'Add another', style: T.label.copyWith(color: C.orange)),
                          ]),
                        ),
                      ),
                    ),
                    if (left.isNotEmpty) ...[
                      const SizedBox(height: 26),
                      Row(children: [
                        const Expanded(child: Text('Not done today', style: T.h3)),
                        if (left.length > 1) Chip2('Move all', on: true, onTap: () => s.moveTasks(left, day)),
                      ]),
                      const SizedBox(height: 10),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final t in left) Chip2('+ ${t.title}', on: false, onTap: () => s.moveTasks([t], day)),
                      ]),
                    ],
                    if (inbox.isNotEmpty) ...[
                      const SizedBox(height: 26),
                      const Text('From your inbox', style: T.h3),
                      const SizedBox(height: 10),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final t in inbox) Chip2('+ ${t.title}', on: false, onTap: () => s.moveTasks([t], day)),
                      ]),
                    ],
                    if (habits.isNotEmpty) ...[
                      const SizedBox(height: 26),
                      Text('Habits tomorrow', style: T.h3),
                      const SizedBox(height: 10),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final h in habits)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(color: HabitColor.of(h.color).soft, borderRadius: BorderRadius.circular(16)),
                            child: Text(
                              '${h.emoji}  ${h.name}${h.reminder != null ? ' · ${Hm.tryParse(h.reminder)!.label}' : ''}',
                              style: T.small.copyWith(color: C.ink),
                            ),
                          ),
                      ]),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                child: PrimaryButton(
                  tasks.isEmpty ? 'Skip for tonight' : 'Good night 🌙',
                  color: tasks.isEmpty ? C.muted : C.brown,
                  onTap: () => Navigator.pop(context),
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }
}

class _PlanRow extends StatelessWidget {
  final Task task;
  final int index;
  const _PlanRow({required this.task, required this.index});

  @override
  Widget build(BuildContext context) {
    final col = HabitColor.of(task.color);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Pressable(
        onTap: () async {
          final r = await Navigator.of(context).push(sheetRoute(TaskEditor(task: task)));
          if (r is Task) Store.i.saveTask(r);
          if (r == 'delete') Store.i.deleteTask(task.id);
        },
        child: Box(
          padding: const EdgeInsets.all(14),
          radius: 20,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            EmojiTile(task.emoji, bg: col.soft, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(task.title, style: T.label),
                if (task.note.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(task.note, style: T.small, maxLines: 2, overflow: TextOverflow.ellipsis),
                ],
                if (task.time != null) ...[
                  const SizedBox(height: 6),
                  Row(children: [
                    Icon(task.remind ? Icons.notifications_active_rounded : Icons.schedule_rounded,
                        size: 14, color: task.remind ? C.orange : C.muted),
                    const SizedBox(width: 4),
                    Text(Hm.tryParse(task.time)!.label, style: T.tiny.copyWith(color: C.ink)),
                  ]),
                ],
              ]),
            ),
            Text('#$index', style: T.tiny),
          ]),
        ),
      ),
    );
  }
}
