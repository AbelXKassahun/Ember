import 'package:ember/data/models.dart';
import 'package:ember/ui/task_card.dart';
import 'package:flutter/material.dart';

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
