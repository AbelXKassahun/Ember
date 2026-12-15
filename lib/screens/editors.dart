import 'package:flutter/material.dart';

import '../core/dates.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../ui/kit.dart';

const habitEmojis = [
  '💧', '🧘', '🤸', '🚶', '🏃', '📚', '✍️', '🛏️', '🥗', '🍎', '🏋️', '🚴',
  '🧠', '🎧', '🎸', '🎨', '💻', '🌞', '🌙', '🙏', '🦷', '💊', '🧹', '🌱',
  '📵', '🚭', '☕', '🍵', '🗣️', '📝', '💰', '🧺', '🐾', '🫁', '🧴', '✨',
];

const taskEmojis = [
  '📌', '🚀', '📞', '✉️', '🛒', '🏋️', '📚', '💻', '🧾', '🍳', '🧹', '🎁',
  '✈️', '🩺', '💇', '🚗', '🏦', '🧑‍💻', '🎬', '🎂', '📦', '🔧', '🌿', '✨',
];

/// Big emoji you can tap to change. Wiggles when changed.
class EmojiPick extends StatelessWidget {
  final String emoji;
  final Color bg;
  final List<String> options;
  final ValueChanged<String> onPick;
  const EmojiPick({super.key, required this.emoji, required this.bg, required this.options, required this.onPick});

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: () async {
          final e = await showModalBottomSheet<String>(
            context: context,
            backgroundColor: C.bg,
            showDragHandle: true,
            builder: (_) => Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 30),
              child: GridView.count(
                crossAxisCount: 6,
                shrinkWrap: true,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                children: [
                  for (final o in options)
                    Pressable(
                      scale: .8,
                      onTap: () => Navigator.pop(context, o),
                      child: EmojiTile(o, bg: o == emoji ? C.peach : C.card, size: 48),
                    ),
                ],
              ),
            ),
          );
          if (e != null) onPick(e);
        },
        child: AnimatedSwitcher(
          duration: M.slow,
          transitionBuilder: (c, a) => ScaleTransition(
            scale: CurvedAnimation(parent: a, curve: Curves.elasticOut),
            child: RotationTransition(turns: Tween(begin: -.08, end: 0.0).animate(a), child: c),
          ),
          child: AnimatedContainer(
            key: ValueKey(emoji),
            duration: M.mid,
            width: 104,
            height: 104,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(34)),
            child: Text(emoji, style: const TextStyle(fontSize: 52)),
          ),
        ),
      );
}

class ColorDots extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;
  const ColorDots({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => Row(
        children: List.generate(HabitColor.all.length, (i) {
          final on = i == value;
          return Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Pressable(
              scale: .8,
              onTap: () => onChanged(i),
              child: AnimatedContainer(
                duration: M.mid,
                curve: Curves.easeOutBack,
                width: on ? 36 : 28,
                height: on ? 36 : 28,
                decoration: BoxDecoration(
                  color: HabitColor.of(i).strong,
                  shape: BoxShape.circle,
                  border: Border.all(color: on ? C.card : Colors.transparent, width: 4),
                  boxShadow: on ? [BoxShadow(color: HabitColor.of(i).strong.withValues(alpha: .4), blurRadius: 10)] : null,
                ),
              ),
            ),
          );
        }),
      );
}

/// Shared frame: title, close button, scrolling body, sticky save button.
class EditorFrame extends StatelessWidget {
  final String title;
  final List<Widget> children;
  final String saveText;
  final VoidCallback? onSave;
  final VoidCallback? onDelete;
  const EditorFrame(
      {super.key, required this.title, required this.children, required this.onSave, this.saveText = 'Save', this.onDelete});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 16, 0),
              child: Row(children: [
                Expanded(child: Text(title, style: T.h2)),
                if (onDelete != null) ...[
                  RoundIconButton(Icons.delete_outline_rounded, onTap: onDelete!, fg: C.rust),
                  const SizedBox(width: 8),
                ],
                RoundIconButton(Icons.close_rounded, onTap: () => Navigator.pop(context)),
              ]),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                physics: const BouncingScrollPhysics(),
                children: [
                  for (var i = 0; i < children.length; i++) Enter(delay: 40 * i, child: children[i]),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
              child: PrimaryButton(saveText, onTap: onSave),
            ),
          ]),
        ),
      );
}

// ======================= Habit editor =======================

class HabitEditor extends StatefulWidget {
  final Habit? habit;
  final bool allowDelete;
  const HabitEditor({super.key, this.habit, this.allowDelete = true});

  @override
  State<HabitEditor> createState() => _HabitEditorState();
}

class _HabitEditorState extends State<HabitEditor> {
  late final Habit h = widget.habit?.copy() ?? Habit(id: newId(), name: '', reminder: '08:00');
  late final _name = TextEditingController(text: h.name);
  late bool remind = h.reminder != null;
  late Hm time = Hm.tryParse(h.reminder) ?? const Hm(8, 0);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    h.name = _name.text.trim();
    h.reminder = remind ? time.key : null;
    Navigator.pop(context, h);
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.habit == null;
    return EditorFrame(
      title: isNew ? 'New habit' : 'Edit habit',
      saveText: isNew ? 'Save habit' : 'Save',
      onSave: _name.text.trim().isEmpty ? null : _save,
      onDelete: !isNew && widget.allowDelete ? () => Navigator.pop(context, 'delete') : null,
      children: [
        Center(
          child: EmojiPick(
            emoji: h.emoji,
            bg: HabitColor.of(h.color).soft,
            options: habitEmojis,
            onPick: (e) => setState(() => h.emoji = e),
          ),
        ),
        const SizedBox(height: 22),
        const Label('Name your habit'),
        Field(_name, hint: 'Morning meditation', autofocus: isNew, onChanged: (_) => setState(() {})),
        const SizedBox(height: 18),
        const Label('Color'),
        ColorDots(value: h.color, onChanged: (c) => setState(() => h.color = c)),
        const SizedBox(height: 20),
        const Label('Repeat'),
        FrequencyPicker(days: h.days, onChanged: (d) => setState(() => h.days = d)),
        const SizedBox(height: 22),
        Label('Get reminders', trailing: Toggle(value: remind, onChanged: (v) => setState(() => remind = v))),
        AnimatedSize(
          duration: M.mid,
          curve: M.curve,
          child: remind
              ? Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: TimeWheel(value: time, onChanged: (t) => time = t),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

// ======================= Task editor =======================

class TaskEditor extends StatefulWidget {
  final Task? task;
  final DateTime? day;
  const TaskEditor({super.key, this.task, this.day});

  @override
  State<TaskEditor> createState() => _TaskEditorState();
}

class _TaskEditorState extends State<TaskEditor> {
  late final Task t =
      widget.task?.copy() ?? Task(id: newId(), title: '', date: keyOf(widget.day ?? today()), time: null);
  late final _title = TextEditingController(text: t.title);
  late final _note = TextEditingController(text: t.note);
  late bool timed = t.time != null;
  late Hm time = Hm.tryParse(t.time) ?? const Hm(9, 0);

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    t
      ..title = _title.text.trim()
      ..note = _note.text.trim()
      ..time = timed ? time.key : null
      ..remind = timed && t.remind;
    Navigator.pop(context, t);
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.task == null;
    final day = parseKey(t.date);
    final now = today();
    final dayChoices = [now, addDays(now, 1), addDays(now, 2)];
    String dayName(DateTime d) =>
        sameDay(d, now) ? 'Today' : (sameDay(d, addDays(now, 1)) ? 'Tomorrow' : weekdayShort[d.weekday - 1]);
    return EditorFrame(
      title: isNew ? 'New task' : 'Edit task',
      saveText: isNew ? 'Add task' : 'Save',
      onSave: _title.text.trim().isEmpty ? null : _save,
      onDelete: isNew ? null : () => Navigator.pop(context, 'delete'),
      children: [
        Center(
          child: EmojiPick(
            emoji: t.emoji,
            bg: HabitColor.of(t.color).soft,
            options: taskEmojis,
            onPick: (e) => setState(() => t.emoji = e),
          ),
        ),
        const SizedBox(height: 22),
        const Label('Title'),
        Field(_title, hint: 'What needs doing?', autofocus: isNew, onChanged: (_) => setState(() {})),
        const SizedBox(height: 12),
        Field(_note, hint: 'Description (optional)', maxLines: 4),
        const SizedBox(height: 18),
        const Label('Day'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final d in dayChoices)
            Chip2(dayName(d), on: sameDay(d, day), onTap: () => setState(() => t.date = keyOf(d))),
          if (!dayChoices.any((d) => sameDay(d, day))) Chip2('${day.day} ${monthShort[day.month - 1]}', on: true, onTap: () {}),
          Chip2('Pick…', on: false, onTap: () async {
            final d = await showDatePicker(
              context: context,
              firstDate: now,
              lastDate: addDays(now, 365),
              initialDate: day.isBefore(now) ? now : day,
            );
            if (d != null) setState(() => t.date = keyOf(d));
          }),
        ]),
        const SizedBox(height: 18),
        const Label('Color'),
        ColorDots(value: t.color, onChanged: (c) => setState(() => t.color = c)),
        const SizedBox(height: 22),
        Label('Set a time', trailing: Toggle(value: timed, onChanged: (v) => setState(() => timed = v))),
        AnimatedSize(
          duration: M.mid,
          curve: M.curve,
          child: timed
              ? Column(children: [
                  const SizedBox(height: 6),
                  TimeWheel(value: time, onChanged: (v) => time = v),
                  const SizedBox(height: 14),
                  Label('Remind me', trailing: Toggle(value: t.remind, onChanged: (v) => setState(() => t.remind = v))),
                ])
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}
