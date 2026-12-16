import '../core/dates.dart';

String newId() => DateTime.now().microsecondsSinceEpoch.toRadixString(36);

class Habit {
  String id;
  String name;
  String emoji;
  int color;

  /// Weekdays the habit is due. 1 = Monday ... 7 = Sunday.
  Set<int> days;

  /// "HH:mm", or null for no reminder.
  String? reminder;

  /// Day key the habit started.
  String created;

  /// Day keys the habit was done.
  Set<String> done;

  Habit({
    required this.id,
    required this.name,
    this.emoji = '✨',
    this.color = 0,
    Set<int>? days,
    this.reminder,
    String? created,
    Set<String>? done,
  })  : days = days ?? {1, 2, 3, 4, 5, 6, 7},
        created = created ?? keyOf(today()),
        done = done ?? {};

  factory Habit.fromJson(Map<String, dynamic> j) => Habit(
        id: j['id'],
        name: j['name'],
        emoji: j['emoji'] ?? '✨',
        color: j['color'] ?? 0,
        days: (j['days'] as List).map((e) => e as int).toSet(),
        reminder: j['reminder'],
        created: j['created'],
        done: (j['done'] as List).map((e) => e as String).toSet(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'emoji': emoji,
        'color': color,
        'days': days.toList()..sort(),
        'reminder': reminder,
        'created': created,
        'done': done.toList()..sort(),
      };

  Habit copy() => Habit.fromJson(toJson());

  DateTime get start => parseKey(created);

  bool isDue(DateTime d) => days.contains(d.weekday) && !dayOnly(d).isBefore(start);
  bool isDone(DateTime d) => done.contains(keyOf(d));

  /// "Every day", "Weekdays", "Mon · Wed · Fri"
  String get frequencyLabel {
    if (days.length == 7) return 'Every day';
    if (days.length == 5 && !days.contains(6) && !days.contains(7)) return 'Weekdays';
    if (days.length == 2 && days.contains(6) && days.contains(7)) return 'Weekends';
    final s = days.toList()..sort();
    return s.map((d) => weekdayShort[d - 1]).join(' · ');
  }

  /// Days in a row. Today does not break the streak until it is over.
  int currentStreak([DateTime? now]) {
    var d = dayOnly(now ?? DateTime.now());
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

  /// Due days missed in a row, up to yesterday. The "procrastination" count.
  int slipping([DateTime? now]) {
    var d = addDays(dayOnly(now ?? DateTime.now()), -1);
    var n = 0;
    while (!d.isBefore(start)) {
      if (isDone(d)) break;
      if (isDue(d)) n++;
      d = addDays(d, -1);
    }
    return n;
  }

  /// Share of due days done over the last [span] days (0..1).
  double rate({int span = 30, DateTime? now}) {
    final end = dayOnly(now ?? DateTime.now());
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

class Task {
  String id;
  String title;
  String note;
  String emoji;
  int color;

  /// Day key.
  String date;

  /// "HH:mm" or null.
  String? time;
  bool remind;
  bool done;

  Task({
    required this.id,
    required this.title,
    this.note = '',
    this.emoji = '📌',
    this.color = 0,
    required this.date,
    this.time,
    this.remind = true,
    this.done = false,
  });

  factory Task.fromJson(Map<String, dynamic> j) => Task(
        id: j['id'],
        title: j['title'],
        note: j['note'] ?? '',
        emoji: j['emoji'] ?? '📌',
        color: j['color'] ?? 0,
        date: j['date'],
        time: j['time'],
        remind: j['remind'] ?? true,
        done: j['done'] ?? false,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'note': note,
        'emoji': emoji,
        'color': color,
        'date': date,
        'time': time,
        'remind': remind,
        'done': done,
      };

  Task copy() => Task.fromJson(toJson());
}

class Settings {
  String name;

  /// When Momo asks you to plan tomorrow. "HH:mm".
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
