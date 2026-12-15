import 'package:flutter/material.dart';

import '../core/dates.dart';
import '../core/theme.dart';
import '../data/bridge.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../ui/kit.dart';
import '../ui/panda.dart';
import 'editors.dart';
import 'shell.dart';

class _Idea {
  final String name, emoji, time;
  final int color;
  final Set<int> days;
  const _Idea(this.name, this.emoji, this.color, this.time, [this.days = const {1, 2, 3, 4, 5, 6, 7}]);
}

const _ideas = [
  _Idea('Drink water', '💧', 0, '08:00'),
  _Idea('Meditate', '🧘', 1, '07:00'),
  _Idea('Stretch', '🤸', 2, '18:00', {1, 3, 5}),
  _Idea('Read', '📚', 3, '21:00'),
  _Idea('Walk', '🚶', 1, '17:30'),
  _Idea('Journal', '✍️', 4, '22:00'),
  _Idea('Workout', '🏋️', 0, '06:30', {1, 2, 4, 5}),
  _Idea('No phone in bed', '📵', 2, '22:30'),
];

class Onboarding extends StatefulWidget {
  const Onboarding({super.key});

  @override
  State<Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<Onboarding> {
  final _pages = PageController();
  final _name = TextEditingController();
  int page = 0;
  final List<Habit> picked = [];
  Hm planTime = const Hm(21, 30);

  static const count = 5;

  @override
  void dispose() {
    _pages.dispose();
    _name.dispose();
    super.dispose();
  }

  void _go(int to) {
    FocusScope.of(context).unfocus();
    setState(() => page = to);
    _pages.animateToPage(to, duration: const Duration(milliseconds: 560), curve: Curves.easeInOutCubic);
  }

  bool get _canNext => switch (page) {
        1 => _name.text.trim().isNotEmpty,
        2 => picked.isNotEmpty,
        _ => true,
      };

  Future<void> _next() async {
    if (page == 3) await Bridge.askNotifications();
    if (page == count - 1) {
      Store.i.finishOnboarding(name: _name.text.trim(), planTime: planTime.key, picked: picked);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(fadeRoute(const Shell()));
      return;
    }
    _go(page + 1);
  }

  String get _cta => switch (page) {
        0 => "Let's go",
        3 => 'Turn on reminders',
        4 => 'Start my day',
        _ => 'Continue',
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: Column(children: [
          SizedBox(
            height: 56,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                AnimatedOpacity(
                  duration: M.mid,
                  opacity: page > 0 && page < count - 1 ? 1 : 0,
                  child: IgnorePointer(
                    ignoring: page == 0 || page == count - 1,
                    child: RoundIconButton(Icons.arrow_back_rounded, onTap: () => _go(page - 1), size: 40),
                  ),
                ),
                const Spacer(),
                _Dots(page: page, count: count),
                const Spacer(),
                const SizedBox(width: 40),
              ]),
            ),
          ),
          Expanded(
            child: PageView(
              controller: _pages,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _Parallax(controller: _pages, index: 0, child: const _Welcome()),
                _Parallax(controller: _pages, index: 1, child: _NamePage(_name, () => setState(() {}), _next)),
                _Parallax(
                    controller: _pages, index: 2, child: _HabitsPage(picked: picked, onChanged: () => setState(() {}))),
                _Parallax(
                    controller: _pages,
                    index: 3,
                    child: _WindDown(value: planTime, onChanged: (t) => planTime = t, picked: picked)),
                _Parallax(controller: _pages, index: 4, child: _Ready(name: _name.text.trim(), count: picked.length)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
            child: Column(children: [
              PrimaryButton(_cta, onTap: _canNext ? _next : null),
              if (page == 3)
                TextButton(
                  onPressed: () => _go(4),
                  child: Text('Maybe later', style: T.small),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Dots where the current one stretches into a pill.
class _Dots extends StatelessWidget {
  final int page, count;
  const _Dots({required this.page, required this.count});

  @override
  Widget build(BuildContext context) => Row(
        children: List.generate(
          count,
          (i) => AnimatedContainer(
            duration: M.mid,
            curve: Curves.easeOutBack,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == page ? 22 : 7,
            height: 7,
            decoration: BoxDecoration(
              color: i <= page ? C.orange : C.faint,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
      );
}

/// Content drifts slower than the page, for depth.
class _Parallax extends StatelessWidget {
  final PageController controller;
  final int index;
  final Widget child;
  const _Parallax({required this.controller, required this.index, required this.child});

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: controller,
        builder: (context, child) {
          final p = controller.hasClients && controller.position.haveDimensions ? controller.page ?? 0 : 0.0;
          final d = (index - p).clamp(-1.0, 1.0);
          return Opacity(
            opacity: (1 - d.abs() * 1.2).clamp(0, 1),
            child: Transform.translate(offset: Offset(d * 120, 0), child: child),
          );
        },
        child: child,
      );
}

class _Blob extends StatelessWidget {
  final Widget child;
  final Color color;
  const _Blob({required this.child, this.color = C.peach});

  @override
  Widget build(BuildContext context) => Stack(alignment: Alignment.center, children: [
        Container(width: 230, height: 230, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        child,
      ]);
}

class _Welcome extends StatelessWidget {
  const _Welcome();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const _Blob(child: Panda(size: 210, mood: Mood.wave)),
          const SizedBox(height: 40),
          Enter(delay: 200, child: Text("Hi, I'm Momo", style: T.h1.copyWith(fontSize: 34))),
          const SizedBox(height: 10),
          Enter(
            delay: 350,
            child: Text('I help you build better days,\none small habit at a time.',
                textAlign: TextAlign.center, style: T.body.copyWith(color: C.muted, height: 1.4)),
          ),
        ]),
      );
}

class _NamePage extends StatelessWidget {
  final TextEditingController c;
  final VoidCallback onChanged;
  final VoidCallback onDone;
  const _NamePage(this.c, this.onChanged, this.onDone);

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(height: 30),
          const Panda(size: 90, body: false),
          const SizedBox(height: 22),
          Text('What should\nI call you?', style: T.h1),
          const SizedBox(height: 26),
          TextField(
            controller: c,
            onChanged: (_) => onChanged(),
            onSubmitted: (_) => c.text.trim().isNotEmpty ? onDone() : null,
            textCapitalization: TextCapitalization.words,
            style: T.h2.copyWith(fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              hintText: 'Your name',
              hintStyle: T.h2.copyWith(color: C.faint, fontWeight: FontWeight.w600),
              filled: true,
              fillColor: C.card,
              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
            ),
          ),
        ]),
      );
}

class _HabitsPage extends StatelessWidget {
  final List<Habit> picked;
  final VoidCallback onChanged;
  const _HabitsPage({required this.picked, required this.onChanged});

  Habit? _find(String name) => picked.where((h) => h.name == name).firstOrNull;

  Future<void> _edit(BuildContext context, Habit h) async {
    final r = await Navigator.of(context).push(sheetRoute(HabitEditor(habit: h)));
    if (r is Habit) {
      picked[picked.indexWhere((x) => x.id == h.id)] = r;
    } else if (r == 'delete') {
      picked.removeWhere((x) => x.id == h.id);
    }
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final custom = picked.where((h) => !_ideas.any((i) => i.name == h.name)).toList();
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      physics: const BouncingScrollPhysics(),
      children: [
        const SizedBox(height: 12),
        Text('Pick habits\nto start with', style: T.h1),
        const SizedBox(height: 6),
        Text('Tap to add. Tap again to set days and time.', style: T.small),
        const SizedBox(height: 20),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.45,
          children: [
            for (var i = 0; i < _ideas.length; i++)
              Enter(
                delay: 50 * i,
                child: _IdeaCard(
                  idea: _ideas[i],
                  habit: _find(_ideas[i].name),
                  onTap: () {
                    final idea = _ideas[i];
                    final h = _find(idea.name);
                    if (h == null) {
                      picked.add(Habit(
                          id: newId(),
                          name: idea.name,
                          emoji: idea.emoji,
                          color: idea.color,
                          days: {...idea.days},
                          reminder: idea.time));
                      onChanged();
                    } else {
                      _edit(context, h);
                    }
                  },
                  onRemove: () {
                    picked.removeWhere((h) => h.name == _ideas[i].name);
                    onChanged();
                  },
                ),
              ),
            for (final h in custom)
              _IdeaCard(
                idea: _Idea(h.name, h.emoji, h.color, h.reminder ?? ''),
                habit: h,
                onTap: () => _edit(context, h),
                onRemove: () {
                  picked.remove(h);
                  onChanged();
                },
              ),
            Pressable(
              onTap: () async {
                final r = await Navigator.of(context).push(sheetRoute(const HabitEditor()));
                if (r is Habit) {
                  picked.add(r);
                  onChanged();
                }
              },
              child: DottedCard(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(Icons.add_rounded, color: C.orange, size: 28),
                  const SizedBox(height: 4),
                  Text('Your own', style: T.label.copyWith(color: C.orange)),
                ]),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}

class _IdeaCard extends StatelessWidget {
  final _Idea idea;
  final Habit? habit;
  final VoidCallback onTap, onRemove;
  const _IdeaCard({required this.idea, required this.habit, required this.onTap, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final on = habit != null;
    final col = HabitColor.of(habit?.color ?? idea.color);
    return Pressable(
      onTap: onTap,
      onLongPress: on ? onRemove : null,
      child: AnimatedContainer(
        duration: M.mid,
        curve: M.curve,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: on ? col.soft : C.card,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: on ? col.strong : Colors.transparent, width: 2),
        ),
        child: Stack(children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(habit?.emoji ?? idea.emoji, style: const TextStyle(fontSize: 26)),
            const Spacer(),
            Text(habit?.name ?? idea.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.label),
            AnimatedSize(
              duration: M.mid,
              child: on
                  ? Text(
                      '${habit!.frequencyLabel}${habit!.reminder != null ? ' · ${Hm.tryParse(habit!.reminder)!.label}' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.tiny)
                  : const SizedBox(width: double.infinity),
            ),
          ]),
          Positioned(
            right: 0,
            top: 0,
            child: AnimatedScale(
              duration: M.mid,
              curve: Curves.easeOutBack,
              scale: on ? 1 : 0,
              child: GestureDetector(
                onTap: onRemove,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(color: col.strong, shape: BoxShape.circle),
                  child: const Icon(Icons.check_rounded, color: Colors.white, size: 16),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class DottedCard extends StatelessWidget {
  final Widget child;
  final double radius;
  const DottedCard({super.key, required this.child, this.radius = 22});

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _DashPainter(radius),
        child: SizedBox(width: double.infinity, child: child),
      );
}

class _DashPainter extends CustomPainter {
  final double r;
  _DashPainter(this.r);

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(1), Radius.circular(r)));
    final p = Paint()
      ..color = C.orange.withValues(alpha: .5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 10) {
        canvas.drawPath(m.extractPath(d, d + 5), p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _WindDown extends StatelessWidget {
  final Hm value;
  final ValueChanged<Hm> onChanged;
  final List<Habit> picked;
  const _WindDown({required this.value, required this.onChanged, required this.picked});

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(height: 12),
          const Center(child: Panda(size: 130, mood: Mood.sleepy)),
          const SizedBox(height: 16),
          Text('When do you\nwind down?', style: T.h1),
          const SizedBox(height: 6),
          Text("I'll nudge you to plan tomorrow.", style: T.small),
          const SizedBox(height: 14),
          TimeWheel(value: value, onChanged: onChanged, height: 160),
          const SizedBox(height: 8),
        ]),
      );
}

class _Ready extends StatelessWidget {
  final String name;
  final int count;
  const _Ready({required this.name, required this.count});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const _Blob(color: C.sage, child: Panda(size: 200, mood: Mood.celebrate)),
          const SizedBox(height: 36),
          Text("You're all set${name.isEmpty ? '' : ', $name'}", textAlign: TextAlign.center, style: T.h1),
          const SizedBox(height: 10),
          Text('$count habit${count == 1 ? '' : 's'} ready. Let’s light the first flame.',
              textAlign: TextAlign.center, style: T.body.copyWith(color: C.muted)),
        ]),
      );
}
