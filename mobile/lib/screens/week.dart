import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/dates.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../data/quick_add.dart';
import '../data/store.dart';
import '../ui/kit.dart';
import '../ui/steps.dart';
import '../ui/task_card.dart';
import 'editors.dart';

/// Opens a task and saves or deletes what comes back.
Future<void> editTask(BuildContext context, Task t) async {
  final r = await Navigator.of(context).push(sheetRoute(TaskEditor(task: t)));
  if (r is Task) Store.i.saveTask(r);
  if (r == 'delete') {
    Store.i.deleteTask(t.id);
    if (context.mounted) undoBar(context, 'Task removed', () => Store.i.saveTask(t));
  }
}

/// "2 tasks moved to tomorrow   Undo", above the floating nav.
void undoBar(BuildContext context, String text, VoidCallback undo) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(
    behavior: SnackBarBehavior.floating,
    persist: false,
    backgroundColor: C.raised,
    margin: const EdgeInsets.fromLTRB(20, 0, 20, 90),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    content: Text(text, style: T.label),
    action: SnackBarAction(label: 'Undo', textColor: C.orange, onPressed: undo),
  ));

/// Moves tasks to [day], with undo.
void moveWithUndo(BuildContext context, List<Task> list, DateTime day, String where) {
  final undo = Store.i.moveTasks(list, day);
  undoBar(context, '${list.length} ${list.length == 1 ? 'task' : 'tasks'} moved to $where', undo);
}

/// The whole week on one screen. Hold a task, then drop it on a day or on the inbox.
class WeekPlan extends StatefulWidget {
  const WeekPlan({super.key});

  @override
  State<WeekPlan> createState() => _WeekPlanState();
}

class _WeekPlanState extends State<WeekPlan> {
  DateTime week = weekStart(today());
  bool _past = false;
  final _keys = List.generate(7, (_) => GlobalKey());

  Store get s => Store.i;

  void _drop(Task t, DateTime day) {
    if (t.date == keyOf(day)) return;
    HapticFeedback.lightImpact();
    s.moveTasks([t], day);
  }

  void _showDay(int i) {
    void scroll() {
      final c = _keys[i].currentContext;
      if (c != null) Scrollable.ensureVisible(c, duration: M.mid, curve: M.curve);
    }

    if (_keys[i].currentContext == null) {
      setState(() => _past = true);
      WidgetsBinding.instance.addPostFrameCallback((_) => scroll());
    } else {
      scroll();
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: s,
        builder: (context, _) {
          final now = today();
          final days = List.generate(7, (i) => addDays(week, i));
          // Days that are over fold away, so today comes first.
          final folded = sameDay(week, weekStart(now)) && !_past ? now.weekday - 1 : 0;
          final foldedTasks = [for (final d in days.take(folded)) ...s.tasksOn(d)];
          final late = s.late;
          return SafeArea(
            bottom: false,
            child: Column(children: [
              Padding(padding: const EdgeInsets.fromLTRB(22, 14, 22, 0), child: _header(days)),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(children: [
                  for (var i = 0; i < 7; i++) Expanded(child: _DayCell(days[i], onTap: () => _showDay(i), onDrop: _drop)),
                ]),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: QuickField(onAdded: (d) => setState(() => week = weekStart(d))),
              ),
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(22, 4, 22, 120),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    _Section(
                      title: 'Inbox',
                      trailing: s.inbox.isEmpty ? '' : '${s.inbox.length}',
                      tasks: s.inbox,
                      empty: 'Tasks with no day land here.',
                      onDrop: (t) {
                        if (!t.inInbox) s.placeTask(t, null);
                      },
                    ),
                    if (late.isNotEmpty) LateCard(late),
                    if (folded > 0 && foldedTasks.isNotEmpty)
                      Pressable(
                        onTap: () => setState(() => _past = true),
                        child: Padding(
                          padding: const EdgeInsets.only(top: 20),
                          child: Text(
                            'Earlier this week: ${foldedTasks.where((t) => t.done).length} of ${foldedTasks.length} done. Show',
                            style: T.small,
                          ),
                        ),
                      ),
                    for (var i = folded; i < 7; i++)
                      _Section(
                        key: _keys[i],
                        title: sameDay(days[i], now) ? 'Today' : weekdayLong[i],
                        day: days[i],
                        trailing: '${days[i].day} ${monthShort[days[i].month - 1]}',
                        tasks: s.tasksOn(days[i]),
                        empty: 'Nothing planned',
                        onDrop: (t) => _drop(t, days[i]),
                      ),
                  ]),
                ),
              ),
            ]),
          );
        },
      );

  Widget _header(List<DateTime> days) {
    final (done, total) = s.weekTasks(week);
    final a = days.first, b = days.last;
    final range = a.month == b.month
        ? '${a.day} – ${b.day} ${monthShort[b.month - 1]}'
        : '${a.day} ${monthShort[a.month - 1]} – ${b.day} ${monthShort[b.month - 1]}';
    return Row(children: [
      Expanded(
        child: Pressable(
          onTap: () => setState(() => week = weekStart(today())),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(total == 0 ? 'Nothing planned' : '$done of $total done', style: T.small),
            const SizedBox(height: 2),
            Text(range, style: T.h1.copyWith(fontWeight: FontWeight.w500, letterSpacing: -.8)),
          ]),
        ),
      ),
      RoundIconButton(Icons.chevron_left_rounded, onTap: () => setState(() => week = addDays(week, -7))),
      const SizedBox(width: 8),
      RoundIconButton(Icons.chevron_right_rounded, onTap: () => setState(() => week = addDays(week, 7))),
    ]);
  }
}

/// One day in the strip on top. Tap to jump there, drop a task to move it there.
class _DayCell extends StatelessWidget {
  final DateTime day;
  final VoidCallback onTap;
  final void Function(Task, DateTime) onDrop;
  const _DayCell(this.day, {required this.onTap, required this.onDrop});

  @override
  Widget build(BuildContext context) {
    final isToday = sameDay(day, today());
    final tasks = Store.i.tasksOn(day);
    return DragTarget<Task>(
      onAcceptWithDetails: (d) => onDrop(d.data, day),
      builder: (_, over, _) {
        final hot = over.isNotEmpty;
        return Pressable(
          onTap: onTap,
          scale: .9,
          child: AnimatedContainer(
            duration: M.fast,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            padding: const EdgeInsets.symmetric(vertical: 9),
            decoration: BoxDecoration(
              color: hot || isToday ? C.orange : C.card,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(children: [
              Text(weekdayShort[day.weekday - 1], style: T.tiny.copyWith(color: hot || isToday ? C.onOrange : C.muted)),
              const SizedBox(height: 2),
              Text('${day.day}', style: T.h3.copyWith(color: hot || isToday ? C.onOrange : C.ink)),
              const SizedBox(height: 5),
              // One dot per task, up to four. Open ones are bright.
              SizedBox(
                height: 5,
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (final t in tasks.take(4))
                    Container(
                      width: 5,
                      height: 5,
                      margin: const EdgeInsets.symmetric(horizontal: 1),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: hot || isToday
                            ? C.onOrange.withValues(alpha: t.done ? .35 : 1)
                            : (t.done ? C.faint : HabitColor.of(t.color).strong),
                      ),
                    ),
                ]),
              ),
            ]),
          ),
        );
      },
    );
  }
}

/// A day, or the inbox, with its tasks. Lights up while a task is held over it.
class _Section extends StatelessWidget {
  final String title, trailing, empty;
  final DateTime? day;
  final List<Task> tasks;
  final ValueChanged<Task> onDrop;
  const _Section(
      {super.key, required this.title, required this.trailing, required this.empty, required this.tasks, required this.onDrop, this.day});

  Future<void> _add(BuildContext context) async {
    final r = await Navigator.of(context).push(sheetRoute(TaskEditor(day: day, inbox: day == null)));
    if (r is Task) Store.i.saveTask(r);
  }

  @override
  Widget build(BuildContext context) {
    final isToday = day != null && sameDay(day!, today());
    return DragTarget<Task>(
      onAcceptWithDetails: (d) => onDrop(d.data),
      builder: (context, over, _) => AnimatedContainer(
        duration: M.fast,
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
        decoration: BoxDecoration(
          color: over.isEmpty ? Colors.transparent : C.peachSoft,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text(title, style: T.h3.copyWith(color: isToday ? C.orange : C.ink)),
            const SizedBox(width: 8),
            Expanded(child: Text(trailing, style: T.small)),
            RoundIconButton(Icons.add_rounded, onTap: () => _add(context), bg: Colors.transparent, fg: C.muted, size: 40),
          ]),
          if (tasks.isEmpty)
            Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(empty, style: T.small.copyWith(color: C.faint)))
          else
            for (final t in tasks) WeekRow(t),
        ]),
      ),
    );
  }
}

/// One task as a color block, like the desktop cards. Hold to drag, tap to open, tap the count for its steps.
class WeekRow extends StatefulWidget {
  final Task t;
  WeekRow(this.t) : super(key: ValueKey(t.id));

  @override
  State<WeekRow> createState() => _WeekRowState();
}

class _WeekRowState extends State<WeekRow> {
  bool open = false;

  Widget _card(Task t, {bool dragging = false}) {
    final col = HabitColor.of(t.color);
    final fg = t.done ? C.muted : C.onOrange;
    final time = Hm.tryParse(t.time);
    return Container(
      padding: const EdgeInsets.only(left: 14),
      constraints: const BoxConstraints(minHeight: 48),
      decoration: BoxDecoration(
        color: t.done ? C.card : col.strong,
        borderRadius: BorderRadius.circular(16),
        boxShadow: dragging ? [BoxShadow(color: Colors.black.withValues(alpha: .5), blurRadius: 18, offset: const Offset(0, 8))] : null,
      ),
      child: Row(children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                t.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: T.label.copyWith(
                    fontWeight: FontWeight.w700,
                    color: fg,
                    decoration: t.done ? TextDecoration.lineThrough : null,
                    decorationColor: fg),
              ),
              if (time != null)
                Text('${time.label}${t.mins == 60 ? '' : ' · ${minsLabel(t.mins)}'}',
                    style: T.small.copyWith(color: fg.withValues(alpha: .75))),
            ]),
          ),
        ),
        if (t.subs.isNotEmpty)
          Pressable(
            onTap: () => setState(() => open = !open),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 14, 2, 14),
              child: Row(children: [
                Text('${t.subsDone}/${t.subs.length}', style: T.label.copyWith(fontSize: 13, color: fg)),
                AnimatedRotation(
                  duration: M.fast,
                  turns: open ? .5 : 0,
                  child: Icon(Icons.expand_more_rounded, size: 18, color: fg),
                ),
              ]),
            ),
          ),
        Tick(on: t.done, color: fg, size: 20, pad: 13, label: 'Done: ${t.title}', onTap: () => Store.i.toggleTask(t)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: LayoutBuilder(
        builder: (context, box) => Column(children: [
          LongPressDraggable<Task>(
            data: t,
            delay: const Duration(milliseconds: 300),
            // The finger marks the spot, so a wide card can still hit a narrow day on top.
            dragAnchorStrategy: pointerDragAnchorStrategy,
            feedback: FractionalTranslation(
              translation: const Offset(-.5, -.5),
              child: Material(type: MaterialType.transparency, child: SizedBox(width: box.maxWidth * .7, child: _card(t, dragging: true))),
            ),
            childWhenDragging: Opacity(opacity: .3, child: _card(t)),
            child: GestureDetector(onTap: () => editTask(context, t), child: _card(t)),
          ),
          if (open) Padding(padding: const EdgeInsets.only(left: 6, top: 2), child: StepTicks(t)),
        ]),
      ),
    );
  }
}

/// Tasks from days that are over, with one button to bring them to today.
class LateCard extends StatelessWidget {
  final List<Task> late;
  const LateCard(this.late, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Box(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          radius: 20,
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${late.length} not finished', style: T.label),
                Text(late.map((t) => t.title).join(', '), maxLines: 1, overflow: TextOverflow.ellipsis, style: T.small),
              ]),
            ),
            const SizedBox(width: 10),
            Chip2('Move to today', on: true, onTap: () => moveWithUndo(context, late, today(), 'today')),
          ]),
        ),
      );
}

/// One line to add a task: "gym fri 6pm". Says where it will land while you type.
class QuickField extends StatefulWidget {
  final ValueChanged<DateTime>? onAdded;
  const QuickField({super.key, this.onAdded});

  @override
  State<QuickField> createState() => _QuickFieldState();
}

class _QuickFieldState extends State<QuickField> {
  final _c = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _c.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _add() {
    if (_c.text.trim().isEmpty) return;
    final q = parseQuick(_c.text);
    Store.i.addQuick(q);
    if (q.day != null) widget.onAdded?.call(q.day!);
    setState(_c.clear);
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final q = _c.text.trim().isEmpty ? null : parseQuick(_c.text);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      TextField(
        controller: _c,
        focusNode: _focus,
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => _add(),
        textCapitalization: TextCapitalization.sentences,
        style: T.body,
        decoration: InputDecoration(
          hintText: 'Add a task: gym fri 6pm',
          hintStyle: T.body.copyWith(color: C.muted),
          filled: true,
          fillColor: C.card,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 15),
          prefixIcon: const Icon(Icons.add_rounded, color: C.orange, size: 20),
          suffixIcon: q == null
              ? null
              : IconButton(
                  tooltip: 'Add',
                  onPressed: _add,
                  icon: const Icon(Icons.arrow_upward_rounded, color: C.orange, size: 20),
                ),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none),
        ),
      ),
      if (q != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
          child: Text('Goes to: ${q.where(DateTime.now())}${q.mins == null ? '' : ' · ${minsLabel(q.mins!)}'}',
              style: T.small.copyWith(color: C.orange)),
        ),
    ]);
  }
}
