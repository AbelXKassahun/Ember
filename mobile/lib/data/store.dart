import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../core/dates.dart';
import 'bridge.dart';
import 'merge.dart' as m;
import 'models.dart';
import 'quick_add.dart';

/// All app data lives here. Screens listen to it and redraw on change.
class Store extends ChangeNotifier {
  Store._();
  static final Store i = Store._();

  /// A second store, to test two devices in one run.
  @visibleForTesting
  Store.other();

  Settings settings = Settings();
  List<Habit> habits = [];
  List<Task> tasks = [];
  List<Quit> quits = [];
  bool loaded = false;
  Timer? _saveTimer;

  /// When each part last changed, for sync. See merge.dart. Kotlin adds to it too (Data.kt).
  m.Stamps _at = {};

  /// Each part as it was at the last change, to see what the next change touched.
  Map<String, String> _seen = {};

  Future<void> load() async {
    final raw = await Bridge.load();
    _read(raw);
    if (!settings.onboarded && const bool.fromEnvironment('DEMO')) seedDemo();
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
      _at = (j['at'] as Map? ?? {}).map((k, v) => MapEntry(k as String, v as int));
      _seen = _texts(_parts());
    } catch (e) {
      debugPrint('Bad saved state: $e');
    }
  }

  Map<String, dynamic> _state() => {
        'v': 1,
        'settings': settings.toJson(),
        'habits': habits.map((h) => h.toJson()).toList(),
        'tasks': tasks.map((t) => t.toJson()).toList(),
        'quits': quits.map((q) => q.toJson()).toList(),
      };

  String toJson() => jsonEncode({..._state(), 'at': _at});

  // ---------- sync ----------

  m.Parts _parts() => m.split(_state());
  Map<String, String> _texts(m.Parts p) => p.map((k, v) => MapEntry(k, jsonEncode(v)));

  /// Stamps every part that is new, changed or gone since the last call.
  void _stamp() {
    final parts = _parts();
    final now = _texts(parts);
    final ms = DateTime.now().millisecondsSinceEpoch;
    for (final k in {...now.keys, ..._seen.keys}) {
      // Always later than the last change, even if this clock runs behind the other device's.
      if (now[k] != _seen[k]) _at[k] = max(ms, (_at[k] ?? 0) + 1);
    }
    m.dropOrphans(parts, _at);
    _seen = now;
  }

  /// What this device has, as one text that is the same on both sides once they match.
  String get syncPrint => m.fingerprint(_parts(), _at);

  /// Takes in the other device's data ([toJson] of its store). Returns its [syncPrint].
  String mergeFrom(Map<String, dynamic> other) {
    final theirs = m.split(other);
    final theirAt = (other['at'] as Map).map((k, v) => MapEntry(k as String, v as int));
    final mine = _parts();
    final before = m.fingerprint(mine, _at);
    final print = m.fingerprint(theirs, theirAt);
    final (parts, at) = m.merge(mine, _at, theirs, theirAt);
    if (m.fingerprint(parts, at) == before) return print;

    // Read it all first. If anything is broken, this throws and nothing has changed.
    final j = m.join(parts);
    final newSettings = Settings.fromJson(j['settings']);
    final newHabits = [for (final h in j['habits']) Habit.fromJson(h)..tidy()];
    final newTasks = [for (final t in j['tasks']) Task.fromJson(t)];
    final newQuits = [for (final q in j['quits']) Quit.fromJson(q)];
    settings = newSettings;
    habits = newHabits;
    tasks = newTasks;
    quits = newQuits;
    _at = at;
    _seen = _texts(_parts());
    _saveTimer?.cancel();
    Bridge.save(toJson());
    notifyListeners();
    return print;
  }

  /// Puts back a saved copy, all of it.
  Future<void> restore(String json) async {
    _read(json);
    notifyListeners();
    await flush();
  }

  // A synced change swaps in new objects. A screen may still hold the old one, so look it up first.
  Habit _habit(Habit h) => habits.firstWhere((x) => x.id == h.id, orElse: () => h);
  Task _task(Task t) => tasks.firstWhere((x) => x.id == t.id, orElse: () => t);
  Quit _quit(Quit q) => quits.firstWhere((x) => x.id == q.id, orElse: () => q);

  void _commit() {
    _stamp();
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
    h = _habit(h);
    final was = h.isDone(day);
    h.tap(day);
    _commit();
    return !was && h.isDone(day) ? h.currentStreak() : null;
  }

  /// Done or not done in one go. For charts and past days.
  void toggleHabitDay(Habit h, DateTime day) {
    _habit(h).toggleDay(day);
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
    q = _quit(q);
    q.slips = [...q.slips, (at ?? DateTime.now()).toIso8601String()]..sort();
    _commit();
  }

  void undoSlip(Quit q) {
    q = _quit(q);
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

  /// Adds what quick add understood.
  void addQuick(Quick q) => saveTask(Task(
        id: newId(),
        title: q.title,
        date: q.day == null ? '' : keyOf(q.day!),
        time: q.time?.key,
        mins: q.mins ?? 60,
        color: tasks.length % 5,
      ));

  /// Ticking a task ticks its steps too.
  void toggleTask(Task t) {
    t = _task(t);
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
    t = _task(t);
    s = t.subs.firstWhere((x) => x.id == s.id, orElse: () => s);
    s.done = !s.done;
    t.done = t.subs.every((x) => x.done);
    _commit();
  }

  /// Puts a task on a day, with or without a time. A null [day] sends it to the inbox.
  void placeTask(Task t, DateTime? day, [Hm? time]) {
    t = _task(t);
    t.date = day == null ? '' : keyOf(day);
    t.time = day == null ? null : time?.key;
    _commit();
  }

  void resizeTask(Task t, int mins) {
    _task(t).mins = mins;
    _commit();
  }

  /// Moves tasks to another day and keeps their times. Returns the undo.
  VoidCallback moveTasks(List<Task> list, DateTime day) {
    final old = {for (final t in list) t.id: t.date};
    for (final t in list) {
      _task(t).date = keyOf(day);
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
  }
}
