import 'dart:async';

import 'package:flutter/material.dart';

import '../core/dates.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../ui/kit.dart';
import '../ui/rows.dart';
import 'editors.dart';

/// "Thu 3 Dec, 8:00 pm"
String whenLabel(DateTime d) => '${weekdayShort[d.weekday - 1]} ${d.day} ${monthShort[d.month - 1]}, ${Hm(d.hour, d.minute).label}';

Future<void> addQuit(BuildContext context) async {
  final r = await Navigator.of(context).push(sheetRoute(const QuitEditor()));
  if (r is Quit) Store.i.saveQuit(r);
}

/// Asks first, then logs a slip. Shows an Undo after.
Future<void> confirmSlip(BuildContext context, Quit q) async {
  final yes = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: C.bg,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Log a slip?', style: T.h2),
        const SizedBox(height: 8),
        Text('The clock goes back to 0. Your best run stays saved.', style: T.small),
        const SizedBox(height: 20),
        PrimaryButton('Yes, restart the clock', color: C.rust, onTap: () => Navigator.pop(ctx, true)),
        const SizedBox(height: 10),
        Center(
          child: TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: T.label.copyWith(color: C.muted)),
          ),
        ),
      ]),
    ),
  );
  if (yes != true || !context.mounted) return;
  Store.i.slip(q);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: C.raised,
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 90),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      content: Text('Slip logged. Start again, you’ve got this.', style: T.label),
      action: SnackBarAction(label: 'Undo', textColor: C.orange, onPressed: () => Store.i.undoSlip(q)),
    ));
}

/// Rebuilds every [every] so "time since" stays fresh.
class _Ticker extends StatefulWidget {
  final Duration every;
  final WidgetBuilder builder;
  const _Ticker({required this.every, required this.builder});

  @override
  State<_Ticker> createState() => _TickerState();
}

class _TickerState extends State<_Ticker> {
  late final Timer _t;

  @override
  void initState() {
    super.initState();
    // Not a lazy field: a lazy timer would only start when dispose() touches it.
    _t = Timer.periodic(widget.every, (_) => setState(() {}));
  }

  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

// ======================= Card on Today =======================

class QuitCard extends StatelessWidget {
  final Quit quit;
  const QuitCard({super.key, required this.quit});

  @override
  Widget build(BuildContext context) {
    final col = HabitColor.of(quit.color);
    return Pressable(
      onTap: () => Navigator.of(context).push(fadeRoute(QuitDetail(id: quit.id))),
      scale: .97,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 16),
        decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(26)),
        child: _Ticker(
          every: const Duration(minutes: 1),
          builder: (_) {
            final e = quit.elapsed();
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(quit.shownEmoji, style: const TextStyle(fontSize: 22, height: 1.1)),
                ),
                const Spacer(),
                Pressable(
                  scale: .9,
                  onTap: () => confirmSlip(context, quit),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                    decoration: BoxDecoration(
                      color: C.raised,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: C.line),
                    ),
                    child: Text('I slipped', style: T.label.copyWith(fontSize: 13, color: C.muted)),
                  ),
                ),
              ]),
              const SizedBox(height: 6),
              Text(quit.shownName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.h3.copyWith(fontWeight: FontWeight.w600, height: 1.15)),
              const SizedBox(height: 4),
              Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                Text('${e.inDays}', style: T.big.copyWith(fontSize: 30, color: col.strong)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${e.inDays == 1 ? 'day' : 'days'} clean · ${e.inHours % 24}h ${e.inMinutes % 60}m',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.small.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
              ]),
              const SizedBox(height: 10),
              QuitGrid(quit: quit, on: col.strong),
            ]);
          },
        ),
      ),
    );
  }
}

// ======================= Detail =======================

class QuitDetail extends StatelessWidget {
  final String id;
  const QuitDetail({super.key, required this.id});

  Future<void> _edit(BuildContext context, Quit q) async {
    final r = await Navigator.of(context).push(sheetRoute(QuitEditor(quit: q)));
    if (r is Quit) Store.i.saveQuit(r);
    if (r == 'delete' && context.mounted) {
      Navigator.pop(context);
      Store.i.deleteQuit(q.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Store.i;
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: s,
          builder: (context, _) {
            final q = s.quits.where((x) => x.id == id).firstOrNull;
            if (q == null) return const SizedBox();
            final col = HabitColor.of(q.color);
            final slips = q.slips.reversed.map(DateTime.parse).toList();
            return ListView(
              padding: const EdgeInsets.fromLTRB(22, 10, 22, 30),
              physics: const BouncingScrollPhysics(),
              children: [
                Row(children: [
                  RoundIconButton(Icons.arrow_back_rounded, onTap: () => Navigator.pop(context)),
                  const Spacer(),
                  RoundIconButton(Icons.edit_rounded, onTap: () => _edit(context, q)),
                ]),
                const SizedBox(height: 18),
                Center(child: EmojiTile(q.shownEmoji, bg: col.soft, size: 92)),
                const SizedBox(height: 14),
                Center(child: Text(q.shownName, style: T.h1, textAlign: TextAlign.center)),
                if (q.shownNote.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Center(child: Text(q.shownNote, style: T.small, textAlign: TextAlign.center)),
                ],
                const SizedBox(height: 4),
                Center(child: Text('Clean since ${whenLabel(q.lastAt)}', style: T.tiny)),
                const SizedBox(height: 24),

                // Live clock.
                Enter(
                  child: Box(
                    radius: 28,
                    padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
                    child: _Ticker(
                      every: const Duration(seconds: 1),
                      builder: (_) {
                        final e = q.elapsed();
                        String two(int n) => n.toString().padLeft(2, '0');
                        return Column(children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text('${e.inDays}', style: T.big.copyWith(fontSize: 64, color: col.strong, height: 1)),
                              const SizedBox(width: 8),
                              Text(e.inDays == 1 ? 'day clean' : 'days clean', style: T.h3.copyWith(color: C.muted)),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${two(e.inHours % 24)}h  ${two(e.inMinutes % 60)}m  ${two(e.inSeconds % 60)}s',
                            style: T.h3.copyWith(fontFeatures: const [FontFeature.tabularFigures()], color: C.ink),
                          ),
                        ]);
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Enter(
                  delay: 60,
                  child: Row(children: [
                    _Stat(label: 'best run', value: shortSpan(q.best())),
                    const SizedBox(width: 10),
                    _Stat(label: 'slips', value: '${q.slips.length}'),
                    const SizedBox(width: 10),
                    _Stat(label: '30-day clean', value: '${(q.cleanRate() * 100).round()}%'),
                  ]),
                ),
                const SizedBox(height: 12),
                Enter(
                  delay: 100,
                  child: Box(
                    radius: 28,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text('History', style: T.h3)),
                        _Key(col.strong, 'Clean'),
                        const SizedBox(width: 12),
                        const _Key(C.rust, 'Slip', ring: true),
                      ]),
                      const SizedBox(height: 14),
                      QuitGrid(quit: q, cell: 12, on: col.strong),
                    ]),
                  ),
                ),
                if (slips.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Enter(
                    delay: 140,
                    child: Box(
                      radius: 28,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(child: Text('Slips', style: T.h3)),
                          Pressable(
                            onTap: () => s.undoSlip(q),
                            child: Text('Undo last', style: T.label.copyWith(color: C.orange, fontSize: 13)),
                          ),
                        ]),
                        const SizedBox(height: 8),
                        for (final d in slips.take(6))
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Row(children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: const BoxDecoration(color: C.rust, shape: BoxShape.circle),
                              ),
                              const SizedBox(width: 10),
                              Text(whenLabel(d), style: T.small.copyWith(color: C.ink)),
                            ]),
                          ),
                        if (slips.length > 6) Text('and ${slips.length - 6} more', style: T.tiny),
                      ]),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                PrimaryButton('I slipped', color: C.rust, onTap: () => confirmSlip(context, q)),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label, value;
  const _Stat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Expanded(
        child: Box(
          padding: const EdgeInsets.symmetric(vertical: 14),
          radius: 20,
          child: Column(children: [
            Text(value, style: T.h3.copyWith(fontWeight: FontWeight.w700)),
            Text(label, style: T.tiny),
          ]),
        ),
      );
}

class _Key extends StatelessWidget {
  final Color color;
  final String text;
  final bool ring;
  const _Key(this.color, this.text, {this.ring = false});

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: ring ? C.track : color,
            border: ring ? Border.all(color: color, width: 1.4) : null,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 5),
        Text(text, style: T.tiny),
      ]);
}

// ======================= Editor =======================

class QuitEditor extends StatefulWidget {
  final Quit? quit;
  const QuitEditor({super.key, this.quit});

  @override
  State<QuitEditor> createState() => _QuitEditorState();
}

class _QuitEditorState extends State<QuitEditor> {
  late final Quit q = widget.quit?.copy() ?? Quit(id: newId());
  late final _name = TextEditingController(text: q.name);
  late final _note = TextEditingController(text: q.note);

  @override
  void dispose() {
    _name.dispose();
    _note.dispose();
    super.dispose();
  }

  bool get _canSave => _name.text.trim().isNotEmpty || q.private;

  void _save() {
    q
      ..name = _name.text.trim()
      ..note = _note.text.trim();
    Navigator.pop(context, q);
  }

  Future<void> _pickSince() async {
    final now = DateTime.now();
    final start = q.startAt;
    final d = await showDatePicker(
      context: context,
      firstDate: DateTime(now.year - 10),
      lastDate: now,
      initialDate: start.isAfter(now) ? now : start,
    );
    if (d == null || !mounted) return;
    final t = await pickTime(context, initial: Hm(start.hour, start.minute), title: 'What time?');
    if (t == null) return;
    var at = DateTime(d.year, d.month, d.day, t.h, t.m);
    if (at.isAfter(now)) at = now;
    setState(() => q.since = at.toIso8601String());
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.quit == null;
    return EditorFrame(
      title: isNew ? 'Quit a habit' : 'Edit',
      saveText: isNew ? 'Start the clock' : 'Save',
      onSave: _canSave ? _save : null,
      onDelete: isNew ? null : () => Navigator.pop(context, 'delete'),
      children: [
        Center(
          child: EmojiPick(
            emoji: q.emoji,
            bg: HabitColor.of(q.color).soft,
            onPick: (e) => setState(() => q.emoji = e),
          ),
        ),
        const SizedBox(height: 22),
        Label(q.private ? 'What are you quitting? (optional)' : 'What are you quitting?'),
        Field(_name, hint: 'Smoking', autofocus: isNew, onChanged: (_) => setState(() {})),
        const SizedBox(height: 12),
        Field(_note, hint: 'Why it matters (optional)', maxLines: 3),
        const SizedBox(height: 18),
        Label('Keep it private', trailing: Toggle(value: q.private, onChanged: (v) => setState(() => q.private = v))),
        Text(
          q.private
              ? 'Shows as “Private” with a 🔒 in the app and on widgets. Only this screen shows the name and why.'
              : 'Turn on to hide the name and why everywhere but here.',
          style: T.tiny,
        ),
        const SizedBox(height: 22),
        const Label('Color'),
        ColorDots(value: q.color, onChanged: (c) => setState(() => q.color = c)),
        const SizedBox(height: 22),
        Label('Clean since', trailing: Text(whenLabel(q.startAt), style: T.small)),
        Wrap(spacing: 8, children: [
          Chip2('Right now', on: false, onTap: () => setState(() => q.since = DateTime.now().toIso8601String())),
          Chip2('Pick a date…', on: false, onTap: _pickSince),
        ]),
      ],
    );
  }
}
