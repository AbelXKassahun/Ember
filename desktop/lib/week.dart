import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import 'package:ember/core/dates.dart';
import 'package:ember/core/theme.dart';
import 'package:ember/data/models.dart';
import 'quick_add.dart';
import 'package:ember/data/store.dart';
import 'package:ember/ui/kit.dart';
import 'cards.dart';
import 'day_layout.dart';
import 'side_panel.dart';
import 'task_dialog.dart';

/// Pixels per hour on the calendar.
const hourHeight = 58.0;
const _gutter = 54.0;

/// Below this width the side panel starts hidden.
const _panelFits = 1080.0;

class WeekPage extends StatefulWidget {
  const WeekPage({super.key});

  @override
  State<WeekPage> createState() => WeekPageState();
}

class WeekPageState extends State<WeekPage> {
  DateTime week = weekStart(today());
  bool? _panel; // null follows the window width
  final _scroll = ScrollController(initialScrollOffset: 7 * hourHeight - 8);
  final _gridKey = GlobalKey();
  final quickFocus = FocusNode();
  late final Timer _minute;
  Timer? _edge;

  @override
  void initState() {
    super.initState();
    // Moves the "now" line, and rolls over at midnight.
    _minute = Timer.periodic(const Duration(seconds: 30), (_) => setState(() {}));
    dragY.addListener(_onDrag);
  }

  @override
  void dispose() {
    dragY.removeListener(_onDrag);
    _edge?.cancel();
    _minute.cancel();
    _scroll.dispose();
    quickFocus.dispose();
    super.dispose();
  }

  void step(int weeks) => setState(() => week = addDays(week, 7 * weeks));
  void goTo(DateTime day) => setState(() => week = weekStart(day));

  /// Scrolls the hours while a card is held near the top or bottom.
  void _onDrag() {
    if (dragY.value == null) {
      _edge?.cancel();
      _edge = null;
      return;
    }
    _edge ??= Timer.periodic(const Duration(milliseconds: 16), (_) {
      final box = _gridKey.currentContext?.findRenderObject() as RenderBox?;
      final y = dragY.value;
      if (box == null || y == null || !_scroll.hasClients) return;
      final top = box.localToGlobal(Offset.zero).dy;
      final bottom = top + box.size.height;
      var by = 0.0;
      if (y > top - 10 && y < top + 36) by = -7;
      if (y > bottom - 36) by = 7;
      if (by == 0) return;
      _scroll.jumpTo((_scroll.offset + by).clamp(0.0, _scroll.position.maxScrollExtent));
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Store.i,
        builder: (context, _) => LayoutBuilder(builder: (context, box) {
          final panel = _panel ?? box.maxWidth >= _panelFits;
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
            child: Column(children: [
              _header(panel, box.maxWidth),
              const SizedBox(height: 16),
              Expanded(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (panel) ...[SidePanel(now: today()), const SizedBox(width: 18)],
                  Expanded(child: _calendar()),
                ]),
              ),
            ]),
          );
        }),
      );

  Widget _header(bool panel, double width) {
    final end = addDays(week, 6);
    final (done, total) = Store.i.weekTasks(week);
    final title = week.month == end.month
        ? monthLong[week.month - 1]
        : '${monthShort[week.month - 1]} – ${monthShort[end.month - 1]}';
    return Row(children: [
      Tooltip(
        message: panel ? 'Hide the inbox' : 'Show the inbox',
        child: RoundIconButton(Icons.view_sidebar_rounded,
            size: 40, fg: panel ? C.orange : C.muted, onTap: () => setState(() => _panel = !panel)),
      ),
      const SizedBox(width: 14),
      Text.rich(
        TextSpan(children: [
          TextSpan(text: title),
          TextSpan(text: ' ${end.year}', style: const TextStyle(color: C.muted)),
        ]),
        style: T.h1.copyWith(fontSize: 26, fontWeight: FontWeight.w600),
      ),
      const SizedBox(width: 14),
      Tooltip(
        message: 'Week before (Alt+Left)',
        child: RoundIconButton(Icons.chevron_left_rounded, size: 36, onTap: () => step(-1)),
      ),
      const SizedBox(width: 6),
      Chip2('This week', on: sameDay(week, weekStart(today())), onTap: () => goTo(today())),
      const SizedBox(width: 6),
      Tooltip(
        message: 'Next week (Alt+Right)',
        child: RoundIconButton(Icons.chevron_right_rounded, size: 36, onTap: () => step(1)),
      ),
      const SizedBox(width: 18),
      Expanded(
        child: Align(
          alignment: Alignment.centerRight,
          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 460), child: QuickAdd(focus: quickFocus, onAdded: goTo)),
        ),
      ),
      if (width > 900) ...[
        const SizedBox(width: 20),
        SizedBox(
          width: 104,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(total == 0 ? 'Nothing planned' : '$done of $total done', style: T.label.copyWith(fontSize: 13)),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                  value: total == 0 ? 0 : done / total, minHeight: 5, color: C.orange, backgroundColor: C.track),
            ),
          ]),
        ),
      ],
    ]);
  }

  Widget _calendar() => LayoutBuilder(builder: (context, box) {
        // Seven days always. A very narrow window scrolls sideways.
        final dayW = max(104.0, (box.maxWidth - _gutter) / 7);
        final days = List.generate(7, (i) => addDays(week, i));
        final loose = {
          for (final d in days) d: Store.i.tasksOn(d).where((t) => t.time == null).toList(),
        };
        final most = loose.values.fold(0, (m, l) => max(m, l.length));
        final looseH = most.clamp(1, 4) * 32.0 + 10;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: _gutter + dayW * 7,
            height: box.maxHeight,
            child: Column(children: [
              Row(children: [
                const SizedBox(width: _gutter),
                for (final d in days) SizedBox(width: dayW, child: _DayHead(d)),
              ]),
              const SizedBox(height: 8),
              SizedBox(
                height: looseH,
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  SizedBox(
                    width: _gutter,
                    child: Padding(padding: const EdgeInsets.only(top: 10), child: Text('Any time', style: T.tiny)),
                  ),
                  for (final d in days) SizedBox(width: dayW, child: _AnyTime(d, loose[d]!, dayW)),
                ]),
              ),
              const Divider(height: 1, color: C.line),
              Expanded(
                key: _gridKey,
                child: SingleChildScrollView(
                  controller: _scroll,
                  child: SizedBox(
                    height: 24 * hourHeight,
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      SizedBox(
                        width: _gutter,
                        child: Stack(children: [
                          for (var h = 1; h < 24; h++)
                            Positioned(
                              top: h * hourHeight - 7,
                              child: Text('${h % 12 == 0 ? 12 : h % 12} ${h < 12 ? 'am' : 'pm'}', style: T.tiny),
                            ),
                        ]),
                      ),
                      for (final d in days) SizedBox(width: dayW, child: DayColumn(key: ValueKey(d.weekday), day: d, width: dayW)),
                    ]),
                  ),
                ),
              ),
            ]),
          ),
        );
      });
}

/// "18 Tue" with "2/4" done under it.
class _DayHead extends StatelessWidget {
  final DateTime day;
  const _DayHead(this.day);

  @override
  Widget build(BuildContext context) {
    final isToday = sameDay(day, today());
    final past = day.isBefore(today());
    final tasks = Store.i.tasksOn(day);
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
        Text('${day.day}',
            style: T.big.copyWith(fontSize: 32, fontWeight: FontWeight.w600, color: isToday ? C.orange : (past ? C.faint : C.ink))),
        const SizedBox(width: 5),
        Expanded(
          child: Text(weekdayShort[day.weekday - 1],
              maxLines: 1, softWrap: false, style: T.small.copyWith(color: isToday ? C.orange : C.muted)),
        ),
        if (tasks.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text('${tasks.where((t) => t.done).length}/${tasks.length}', style: T.tiny),
          ),
      ]),
    );
  }
}

/// Tasks for a day with no time. Drop here to clear a task's time.
class _AnyTime extends StatelessWidget {
  final DateTime day;
  final List<Task> tasks;
  final double width;
  const _AnyTime(this.day, this.tasks, this.width);

  @override
  Widget build(BuildContext context) => DragTarget<Task>(
        onAcceptWithDetails: (d) => Store.i.placeTask(d.data, day),
        builder: (context, over, _) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => openTask(context, Task(id: newId(), title: '', date: keyOf(day))),
          child: Container(
            margin: const EdgeInsets.fromLTRB(2, 2, 2, 4),
            decoration: BoxDecoration(
              color: over.isEmpty ? Colors.transparent : C.peachSoft,
              borderRadius: BorderRadius.circular(10),
              border: over.isEmpty ? null : Border.all(color: C.orange),
            ),
            child: ListView(padding: const EdgeInsets.all(1), children: [
              for (final t in tasks)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: DragTask(
                    task: t,
                    size: Size(width - 6, 28),
                    child: TaskCard(task: t, height: 28, width: width - 6, onTap: () => openTask(context, t)),
                  ),
                ),
            ]),
          ),
        ),
      );
}

/// One day of hours. Click to add, drop to plan, pull a card's bottom edge to change its length.
class DayColumn extends StatefulWidget {
  final DateTime day;
  final double width;
  const DayColumn({super.key, required this.day, required this.width});

  @override
  State<DayColumn> createState() => _DayColumnState();
}

class _DayColumnState extends State<DayColumn> {
  int? _hover; // minutes, where a dragged card would land
  int _hoverMins = 60;
  String? _sizing;
  double _sizeH = 0;

  int _minutesAt(Offset global) => snap((context.findRenderObject() as RenderBox).globalToLocal(global).dy, hourHeight);

  int get _sizeMins => ((_sizeH / hourHeight * 4).round() * 15).clamp(15, 12 * 60);

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final isToday = sameDay(widget.day, now);
    final slots = layoutDay(Store.i.tasksOn(widget.day));
    final w = widget.width - 6;
    return DragTarget<Task>(
      onMove: (d) {
        final m = _minutesAt(d.offset);
        if (m != _hover) {
          setState(() {
            _hover = m;
            _hoverMins = d.data.mins;
          });
        }
      },
      onLeave: (_) => setState(() => _hover = null),
      onAcceptWithDetails: (d) {
        final m = _minutesAt(d.offset);
        setState(() => _hover = null);
        Store.i.placeTask(d.data, widget.day, hmOf(m));
      },
      builder: (context, _, _) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) {
          // Half-hour steps are easier to hit than quarter hours.
          final m = (d.localPosition.dy / hourHeight * 2).floor() * 30;
          openTask(context, Task(id: newId(), title: '', date: keyOf(widget.day), time: hmOf(m.clamp(0, 1410)).key));
        },
        child: CustomPaint(
          painter: _Hours(isToday),
          child: Stack(clipBehavior: Clip.none, children: [
            if (_hover != null)
              Positioned(
                top: _hover! / 60 * hourHeight,
                left: 3,
                width: w,
                height: max(30, _hoverMins) / 60 * hourHeight,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(9, 5, 0, 0),
                  decoration: BoxDecoration(
                    color: C.peachSoft,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: C.orange),
                  ),
                  child: Text(hmOf(_hover!).label, style: T.tiny.copyWith(color: C.orange)),
                ),
              ),
            for (final s in slots) ..._card(s, w),
            if (isToday)
              Positioned(
                top: (now.hour + now.minute / 60) * hourHeight - 4,
                left: -1,
                right: 0,
                child: IgnorePointer(
                  child: Row(children: [
                    Container(width: 8, height: 8, decoration: const BoxDecoration(color: C.ink, shape: BoxShape.circle)),
                    Expanded(child: Container(height: 1.5, color: C.ink)),
                  ]),
                ),
              ),
          ]),
        ),
      ),
    );
  }

  List<Widget> _card(Slot s, double w) {
    final t = s.task;
    final colW = w / s.cols;
    final top = s.start / 60 * hourHeight;
    final left = 3 + s.col * colW;
    final cardW = colW - (s.cols > 1 ? 2 : 0);
    final h = max(28.0, (_sizing == t.id ? _sizeMins : t.mins) / 60 * hourHeight - 2);
    return [
      Positioned(
        key: ValueKey(t.id),
        top: top,
        left: left,
        child: DragTask(
          task: t,
          size: Size(cardW, h),
          child: TaskCard(task: t, height: h, width: cardW, onTap: () => openTask(context, t)),
        ),
      ),
      Positioned(
        key: ValueKey('size${t.id}'),
        top: top + h - 6,
        left: left + 8,
        width: max(0, cardW - 16),
        height: 8,
        child: MouseRegion(
          cursor: SystemMouseCursors.resizeUpDown,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onVerticalDragStart: (_) => setState(() {
              _sizing = t.id;
              _sizeH = t.mins / 60 * hourHeight;
            }),
            onVerticalDragUpdate: (d) => setState(() => _sizeH += d.delta.dy),
            onVerticalDragEnd: (_) {
              final m = _sizeMins;
              setState(() => _sizing = null);
              Store.i.resizeTask(t, m);
            },
          ),
        ),
      ),
    ];
  }
}

class _Hours extends CustomPainter {
  final bool isToday;
  _Hours(this.isToday);

  @override
  void paint(Canvas canvas, Size size) {
    if (isToday) canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF131314));
    final p = Paint()..color = const Color(0xFF1D1D1F);
    for (var h = 1; h < 24; h++) {
      canvas.drawLine(Offset(0, h * hourHeight), Offset(size.width, h * hourHeight), p);
    }
    canvas.drawLine(Offset.zero, Offset(0, size.height), p);
  }

  @override
  bool shouldRepaint(covariant _Hours o) => o.isToday != isToday;
}

/// One line to add a task: "gym 6pm". Shows where it will land while you type.
class QuickAdd extends StatefulWidget {
  final FocusNode focus;
  final ValueChanged<DateTime> onAdded;
  const QuickAdd({super.key, required this.focus, required this.onAdded});

  @override
  State<QuickAdd> createState() => _QuickAddState();
}

class _QuickAddState extends State<QuickAdd> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _add() {
    if (_c.text.trim().isNotEmpty) {
      final q = parseQuick(_c.text);
      Store.i.saveTask(Task(
        id: newId(),
        title: q.title,
        date: q.day == null ? '' : keyOf(q.day!),
        time: q.time?.key,
        mins: q.mins ?? 60,
        color: Store.i.tasks.length % HabitColor.all.length,
      ));
      if (q.day != null) widget.onAdded(q.day!);
      setState(_c.clear);
    }
    widget.focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final typed = _c.text.trim().isNotEmpty;
    final q = typed ? parseQuick(_c.text) : null;
    return TextField(
      controller: _c,
      focusNode: widget.focus,
      onChanged: (_) => setState(() {}),
      onSubmitted: (_) => _add(),
      style: T.body,
      decoration: InputDecoration(
        hintText: 'Add a task: gym fri 6pm',
        hintStyle: T.body.copyWith(color: C.muted),
        filled: true,
        fillColor: C.card,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        prefixIcon: const Icon(Icons.add_rounded, color: C.orange, size: 20),
        suffixIcon: q == null
            ? null
            : Padding(
                padding: const EdgeInsets.only(right: 8, left: 8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(color: C.peach, borderRadius: BorderRadius.circular(14)),
                  child: Text('${q.where(DateTime.now())}${q.mins == null ? '' : ' · ${minsLabel(q.mins!)}'}',
                      style: T.tiny.copyWith(color: C.orange, fontSize: 12)),
                ),
              ),
        suffixIconConstraints: const BoxConstraints(),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none),
        focusedBorder:
            OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: const BorderSide(color: C.orange, width: 1.4)),
      ),
    );
  }
}
