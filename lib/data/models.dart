import '../core/dates.dart';

String newId() => DateTime.now().microsecondsSinceEpoch.toRadixString(36);

class Habit {
  String id;
  String name;
  String emoji;
  int color;

  /// Weekdays the habit is due, when [perWeek] is null. 1 = Monday ... 7 = Sunday.
  Set<int> days;

  /// "N times a week, any days". Null means "on set days" ([days]).
  int? perWeek;

  /// Ticks needed for one day to count as done. 1 for most habits.
  int perDay;

  /// Reminder times, "HH:mm", sorted. Empty for no reminders.
  List<String> reminders;

  /// Also list it in the Today widget, next to tasks. Off by default.
  bool inList;

  /// Day key the habit started.
  String created;

  /// Day keys the habit was fully done.
  Set<String> done;

  /// Days with some ticks but not all of them yet, like 1 of 3.
  Map<String, int> partial;

  Habit({
    required this.id,
    required this.name,
    this.emoji = '✨',
    this.color = 0,
    Set<int>? days,
    this.perWeek,
    this.perDay = 1,
    List<String>? reminders,
    this.inList = false,
    String? created,
    Set<String>? done,
    Map<String, int>? partial,
  })  : days = days ?? {1, 2, 3, 4, 5, 6, 7},
        reminders = (reminders ?? [])..sort(),
        created = created ?? keyOf(today()),
        done = done ?? {},
        partial = partial ?? {};

  factory Habit.fromJson(Map<String, dynamic> j) => Habit(
        id: j['id'],
        name: j['name'],
        emoji: j['emoji'] ?? '✨',
        color: j['color'] ?? 0,
        days: (j['days'] as List).map((e) => e as int).toSet(),
        perWeek: j['perWeek'],
        perDay: j['perDay'] ?? 1,
        // Old saves had one "reminder".
        reminders: j['reminders'] != null
            ? (j['reminders'] as List).map((e) => e as String).toList()
            : [if (j['reminder'] != null) j['reminder'] as String],
        inList: j['inList'] ?? false,
        created: j['created'],
        done: (j['done'] as List).map((e) => e as String).toSet(),
        partial: (j['partial'] as Map?)?.map((k, v) => MapEntry(k as String, v as int)),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'emoji': emoji,
        'color': color,
        'days': days.toList()..sort(),
        'perWeek': perWeek,
        'perDay': perDay,
        'reminders': [...reminders]..sort(),
        'inList': inList,
        'created': created,
        'done': done.toList()..sort(),
        'partial': partial,
      };

  Habit copy() => Habit.fromJson(toJson());

  DateTime get start => parseKey(created);
  bool get weekly => perWeek != null;

  /// "7:00 am, 1:00 pm"
  String get remindersLabel => reminders.map((r) => Hm.tryParse(r)?.label ?? r).join(', ');

  /// First reminder of the day, for sorting and short labels.
  String? get reminder => reminders.isEmpty ? null : reminders.first;

  /// Strictly due: skipping it counts as a miss. A weekly habit is never due on one
  /// day; its weeks are what count.
  bool isDue(DateTime d) => !weekly && days.contains(d.weekday) && !dayOnly(d).isBefore(start);

  /// Shown in the day's list: due, or a weekly habit whose week still needs it.
  bool showsOn(DateTime d) {
    if (dayOnly(d).isBefore(start)) return false;
    if (!weekly) return isDue(d);
    if (isDone(d)) return true;
    return doneInWeek(d, skip: d) < perWeek!;
  }

  bool isDone(DateTime d) => done.contains(keyOf(d));

  /// Ticks on a day, 0..perDay.
  int count(DateTime d) {
    final k = keyOf(d);
    return done.contains(k) ? perDay : (partial[k] ?? 0);
  }

  /// One more tick. Once full, a tap clears the day.
  void tap(DateTime d) {
    final n = count(d);
    setCount(d, n >= perDay ? 0 : n + 1);
  }

  /// Done or not done, all at once. For charts and past days.
  void toggleDay(DateTime d) => setCount(d, isDone(d) ? 0 : perDay);

  void setCount(DateTime d, int n) {
    final k = keyOf(d);
    done.remove(k);
    partial.remove(k);
    if (n >= perDay) {
      done.add(k);
    } else if (n > 0) {
      partial[k] = n;
    }
  }

  /// After perDay changes: full days in [partial] move to [done].
  void tidy() {
    perDay = perDay.clamp(1, 12);
    for (final e in partial.entries.toList()) {
      if (e.value >= perDay) {
        partial.remove(e.key);
        done.add(e.key);
      }
    }
  }

  /// Done days in the Monday-to-Sunday week holding [d].
  int doneInWeek(DateTime d, {DateTime? skip}) {
    final ws = weekStart(d);
    var n = 0;
    for (var i = 0; i < 7; i++) {
      final x = addDays(ws, i);
      if (skip != null && sameDay(x, skip)) continue;
      if (isDone(x)) n++;
    }
    return n;
  }

  bool _weekMet(DateTime ws) => doneInWeek(ws) >= perWeek!;
  bool _weekBeforeStart(DateTime ws) => addDays(ws, 6).isBefore(start);

  /// "Every day", "Weekdays", "Mon · Wed · Fri", "3× a week", plus "· 2× a day".
  String get frequencyLabel {
    final String base;
    if (weekly) {
      base = perWeek == 1 ? 'Once a week' : '$perWeek× a week';
    } else if (days.length == 7) {
      base = 'Every day';
    } else if (days.length == 5 && !days.contains(6) && !days.contains(7)) {
      base = 'Weekdays';
    } else if (days.length == 2 && days.contains(6) && days.contains(7)) {
      base = 'Weekends';
    } else {
      final s = days.toList()..sort();
      base = s.map((d) => weekdayShort[d - 1]).join(' · ');
    }
    return perDay > 1 ? '$base · $perDay× a day' : base;
  }

  /// "day" or "week": what one step of the streak is.
  String get unit => weekly ? 'week' : 'day';

  /// Days in a row (weeks in a row for a weekly habit).
  /// Today (this week) does not break the streak until it is over.
  int currentStreak([DateTime? now]) {
    final end = dayOnly(now ?? DateTime.now());
    if (weekly) {
      var ws = weekStart(end);
      var n = 0;
      if (!_weekMet(ws)) ws = addDays(ws, -7);
      while (!_weekBeforeStart(ws) && _weekMet(ws)) {
        n++;
        ws = addDays(ws, -7);
      }
      return n;
    }
    var d = end;
    var n = 0;
    if (!isDone(d)) d = addDays(d, -1);
    while (!d.isBefore(start)) {
      if (isDone(d)) {
        n++;
      } else if (isDue(d)) {
        break;
      }
      d = addDays(d, -1);
    }
    return n;
  }

  int bestStreak([DateTime? now]) {
    final end = dayOnly(now ?? DateTime.now());
    var best = 0, run = 0;
    if (weekly) {
      final cur = weekStart(end);
      for (var ws = weekStart(start); !ws.isAfter(cur); ws = addDays(ws, 7)) {
        if (_weekMet(ws)) {
          run++;
          if (run > best) best = run;
        } else if (!sameDay(ws, cur)) {
          run = 0;
        }
      }
      return best;
    }
    for (var d = start; !d.isAfter(end); d = addDays(d, 1)) {
      if (isDone(d)) {
        run++;
        if (run > best) best = run;
      } else if (isDue(d) && !sameDay(d, end)) {
        run = 0;
      }
    }
    return best;
  }

  /// Misses in a row, up to yesterday (last week for a weekly habit).
  /// The "procrastination" count, in [unit]s.
  int slipping([DateTime? now]) {
    final end = dayOnly(now ?? DateTime.now());
    var n = 0;
    if (weekly) {
      var ws = addDays(weekStart(end), -7);
      while (!_weekBeforeStart(ws) && !_weekMet(ws)) {
        n++;
        ws = addDays(ws, -7);
      }
      return n;
    }
    var d = addDays(end, -1);
    while (!d.isBefore(start)) {
      if (isDone(d)) break;
      if (isDue(d)) n++;
      d = addDays(d, -1);
    }
    return n;
  }

  /// How well it went over the last [span] days (0..1).
  /// Weekly habits: each week scores done/perWeek (at most 1).
  double rate({int span = 30, DateTime? now}) {
    final end = dayOnly(now ?? DateTime.now());
    if (weekly) {
      var sum = 0.0;
      var n = 0;
      final cur = weekStart(end);
      for (var i = 0; i * 7 < span; i++) {
        final ws = addDays(cur, -7 * i);
        if (_weekBeforeStart(ws)) break;
        final c = doneInWeek(ws);
        if (i == 0 && c < perWeek!) continue; // this week still open
        sum += (c / perWeek!).clamp(0, 1);
        n++;
      }
      return n == 0 ? 0 : sum / n;
    }
    var due = 0, hit = 0;
    for (var i = 0; i < span; i++) {
      final d = addDays(end, -i);
      if (d.isBefore(start)) break;
      final isToday = i == 0;
      if (isDue(d)) {
        if (isToday && !isDone(d)) continue; // today still open
        due++;
        if (isDone(d)) hit++;
      }
    }
    return due == 0 ? 0 : hit / due;
  }
}

/// A small step inside a task.
class SubTask {
  String id;
  String title;
  bool done;

  SubTask({required this.id, required this.title, this.done = false});

  factory SubTask.fromJson(Map<String, dynamic> j) => SubTask(id: j['id'], title: j['title'] ?? '', done: j['done'] ?? false);

  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'done': done};
}

class Task {
  String id;
  String title;
  String note;
  String emoji;
  int color;

  /// Day key. Empty while the task sits in the inbox, with no day yet.
  String date;

  /// "HH:mm" or null.
  String? time;

  /// How long it takes. Sets the card's height on the week calendar.
  int mins;
  bool remind;
  bool done;

  /// Steps inside this task.
  List<SubTask> subs;

  Task({
    required this.id,
    required this.title,
    this.note = '',
    this.emoji = '📌',
    this.color = 0,
    required this.date,
    this.time,
    this.mins = 60,
    this.remind = true,
    this.done = false,
    List<SubTask>? subs,
  }) : subs = subs ?? [];

  factory Task.fromJson(Map<String, dynamic> j) => Task(
        id: j['id'],
        title: j['title'],
        note: j['note'] ?? '',
        emoji: j['emoji'] ?? '📌',
        color: j['color'] ?? 0,
        date: j['date'],
        time: j['time'],
        mins: j['mins'] ?? 60,
        remind: j['remind'] ?? true,
        done: j['done'] ?? false,
        subs: (j['subs'] as List? ?? []).map((e) => SubTask.fromJson(e)).toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'note': note,
        'emoji': emoji,
        'color': color,
        'date': date,
        'time': time,
        'mins': mins,
        'remind': remind,
        'done': done,
        'subs': subs.map((s) => s.toJson()).toList(),
      };

  Task copy() => Task.fromJson(toJson());

  bool get inInbox => date.isEmpty;
  int get subsDone => subs.where((s) => s.done).length;
}

class Settings {
  String name;

  /// When the app asks you to plan tomorrow. "HH:mm".
  String planTime;
  bool onboarded;

  /// One line on the big orange card, like "to become happier".
  String mission;

  Settings({this.name = '', this.planTime = '21:30', this.onboarded = false, this.mission = ''});

  factory Settings.fromJson(Map<String, dynamic> j) => Settings(
        name: j['name'] ?? '',
        planTime: j['planTime'] ?? '21:30',
        onboarded: j['onboarded'] ?? false,
        mission: j['mission'] ?? '',
      );

  Map<String, dynamic> toJson() => {'name': name, 'planTime': planTime, 'onboarded': onboarded, 'mission': mission};
}

/// A habit to quit. Tracks the time since the last slip.
class Quit {
  String id;
  String name;

  /// Why it matters. Optional.
  String note;
  String emoji;
  int color;

  /// Hides the name, note and emoji everywhere except the editor.
  bool private;

  /// When the clean run started, as an ISO date-time.
  String since;

  /// Every slip, as ISO date-times, oldest first.
  List<String> slips;

  Quit({
    required this.id,
    this.name = '',
    this.note = '',
    this.emoji = '🚭',
    this.color = 0,
    this.private = false,
    String? since,
    List<String>? slips,
  })  : since = since ?? DateTime.now().toIso8601String(),
        slips = (slips ?? [])..sort();

  factory Quit.fromJson(Map<String, dynamic> j) => Quit(
        id: j['id'],
        name: j['name'] ?? '',
        note: j['note'] ?? '',
        emoji: j['emoji'] ?? '🚭',
        color: j['color'] ?? 0,
        private: j['private'] ?? false,
        since: j['since'],
        slips: (j['slips'] as List? ?? []).map((e) => e as String).toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'note': note,
        'emoji': emoji,
        'color': color,
        'private': private,
        'since': since,
        'slips': [...slips]..sort(),
      };

  Quit copy() => Quit.fromJson(toJson());

  /// What screens and widgets show. "Private" hides the real name.
  String get shownName => private ? 'Private' : (name.isEmpty ? 'Quitting' : name);
  String get shownNote => private ? '' : note;
  String get shownEmoji => private ? '🔒' : emoji;

  DateTime get startAt => DateTime.parse(since);
  DateTime get startDay => dayOnly(startAt);

  /// When the clock last started: the last slip, or the start.
  DateTime get lastAt => slips.isEmpty ? startAt : DateTime.parse(slips.last);

  Duration elapsed([DateTime? now]) {
    final d = (now ?? DateTime.now()).difference(lastAt);
    return d.isNegative ? Duration.zero : d;
  }

  /// Whole days clean right now.
  int days([DateTime? now]) => elapsed(now).inDays;

  /// Longest clean run so far, the current one included.
  Duration best([DateTime? now]) {
    final points = [startAt, ...slips.map(DateTime.parse), now ?? DateTime.now()];
    var b = Duration.zero;
    for (var i = 1; i < points.length; i++) {
      final d = points[i].difference(points[i - 1]);
      if (d > b) b = d;
    }
    return b;
  }

  bool slippedOn(DateTime d) => slips.any((s) => sameDay(DateTime.parse(s), d));

  /// Share of days without a slip over the last [span] days (0..1).
  double cleanRate({int span = 30, DateTime? now}) {
    final end = dayOnly(now ?? DateTime.now());
    var n = 0, clean = 0;
    for (var i = 0; i < span; i++) {
      final d = addDays(end, -i);
      if (d.isBefore(startDay)) break;
      n++;
      if (!slippedOn(d)) clean++;
    }
    return n == 0 ? 0 : clean / n;
  }
}

/// "3d 4h", "5h 20m", "12m"
String shortSpan(Duration d) {
  if (d.inDays > 0) return '${d.inDays}d ${d.inHours % 24}h';
  if (d.inHours > 0) return '${d.inHours}h ${d.inMinutes % 60}m';
  return '${d.inMinutes}m';
}
