import 'package:flutter/material.dart';

import 'package:ember/core/dates.dart';
import 'package:ember/core/theme.dart';
import 'package:ember/data/models.dart';
import 'quick_add.dart';
import 'package:ember/data/store.dart';

/// The pointer's height on screen while a task is dragged, or null. The calendar scrolls near its edges.
final dragY = ValueNotifier<double?>(null);

/// Wraps a card so it can be dragged onto the calendar or the inbox.
class DragTask extends StatelessWidget {
  final Task task;
  final Size size;
  final Widget child;
  const DragTask({super.key, required this.task, required this.size, required this.child});

  @override
  Widget build(BuildContext context) => Draggable<Task>(
        data: task,
        maxSimultaneousDrags: 1,
        onDragUpdate: (d) => dragY.value = d.globalPosition.dy,
        onDragEnd: (_) => dragY.value = null,
        feedback: Material(
          type: MaterialType.transparency,
          child: Opacity(
            opacity: .92,
            child: SizedBox.fromSize(size: size, child: TaskCard(task: task, height: size.height, width: size.width)),
          ),
        ),
        childWhenDragging: Opacity(opacity: .25, child: child),
        child: child,
      );
}

/// Small round tick, drawn in one flat color so it reads on any card.
class Tick extends StatelessWidget {
  final bool on;
  final Color color;
  final double size;
  final VoidCallback onTap;
  final String label;
  const Tick({super.key, required this.on, required this.color, required this.onTap, required this.label, this.size = 16});

  @override
  Widget build(BuildContext context) => Semantics(
        label: label,
        checked: on,
        button: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(3),
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: on ? color : Colors.transparent,
                  border: Border.all(color: color, width: 1.6),
                ),
                child: on
                    ? Icon(Icons.check_rounded, size: size - 5, color: color.computeLuminance() > .3 ? C.onOrange : C.ink)
                    : null,
              ),
            ),
          ),
        ),
      );
}

/// Thin bar for "2 of 4 steps".
class StepBar extends StatelessWidget {
  final Task task;
  final Color color;
  const StepBar(this.task, {super.key, required this.color});

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(2),
        child: LinearProgressIndicator(
          value: task.subsDone / task.subs.length,
          minHeight: 4,
          color: color,
          backgroundColor: color.withValues(alpha: .22),
        ),
      );
}

/// One task as a filled color block. Shows as much as its height allows:
/// title, then time, then steps.
class TaskCard extends StatelessWidget {
  final Task task;
  final double height, width;
  final VoidCallback? onTap;
  const TaskCard({super.key, required this.task, required this.height, required this.width, this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = task;
    final col = HabitColor.of(t.color);
    final bg = t.done ? Color.alphaBlend(col.soft.withValues(alpha: .6), C.card) : col.strong;
    final fg = t.done ? C.muted : C.onOrange;
    final small = height < 40;
    final time = Hm.tryParse(t.time);
    final pad = height < 54 ? 3.0 : 8.0;

    // Room left for steps, after the title, time and bar.
    final room = height - pad * 2 - 18 - (time == null ? 0 : 15) - 22;
    final lines = t.subs.isEmpty ? 0 : (room / 20).floor().clamp(0, t.subs.length);

    return MouseRegion(
      cursor: onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: width,
          height: height,
          padding: EdgeInsets.fromLTRB(small ? 8 : 10, pad, 5, pad),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(small ? 9 : 14)),
          // Cuts off quietly when a card is short.
          child: SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Text(
                    t.title,
                    maxLines: height >= 74 && lines == 0 ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.label.copyWith(
                      fontSize: 13,
                      height: 1.3,
                      fontWeight: FontWeight.w700,
                      color: fg,
                      decoration: t.done ? TextDecoration.lineThrough : null,
                      decorationColor: fg,
                    ),
                  ),
                ),
                if (width > 64) Tick(on: t.done, color: fg, size: 14, label: 'Done: ${t.title}', onTap: () => Store.i.toggleTask(t)),
              ]),
              if (time != null && !small)
                Padding(
                  padding: const EdgeInsets.only(right: 5),
                  child: Text(
                    '${time.label}${t.mins == 60 ? '' : ' · ${minsLabel(t.mins)}'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.tiny.copyWith(color: fg.withValues(alpha: .75), height: 1.3),
                  ),
                ),
              if (t.subs.isNotEmpty && !small && height >= 54) ...[
                const SizedBox(height: 5),
                Padding(
                  padding: const EdgeInsets.only(right: 7),
                  child: Row(children: [
                    Expanded(child: StepBar(t, color: fg)),
                    const SizedBox(width: 6),
                    // The count tells you when some steps don't fit on the card.
                    Text('${t.subsDone}/${t.subs.length}', style: T.tiny.copyWith(color: fg, fontSize: 10.5, height: 1.2)),
                  ]),
                ),
                const SizedBox(height: 4),
                for (final s in t.subs.take(lines)) StepLine(task: t, step: s, color: fg),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

/// One step with its own tick.
class StepLine extends StatelessWidget {
  final Task task;
  final SubTask step;
  final Color color;
  const StepLine({super.key, required this.task, required this.step, required this.color});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 20,
        child: Row(children: [
          Tick(on: step.done, color: color, size: 11, label: 'Step done: ${step.title}', onTap: () => Store.i.toggleSub(task, step)),
          const SizedBox(width: 3),
          Expanded(
            child: Text(
              step.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: T.tiny.copyWith(
                fontSize: 11.5,
                color: color,
                decoration: step.done ? TextDecoration.lineThrough : null,
                decorationColor: color,
              ),
            ),
          ),
        ]),
      );
}
