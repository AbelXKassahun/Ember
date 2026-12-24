import 'package:flutter/material.dart';

import '../core/dates.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../data/quick_add.dart';
import '../ui/emoji_picker.dart';
import '../ui/kit.dart';
import '../ui/steps.dart';

/// Big emoji you can tap to change. Wiggles when changed.
class EmojiPick extends StatelessWidget {
  final String emoji;
  final Color bg;
  final ValueChanged<String> onPick;
  const EmojiPick({super.key, required this.emoji, required this.bg, required this.onPick});

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: () async {
          final e = await pickEmoji(context, current: emoji);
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
  late final Habit h = widget.habit?.copy() ?? Habit(id: newId(), name: '', reminders: ['08:00']);
  late final _name = TextEditingController(text: h.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    h.name = _name.text.trim();
    h.tidy();
    h.reminders.sort();
    Navigator.pop(context, h);
  }

  /// A good next reminder: 3 hours after the last one, or 8:00 am.
  Hm _nextTime() {
    if (h.reminders.isEmpty) return const Hm(8, 0);
    final last = Hm.tryParse(h.reminders.last)!;
    return Hm((last.h + 3).clamp(0, 23), last.m);
  }

  Future<void> _addTime() async {
    final t = await pickTime(context, initial: _nextTime(), title: 'Add a reminder', done: 'Add');
    if (t == null || h.reminders.contains(t.key)) return;
    setState(() => h.reminders = [...h.reminders, t.key]..sort());
  }

  Future<void> _editTime(String old) async {
    final t = await pickTime(context, initial: Hm.tryParse(old)!, title: 'Change reminder');
    if (t == null) return;
    setState(() => h.reminders = {...h.reminders.where((r) => r != old), t.key}.toList()..sort());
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
        Wrap(spacing: 8, children: [
          Chip2('On set days', on: !h.weekly, onTap: () => setState(() => h.perWeek = null)),
          Chip2('Times a week', on: h.weekly, onTap: () => setState(() => h.perWeek ??= 3)),
        ]),
        const SizedBox(height: 14),
        AnimatedSize(
          duration: M.mid,
          curve: M.curve,
          alignment: Alignment.topCenter,
          child: h.weekly
              ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Stepper2(
                    value: h.perWeek!,
                    min: 1,
                    max: 6,
                    label: (n) => n == 1 ? 'Once a week' : '$n times a week',
                    onChanged: (n) => setState(() => h.perWeek = n),
                  ),
                  const SizedBox(height: 8),
                  Text('Any days you like. Each week you hit it adds one to your week streak.', style: T.tiny),
                ])
              : FrequencyPicker(days: h.days, onChanged: (d) => setState(() => h.days = d)),
        ),
        const SizedBox(height: 22),
        const Label('Times a day'),
        Stepper2(
          value: h.perDay,
          min: 1,
          max: 12,
          label: (n) => n == 1 ? 'Once a day' : '$n times a day',
          onChanged: (n) => setState(() => h.perDay = n),
        ),
        const SizedBox(height: 22),
        Label('Reminders', trailing: Text(h.reminders.isEmpty ? 'Off' : '${h.reminders.length}', style: T.small)),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final r in h.reminders)
            _TimeChip(
              Hm.tryParse(r)!.label,
              onTap: () => _editTime(r),
              onRemove: () => setState(() => h.reminders = h.reminders.where((x) => x != r).toList()),
            ),
          Chip2('+ Add time', on: false, onTap: _addTime),
        ]),
        if (h.perDay > 1 && h.reminders.length < h.perDay) ...[
          const SizedBox(height: 8),
          Text('Tip: add ${h.perDay - h.reminders.length} more to get a nudge for each one.', style: T.tiny),
        ],
        const SizedBox(height: 22),
        Label('Show in the Today widget', trailing: Toggle(value: h.inList, onChanged: (v) => setState(() => h.inList = v))),
        Text('Lists it next to your tasks on the home screen, so you can tick it there.', style: T.tiny),
      ],
    );
  }
}

/// "7:00 am  ✕"
class _TimeChip extends StatelessWidget {
  final String text;
  final VoidCallback onTap, onRemove;
  const _TimeChip(this.text, {required this.onTap, required this.onRemove});

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        scale: .92,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
          decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(20), border: Border.all(color: C.line)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(text, style: T.label.copyWith(fontSize: 13)),
            const SizedBox(width: 4),
            GestureDetector(
              onTap: onRemove,
              behavior: HitTestBehavior.opaque,
              child: const Padding(
                padding: EdgeInsets.all(6),
                child: Icon(Icons.close_rounded, size: 15, color: C.muted),
              ),
            ),
          ]),
        ),
      );
}

// ======================= Task editor =======================

class TaskEditor extends StatefulWidget {
  final Task? task;
  final DateTime? day;

  /// Start a new task in the inbox, with no day.
  final bool inbox;
  const TaskEditor({super.key, this.task, this.day, this.inbox = false});

  @override
  State<TaskEditor> createState() => _TaskEditorState();
}

class _TaskEditorState extends State<TaskEditor> {
  late final Task t =
      widget.task?.copy() ?? Task(id: newId(), title: '', date: widget.inbox ? '' : keyOf(widget.day ?? today()), time: null);
  late final _title = TextEditingController(text: t.title);
  late final _note = TextEditingController(text: t.note);
  final _steps = GlobalKey<StepsEditorState>();
  late bool timed = t.time != null;
  late Hm time = Hm.tryParse(t.time) ?? const Hm(9, 0);

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    _steps.currentState?.commit();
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
    final day = t.inInbox ? null : parseKey(t.date);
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
            onPick: (e) => setState(() => t.emoji = e),
          ),
        ),
        const SizedBox(height: 22),
        const Label('Title'),
        Field(_title, hint: 'What needs doing?', autofocus: isNew, onChanged: (_) => setState(() {})),
        const SizedBox(height: 12),
        Field(_note, hint: 'Description (optional)', maxLines: 4),
        const SizedBox(height: 18),
        StepsEditor(t, key: _steps),
        const SizedBox(height: 18),
        const Label('Day'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          Chip2('Inbox', on: day == null, onTap: () => setState(() {
                t.date = '';
                timed = false;
              })),
          for (final d in dayChoices)
            Chip2(dayName(d), on: day != null && sameDay(d, day), onTap: () => setState(() => t.date = keyOf(d))),
          if (day != null && !dayChoices.any((d) => sameDay(d, day))) Chip2('${day.day} ${monthShort[day.month - 1]}', on: true, onTap: () {}),
          Chip2('Pick…', on: false, onTap: () async {
            final d = await showDatePicker(
              context: context,
              firstDate: now,
              lastDate: addDays(now, 365),
              initialDate: day == null || day.isBefore(now) ? now : day,
            );
            if (d != null) setState(() => t.date = keyOf(d));
          }),
        ]),
        const SizedBox(height: 18),
        const Label('Color'),
        ColorDots(value: t.color, onChanged: (c) => setState(() => t.color = c)),
        const SizedBox(height: 22),
        Label('Set a time', trailing: Toggle(
            value: timed,
            onChanged: (v) => setState(() {
              timed = v;
              if (v && t.inInbox) t.date = keyOf(now); // a time needs a day
            }),
          )),
        AnimatedSize(
          duration: M.mid,
          curve: M.curve,
          child: timed
              ? Column(children: [
                  const SizedBox(height: 6),
                  TimeWheel(value: time, onChanged: (v) => time = v),
                  const SizedBox(height: 14),
                  const Label('Takes'),
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final m in {15, 30, 45, 60, 90, 120, 180, t.mins}.toList()..sort())
                        Chip2(minsLabel(m), on: t.mins == m, onTap: () => setState(() => t.mins = m)),
                    ]),
                  ),
                  const SizedBox(height: 14),
                  Label('Remind me', trailing: Toggle(value: t.remind, onChanged: (v) => setState(() => t.remind = v))),
                ])
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}
