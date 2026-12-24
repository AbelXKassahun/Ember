import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../core/dates.dart';
import 'bridge.dart';
import 'disk.dart';
import 'models.dart';

/// All app data lives here. Screens listen to it and redraw on change.
class Store extends ChangeNotifier {
  Store._();
  static final Store i = Store._();

  Settings settings = Settings();
  List<Habit> habits = [];
  List<Task> tasks = [];
  List<Quit> quits = [];
  bool loaded = false;
  Timer? _saveTimer;

  Future<void> load() async {
    final raw = await Bridge.load();
    _read(raw);
    // The desktop demo starts fresh each time, in its own file (see disk.dart).
    if (const bool.fromEnvironment('DEMO') && (isDesktop || !settings.onboarded)) seedDemo();
    loaded = true;
    notifyListeners();
  }

  /// Reads state again, after a widget or notification changed it.
  Future<void> reload() async {
    _read(await Bridge.load());
    notifyListeners();
  }

  void _read(String? raw) {
    if (raw == null || raw.isEmpty) return;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      settings = Settings.fromJson(j['settings'] ?? {});
      habits = (j['habits'] as List? ?? []).map((e) => Habit.fromJson(e)).toList();
      tasks = (j['tasks'] as List? ?? []).map((e) => Task.fromJson(e)).toList();
      quits = (j['quits'] as List? ?? []).map((e) => Quit.fromJson(e)).toList();
    } catch (e) {
      debugPrint('Bad saved state: $e');
    }
  }

  String toJson() => jsonEncode({
        'v': 1,
        'settings': settings.toJson(),
        'habits': habits.map((h) => h.toJson()).toList(),
        'tasks': tasks.map((t) => t.toJson()).toList(),
        'quits': quits.map((q) => q.toJson()).toList(),
      });

  void _commit() {
    notifyListeners();
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 250), () => Bridge.save(toJson()));
  }

  Future<void> flush() async {
    _saveTimer?.cancel();
    await Bridge.save(toJson());
  }

  // ---------- settings ----------

  void finishOnboarding({required String name, required String planTime, required List<Habit> picked}) {
    settings
      ..name = name
      ..planTime = planTime
      ..onboarded = true;
    habits = [...habits, ...picked];
    _commit();
  }

  void setPlanTime(String hm) {
    settings.planTime = hm;
    _commit();
  }

  void setName(String name) {
    settings.name = name;
    _commit();
  }

  void setMission(String mission) {
    settings.mission = mission;
    _commit();
  }

  /// Average of the days that had something due, over the last [span] days.
  double average({int span = 30}) {
    final t = today();
    var sum = 0.0, n = 0;
    for (var i = 0; i < span; i++) {
      final d = addDays(t, -i);
      if (d.isBefore(firstDay)) break;
      final (_, total) = score(d);
      if (total == 0) continue;
      sum += progress(d);
      n++;
    }
    return n == 0 ? 0 : sum / n;
  }

  // ---------- habits ----------

  void saveHabit(Habit h) {
    final i = habits.indexWhere((x) => x.id == h.id);
    if (i == -1) {
      habits.add(h);
    } else {
      habits[i] = h;
    }
    _commit();
  }

  void deleteHabit(String id) {
    habits.removeWhere((h) => h.id == id);
    _commit();
  }

  /// One tap on a habit's check: one more tick, or clear it once full.
  /// Returns the new streak when this tap finished the day.
  int? toggleHabit(Habit h, DateTime day) {
    final was = h.isDone(day);
    h.tap(day);
    _commit();
    return !was && h.isDone(day) ? h.currentStreak() : null;
  }

  /// Done or not done in one go. For charts and past days.
  void toggleHabitDay(Habit h, DateTime day) {
    h.toggleDay(day);
    _commit();
  }

  /// Habits for one day's list: due ones, plus weekly ones the week still needs.
  List<Habit> dueOn(DateTime day) => habits.where((h) => h.showsOn(day)).toList()
    ..sort((a, b) => (Hm.tryParse(a.reminder)?.minutes ?? 9999).compareTo(Hm.tryParse(b.reminder)?.minutes ?? 9999));

  // ---------- quits ----------

  void saveQuit(Quit q) {
    final i = quits.indexWhere((x) => x.id == q.id);
    if (i == -1) {
      quits.add(q);
    } else {
      quits[i] = q;
    }
    _commit();
  }

  void deleteQuit(String id) {
    quits.removeWhere((q) => q.id == id);
    _commit();
  }

  /// Logs a slip and restarts the clock.
  void slip(Quit q, [DateTime? at]) {
    q.slips = [...q.slips, (at ?? DateTime.now()).toIso8601String()]..sort();
    _commit();
  }

  void undoSlip(Quit q) {
    if (q.slips.isEmpty) return;
    q.slips = q.slips.sublist(0, q.slips.length - 1);
    _commit();
  }

  // ---------- tasks ----------

  void saveTask(Task t) {
    final i = tasks.indexWhere((x) => x.id == t.id);
    if (i == -1) {
      tasks.add(t);
    } else {
      tasks[i] = t;
    }
    _commit();
  }

  void deleteTask(String id) {
    tasks.removeWhere((t) => t.id == id);
    _commit();
  }

  /// Ticking a task ticks its steps too.
  void toggleTask(Task t) {
    t.done = !t.done;
    if (t.done) {
      for (final s in t.subs) {
        s.done = true;
      }
    }
    _commit();
  }

  /// Ticking the last step finishes the task. Clearing one opens it again.
  void toggleSub(Task t, SubTask s) {
    s.done = !s.done;
    t.done = t.subs.every((x) => x.done);
    _commit();
  }

  /// Puts a task on a day, with or without a time. A null [day] sends it to the inbox.
  void placeTask(Task t, DateTime? day, [Hm? time]) {
    t.date = day == null ? '' : keyOf(day);
    t.time = day == null ? null : time?.key;
    _commit();
  }

  void resizeTask(Task t, int mins) {
    t.mins = mins;
    _commit();
  }

  /// Moves tasks to another day and keeps their times. Returns the undo.
  VoidCallback moveTasks(List<Task> list, DateTime day) {
    final old = {for (final t in list) t.id: t.date};
    for (final t in list) {
      t.date = keyOf(day);
    }
    _commit();
    return () {
      for (final t in tasks) {
        final d = old[t.id];
        if (d != null) t.date = d;
      }
      _commit();
    };
  }

  /// Tasks with no day yet.
  List<Task> get inbox => tasks.where((t) => t.inInbox && !t.done).toList();

  /// Open tasks from days that are over, oldest first.
  List<Task> get late {
    final k = keyOf(today());
    return tasks.where((t) => !t.inInbox && !t.done && t.date.compareTo(k) < 0).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
  }

  /// (done, total) tasks in the week starting on [monday]. Habits are not counted.
  (int, int) weekTasks(DateTime monday) {
    var done = 0, total = 0;
    for (var i = 0; i < 7; i++) {
      for (final t in tasksOn(addDays(monday, i))) {
        total++;
        if (t.done) done++;
      }
    }
    return (done, total);
  }

  List<Task> tasksOn(DateTime day) {
    final k = keyOf(day);
    return tasks.where((t) => t.date == k).toList()
      ..sort((a, b) => (Hm.tryParse(a.time)?.minutes ?? 9999).compareTo(Hm.tryParse(b.time)?.minutes ?? 9999));
  }

  // ---------- progress ----------

  /// (done, total) for one day, habits and tasks together.
  (int, int) score(DateTime day) {
    var done = 0, total = 0;
    for (final h in habits) {
      if (h.isDue(day)) {
        total++;
        if (h.isDone(day)) done++;
      } else if (h.isDone(day)) {
        done++;
        total++;
      }
    }
    for (final t in tasksOn(day)) {
      total++;
      if (t.done) done++;
    }
    return (done, total);
  }

  double progress(DateTime day) {
    final (d, t) = score(day);
    return t == 0 ? 0 : d / t;
  }

  /// 0..4, for the git-style heatmap.
  int heatLevel(DateTime day) {
    final (d, t) = score(day);
    if (t == 0 || d == 0) return 0;
    final r = d / t;
    if (r < 0.34) return 1;
    if (r < 0.67) return 2;
    if (r < 1) return 3;
    return 4;
  }

  /// Days in a row where you did at least half of the day. Today counts once it gets there.
  int dayStreak() {
    var d = today();
    if (progress(d) < 0.5) d = addDays(d, -1);
    var n = 0;
    for (var i = 0; i < 3650; i++) {
      final (_, t) = score(d);
      if (t == 0) {
        d = addDays(d, -1);
        if (d.isBefore(firstDay)) break;
        continue;
      }
      if (progress(d) < 0.5) break;
      n++;
      d = addDays(d, -1);
    }
    return n;
  }

  DateTime get firstDay {
    var first = today();
    for (final h in habits) {
      if (h.start.isBefore(first)) first = h.start;
    }
    for (final t in tasks) {
      if (t.inInbox) continue;
      final d = parseKey(t.date);
      if (d.isBefore(first)) first = d;
    }
    return first;
  }

  int get totalChecks => habits.fold(0, (s, h) => s + h.done.length) + tasks.where((t) => t.done).length;

  // ---------- demo data for previews ----------

  void seedDemo() {
    final r = Random(7);
    final t0 = today();
    final start = keyOf(addDays(t0, -120));
    Habit mk(String n, String e, int c, Set<int> days, List<String> rem, double p, {int? perWeek, int perDay = 1}) {
      final h = Habit(
          id: newId() + n, name: n, emoji: e, color: c, days: days, reminders: rem, created: start, perWeek: perWeek, perDay: perDay);
      for (var i = 1; i < 120; i++) {
        final d = addDays(t0, -i);
        if ((h.isDue(d) || h.weekly) && r.nextDouble() < p * (0.6 + i / 300)) h.done.add(keyOf(d));
      }
      for (var i = 1; i < 6; i++) {
        h.done.add(keyOf(addDays(t0, -i)));
      }
      return h;
    }

    settings = Settings(name: 'Abel', onboarded: true);
    habits = [
      mk('Drink water', '💧', 0, {1, 2, 3, 4, 5, 6, 7}, ['08:00', '13:00', '18:00'], .9, perDay: 3),
      mk('Meditate', '🧘', 1, {1, 2, 3, 4, 5, 6, 7}, ['07:00'], .7),
      mk('Stretch', '🤸', 2, {1, 2, 3, 4, 5, 6, 7}, ['18:00'], .45, perWeek: 3),
      mk('Read 10 pages', '📚', 3, {1, 2, 3, 4, 5}, ['21:00'], .5),
    ];
    habits[0].setCount(t0, 2);
    final now = DateTime.now();
    quits = [
      Quit(id: 'q1', name: 'Smoking', emoji: '🚭', since: now.subtract(const Duration(days: 80)).toIso8601String(), slips: [
        now.subtract(const Duration(days: 61, hours: 3)).toIso8601String(),
        now.subtract(const Duration(days: 23, hours: 5)).toIso8601String(),
      ]),
      Quit(id: 'q2', name: 'Late-night scrolling', private: true, since: now.subtract(const Duration(days: 9, hours: 14)).toIso8601String()),
    ];
    tasks = [
      Task(id: 'a', title: 'Ship the landing page', note: 'Hero + pricing', emoji: '🚀', date: keyOf(t0), time: '10:00', done: true),
      Task(id: 'b', title: 'Call mom', emoji: '📞', color: 2, date: keyOf(t0), time: '13:30'),
      Task(id: 'c', title: 'Gym, legs', emoji: '🏋️', color: 1, date: keyOf(t0), time: '18:30'),
    ];
    if (isDesktop) _seedWeek(t0);
  }

  /// A planned week for the desktop demo.
  void _seedWeek(DateTime t0) {
    final mon = weekStart(t0);
    List<SubTask> steps(List<String> names, int done) =>
        [for (var i = 0; i < names.length; i++) SubTask(id: '${names[i]}$i', title: names[i], done: i < done)];
    Task on(String id, int day, String? time, int mins, String title, String emoji, int color, {List<SubTask>? subs, bool? done}) {
      final d = addDays(mon, day);
      return Task(
          id: id, title: title, emoji: emoji, color: color, date: keyOf(d), time: time, mins: mins, subs: subs, done: done ?? d.isBefore(t0));
    }

    tasks = [
      on('w1', 0, '09:00', 90, 'Plan the week', '🗒️', 4),
      on('w2', 0, '18:00', 60, 'Gym, legs', '🏋️', 1),
      on('w3', 1, '10:00', 120, 'Write the proposal', '✍️', 0, subs: steps(['Outline', 'Prices', 'Timeline'], 3)),
      on('w4', 1, '14:00', 45, 'Dentist', '🦷', 3, done: false),
      on('w5', 2, '09:30', 60, 'Call the bank', '🏦', 2),
      on('w6', 2, '10:00', 60, 'Reply to emails', '📧', 4),
      on('w7', 3, '09:00', 180, 'Landing page', '🚀', 0, subs: steps(['Hero section', 'Pricing table', 'Contact form', 'Test on phone'], 2), done: false),
      on('w8', 3, '13:30', 30, 'Call mom', '📞', 2, done: false),
      on('w9', 3, '18:00', 60, 'Gym, back', '🏋️', 1, done: false),
      on('w10', 3, null, 60, 'Buy coffee', '☕', 4, done: false),
      on('w11', 4, '11:00', 90, 'Edit the demo video', '🎬', 3, subs: steps(['Cut', 'Captions', 'Export'], 0), done: false),
      on('w12', 4, null, 60, 'Pay rent', '🏠', 0, done: false),
      on('w13', 5, '10:00', 120, 'Clean the flat', '🧹', 1, subs: steps(['Kitchen', 'Bathroom', 'Floors'], 0), done: false),
      on('w14', 6, '17:00', 60, 'Read', '📚', 2, done: false),
      Task(id: 'i1', title: 'Renew passport', emoji: '✈️', color: 3, date: '', subs: steps(['Photos', 'Fill the form', 'Book a slot'], 1)),
      Task(id: 'i2', title: 'Fix the shelf', emoji: '🔧', color: 4, date: '', mins: 45),
      Task(id: 'i3', title: 'Pick a gift for Sara', emoji: '🎁', color: 2, date: '', mins: 30),
    ];
  }
}
