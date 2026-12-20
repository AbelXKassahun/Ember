import 'package:flutter/material.dart';

import '../core/dates.dart';
import '../core/theme.dart';
import '../data/bridge.dart';
import '../data/store.dart';
import '../ui/kit.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final s = Store.i;
  late final _name = TextEditingController(text: s.settings.name);
  late final _mission = TextEditingController(text: s.settings.mission);
  late Hm plan = Hm.tryParse(s.settings.planTime) ?? const Hm(21, 30);

  @override
  void dispose() {
    _name.dispose();
    _mission.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 30),
          physics: const BouncingScrollPhysics(),
          children: [
            Row(children: [
              Expanded(child: Text('Settings', style: T.h2)),
              RoundIconButton(Icons.close_rounded, onTap: () => Navigator.pop(context)),
            ]),
            const SizedBox(height: 20),
            const Label('Your name'),
            Field(_name, hint: 'Name', caps: TextCapitalization.words, onChanged: s.setName),
            const SizedBox(height: 20),
            const Label('My mission'),
            Field(_mission, hint: 'to become happier', onChanged: s.setMission),
            const SizedBox(height: 20),
            const Label('Plan tomorrow reminder'),
            TimeWheel(
              value: plan,
              onChanged: (t) {
                plan = t;
                s.setPlanTime(t.key);
              },
            ),
            const SizedBox(height: 20),
            const Label('Home screen widgets'),
            _WidgetTile('📋', 'Today', 'Tick off today’s tasks right from home', 'today'),
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Box(
                padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
                radius: 20,
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Habits in the Today list', style: T.label),
                      Text('Show today’s habits next to your tasks', style: T.small),
                    ]),
                  ),
                  Toggle(
                    value: s.settings.habitsInList,
                    onChanged: (v) => setState(() => s.setHabitsInList(v)),
                  ),
                ]),
              ),
            ),
            _WidgetTile('🔥', 'Habit commits', 'Each habit’s chart and streak, plus time since for quits. Tap to flip.', 'pulse'),
            _WidgetTile('🎯', 'Day score', 'Today’s ring and your day streak', 'momo'),
            const SizedBox(height: 20),
            PrimaryButton('Turn on reminders', color: C.brown, icon: Icons.notifications_active_rounded, onTap: () async {
              final ok = await Bridge.askNotifications();
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                behavior: SnackBarBehavior.floating,
                backgroundColor: C.raised,
                content: Text(ok ? 'Reminders are on' : 'Reminders are off. Turn them on in Android settings.',
                    style: T.label),
              ));
            }),
          ],
        ),
      ),
    );
  }
}

class _WidgetTile extends StatelessWidget {
  final String emoji, title, text, kind;
  const _WidgetTile(this.emoji, this.title, this.text, this.kind);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Pressable(
          onTap: () => Bridge.pinWidget(kind),
          child: Box(
            padding: const EdgeInsets.all(14),
            radius: 20,
            child: Row(children: [
              EmojiTile(emoji, bg: C.peachSoft),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: T.label),
                  Text(text, style: T.small),
                ]),
              ),
              const Icon(Icons.add_circle_rounded, color: C.orange),
            ]),
          ),
        ),
      );
}
