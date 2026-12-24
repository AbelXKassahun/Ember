import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:ember/core/dates.dart';
import 'package:ember/core/theme.dart';
import 'package:ember/data/models.dart';
import 'quick_add.dart';
import 'package:ember/data/store.dart';
import 'package:ember/screens/editors.dart';
import 'package:ember/ui/emoji_picker.dart';
import 'package:ember/ui/kit.dart';

/// Opens a task. However you close it, changes are kept. A new task with no title is dropped.
Future<void> openTask(BuildContext context, Task task) async {
  final t = task.copy();
  final r = await showDialog<String>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: .6),
    builder: (_) => TaskDialog(t),
  );
  if (r == 'delete') {
    if (!Store.i.tasks.any((x) => x.id == t.id)) return;
    Store.i.deleteTask(t.id);
    if (context.mounted) toast(context, 'Task removed', undo: () => Store.i.saveTask(t));
  } else if (t.title.isNotEmpty) {
    Store.i.saveTask(t);
  }
}

void toast(BuildContext context, String text, {VoidCallback? undo}) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      width: 380,
      duration: const Duration(seconds: 6),
      persist: false,
      backgroundColor: C.raised,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      content: Text(text, style: T.label),
      action: undo == null ? null : SnackBarAction(label: 'Undo', textColor: C.orange, onPressed: undo),
    ),
  );

class TaskDialog extends StatefulWidget {
  /// A copy. The dialog writes into it as you type.
  final Task task;
  const TaskDialog(this.task, {super.key});

  @override
  State<TaskDialog> createState() => _TaskDialogState();
}

class _TaskDialogState extends State<TaskDialog> {
  Task get t => widget.task;
  late final _title = TextEditingController(text: t.title);
  late final _note = TextEditingController(text: t.note);
  late final _time = TextEditingController(text: Hm.tryParse(t.time)?.label ?? '');
  final _step = TextEditingController();
  final _stepFocus = FocusNode();
  bool _badTime = false;

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    _time.dispose();
    _step.dispose();
    _stepFocus.dispose();
    super.dispose();
  }

  void _close() {
    _addStep();
    Navigator.pop(context);
  }

  void _addStep() {
    final s = _step.text.trim();
    if (s.isEmpty) return;
    setState(() {
      t.subs.add(SubTask(id: newId(), title: s));
      t.done = false;
      _step.clear();
    });
    _stepFocus.requestFocus();
  }

  void _setDay(DateTime? d) => setState(() {
    t.date = d == null ? '' : keyOf(d);
    if (d == null) {
      t.time = null;
      _time.clear();
      _badTime = false;
    }
  });

  void _readTime(String s) => setState(() {
    final h = parseTime(s);
    _badTime = s.trim().isNotEmpty && h == null;
    if (_badTime) return;
    t.time = h?.key;
    if (h != null && t.inInbox) t.date = keyOf(today());
  });

  Widget _days() {
    final now = today();
    final day = t.inInbox ? null : parseKey(t.date);
    // The week of the task, so you can move it around the week in one click.
    final mon = weekStart(day ?? now);
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        Chip2('Inbox', on: day == null, onTap: () => _setDay(null)),
        for (var i = 0; i < 7; i++)
          Chip2(
            '${weekdayShort[i]} ${addDays(mon, i).day}',
            on: day != null && sameDay(day, addDays(mon, i)),
            onTap: () => _setDay(addDays(mon, i)),
          ),
        Chip2(
          'Other day',
          on: false,
          onTap: () async {
            final d = await showDatePicker(
              context: context,
              firstDate: DateTime(now.year - 1),
              lastDate: DateTime(now.year + 5),
              initialDate: day ?? now,
            );
            if (d != null) _setDay(d);
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    const lengths = [15, 30, 45, 60, 90, 120, 180];
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.enter, control: true): _close},
      // Something must hold focus, or Esc and Ctrl+Enter go nowhere.
      child: Focus(
        autofocus: t.title.isNotEmpty,
        child: Dialog(
          backgroundColor: C.bg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
            side: const BorderSide(color: C.line),
          ),
          child: SizedBox(
            width: 540,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Tooltip(
                              message: 'Change emoji',
                              child: Pressable(
                                onTap: () async {
                                  final e = await pickEmoji(context, current: t.emoji);
                                  if (e != null) setState(() => t.emoji = e);
                                },
                                child: EmojiTile(t.emoji, bg: HabitColor.of(t.color).soft, size: 50),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Field(
                                _title,
                                hint: 'What needs doing?',
                                autofocus: t.title.isEmpty,
                                onChanged: (v) => t.title = v.trim(),
                                onSubmitted: (_) => _close(),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Label(
                          'Steps',
                          trailing: t.subs.isEmpty
                              ? null
                              : Text('${t.subsDone} of ${t.subs.length} done', style: T.small),
                        ),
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
                          controller: _step,
                          focusNode: _stepFocus,
                          onSubmitted: (_) => _addStep(),
                          style: T.body,
                          decoration: InputDecoration(
                            hintText: 'Add a step, then press Enter',
                            hintStyle: T.body.copyWith(color: C.muted),
                            prefixIcon: const Icon(Icons.add_rounded, color: C.muted, size: 18),
                            prefixIconConstraints: const BoxConstraints(minWidth: 28),
                            border: InputBorder.none,
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Label('Day'),
                        _days(),
                        const SizedBox(height: 18),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 140,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Label('Time'),
                                  Field(_time, hint: 'Any time', caps: TextCapitalization.none, onChanged: _readTime),
                                  if (_badTime)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 6),
                                      child: Text('Try 6pm or 18:30', style: T.tiny.copyWith(color: C.rust)),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 18),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Label('Takes'),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: [
                                      for (final m in {...lengths, t.mins}.toList()..sort())
                                        Chip2(minsLabel(m), on: t.mins == m, onTap: () => setState(() => t.mins = m)),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (t.time != null) ...[
                          const SizedBox(height: 16),
                          Label(
                            'Remind me at that time',
                            trailing: Toggle(value: t.remind, onChanged: (v) => setState(() => t.remind = v)),
                          ),
                        ],
                        const SizedBox(height: 14),
                        const Label('Color'),
                        SizedBox(
                          height: 36,
                          child: ColorDots(value: t.color, onChanged: (c) => setState(() => t.color = c)),
                        ),
                        const SizedBox(height: 18),
                        Field(_note, hint: 'Notes', maxLines: 5, onChanged: (v) => t.note = v.trim()),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
                  child: Row(
                    children: [
                      Tooltip(
                        message: 'Delete task',
                        child: RoundIconButton(
                          Icons.delete_outline_rounded,
                          fg: C.rust,
                          onTap: () => Navigator.pop(context, 'delete'),
                        ),
                      ),
                      const Spacer(),
                      SizedBox(width: 130, child: PrimaryButton('Done', onTap: _close)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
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
