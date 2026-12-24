import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../data/models.dart';
import '../data/store.dart';
import 'kit.dart';

/// Edit a task's steps: tick, rename, remove, and add more with Enter.
/// Writes straight into [task], which should be the editor's own copy.
class StepsEditor extends StatefulWidget {
  final Task task;
  const StepsEditor(this.task, {super.key});

  @override
  State<StepsEditor> createState() => StepsEditorState();
}

class StepsEditorState extends State<StepsEditor> {
  final _c = TextEditingController();
  final _focus = FocusNode();

  Task get t => widget.task;

  @override
  void dispose() {
    _c.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Adds what is typed. Editors call this on save too, so a half-typed step is not lost.
  void commit({bool again = false}) {
    final s = _c.text.trim();
    if (s.isEmpty) return;
    setState(() {
      t.subs.add(SubTask(id: newId(), title: s));
      t.done = false;
      _c.clear();
    });
    if (again) _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Label('Steps', trailing: t.subs.isEmpty ? null : Text('${t.subsDone} of ${t.subs.length} done', style: T.small)),
        for (final s in t.subs)
          _StepRow(
            key: ValueKey(s.id),
            step: s,
            onTick: () => setState(() {
              s.done = !s.done;
              t.done = t.subs.every((x) => x.done);
            }),
            onDelete: () => setState(() => t.subs.remove(s)),
          ),
        TextField(
          controller: _c,
          focusNode: _focus,
          onSubmitted: (_) => commit(again: true),
          textCapitalization: TextCapitalization.sentences,
          style: T.body,
          decoration: InputDecoration(
            hintText: 'Add a step',
            hintStyle: T.body.copyWith(color: C.muted),
            prefixIcon: const Icon(Icons.add_rounded, color: C.muted, size: 18),
            prefixIconConstraints: const BoxConstraints(minWidth: 28),
            border: InputBorder.none,
            isDense: true,
          ),
        ),
      ]);
}

class _StepRow extends StatefulWidget {
  final SubTask step;
  final VoidCallback onTick, onDelete;
  const _StepRow({super.key, required this.step, required this.onTick, required this.onDelete});

  @override
  State<_StepRow> createState() => _StepRowState();
}

class _StepRowState extends State<_StepRow> {
  late final _c = TextEditingController(text: widget.step.title);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.step;
    return Row(
      children: [
        Pressable(
          onTap: widget.onTick,
          scale: .85,
          child: CheckCircle(checked: s.done, size: 18),
        ),
        Expanded(
          child: TextField(
            controller: _c,
            onChanged: (v) => s.title = v.trim(),
            style: T.body.copyWith(
              color: s.done ? C.muted : C.ink,
              decoration: s.done ? TextDecoration.lineThrough : null,
            ),
            decoration: const InputDecoration(border: InputBorder.none, isDense: true),
          ),
        ),
        Tooltip(
          message: 'Remove step',
          child: RoundIconButton(
            Icons.close_rounded,
            onTap: widget.onDelete,
            bg: Colors.transparent,
            fg: C.muted,
            size: 32,
          ),
        ),
      ],
    );
  }
}

/// A task's steps as a list you can tick, outside the editor.
class StepTicks extends StatelessWidget {
  final Task task;
  const StepTicks(this.task, {super.key});

  @override
  Widget build(BuildContext context) => Column(children: [
        for (final s in task.subs)
          Pressable(
            scale: .98,
            onTap: () => Store.i.toggleSub(task, s),
            child: Row(children: [
              CheckCircle(checked: s.done, size: 18),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  s.title,
                  style: T.body.copyWith(
                    fontSize: 14,
                    color: s.done ? C.muted : C.ink,
                    decoration: s.done ? TextDecoration.lineThrough : null,
                    decorationColor: C.muted,
                  ),
                ),
              ),
            ]),
          ),
      ]);
}
