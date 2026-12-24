import 'package:ember/core/dates.dart';

/// What one line of quick add means: "gym fri 6pm 45min".
class Quick {
  final String title;

  /// Null means the inbox.
  final DateTime? day;
  final Hm? time;
  final int? mins;
  const Quick(this.title, {this.day, this.time, this.mins});

  /// "Inbox", "Today", "Fri 25, 6:00 pm"
  String where(DateTime now) {
    final d = day;
    if (d == null) return 'Inbox';
    final t0 = dayOnly(now);
    final name = sameDay(d, t0)
        ? 'Today'
        : sameDay(d, addDays(t0, 1))
            ? 'Tomorrow'
            : '${weekdayShort[d.weekday - 1]} ${d.day}';
    return time == null ? name : '$name, ${time!.label}';
  }
}

/// "45m", "1h", "1h 30m"
String minsLabel(int m) => [if (m >= 60) '${m ~/ 60}h', if (m % 60 != 0) '${m % 60}m'].join(' ');

const _at = r'(?:\bat\s+|@\s*)';
final _ampm = RegExp('$_at?' r'\b(1[0-2]|0?[1-9])(?::([0-5]\d))?\s*(am|pm)\b', caseSensitive: false);
final _clock = RegExp('$_at?' r'\b([01]?\d|2[0-3]):([0-5]\d)\b', caseSensitive: false);
final _bareAt = RegExp('$_at' r'(1[0-2]|[1-9])\s*$', caseSensitive: false);
final _hours = RegExp(r'(?:\bfor\s+)?\b(\d+(?:\.\d+)?)\s*(?:h|hrs?|hours?)(?:\s*(\d+)\s*(?:m|mins?|minutes?))?\b', caseSensitive: false);
final _minutes = RegExp(r'(?:\bfor\s+)?\b(\d+)\s*(?:mins?|minutes?)\b', caseSensitive: false);
final _near = RegExp(r"\b(today|tonight|tomorrow|tmrw?)\b(?!['’])", caseSensitive: false);
final _long = RegExp(
    r"\b(?:on\s+)?(next\s+)?(monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b(?!['’])",
    caseSensitive: false);

/// Short names only after "on" or at the end, so "buy sun cream" keeps its sun.
final _short = RegExp(r'(?:\bon\s+(mon|tues?|wed|thu(?:rs?)?|fri|sat|sun)\b|\b(mon|tues?|wed|thu(?:rs?)?|fri|sat|sun)\s*$)',
    caseSensitive: false);

/// Reads a time typed on its own, like "6pm", "6:30 pm" or "18:30".
Hm? parseTime(String s) {
  final t = s.trim();
  final a = _ampm.firstMatch(t);
  if (a != null && a[0] == t) return _fromAmpm(a);
  final c = _clock.firstMatch(t);
  if (c != null && c[0] == t) return Hm(int.parse(c[1]!), int.parse(c[2]!));
  return null;
}

Hm _fromAmpm(RegExpMatch m) => Hm(int.parse(m[1]!) % 12 + (m[3]!.toLowerCase() == 'pm' ? 12 : 0), int.parse(m[2] ?? '0'));

Quick parseQuick(String raw, {DateTime? at}) {
  final now = at ?? DateTime.now();
  final t0 = dayOnly(now);
  var s = raw.trim();
  Hm? time;
  int? mins;
  DateTime? day;
  int? weekday;

  RegExpMatch? cut(RegExp re) {
    final m = re.firstMatch(s);
    if (m != null) s = s.replaceRange(m.start, m.end, ' ').trim();
    return m;
  }

  // Twice, because "gym at 6 fri" only ends in "at 6" once "fri" is gone.
  for (var pass = 0; pass < 2; pass++) {
    if (time == null) {
      final a = cut(_ampm);
      if (a != null) time = _fromAmpm(a);
    }
    if (time == null) {
      final c = cut(_clock);
      if (c != null) time = Hm(int.parse(c[1]!), int.parse(c[2]!));
    }
    if (mins == null) {
      final h = cut(_hours);
      if (h != null) mins = (double.parse(h[1]!) * 60).round() + int.parse(h[2] ?? '0');
    }
    if (mins == null) {
      final m = cut(_minutes);
      if (m != null) mins = int.parse(m[1]!);
    }
    if (day == null && weekday == null) {
      final n = cut(_near)?[1]?.toLowerCase();
      if (n != null) day = n.startsWith('tod') || n.startsWith('ton') ? t0 : addDays(t0, 1);
    }
    if (day == null && weekday == null) {
      final l = cut(_long);
      if (l != null) {
        weekday = weekdayLong.indexWhere((w) => w.toLowerCase() == l[2]!.toLowerCase()) + 1;
        if (l[1] != null) day = addDays(weekStart(t0), 7 + weekday - 1);
      }
    }
    if (day == null && weekday == null) {
      final w = cut(_short);
      if (w != null) {
        final k = (w[1] ?? w[2])!.toLowerCase().substring(0, 3);
        weekday = weekdayShort.indexWhere((x) => x.toLowerCase() == k) + 1;
      }
    }
    if (time == null) {
      final b = cut(_bareAt);
      if (b != null) {
        // "at 6" is most likely the evening, "at 9" the morning.
        final h = int.parse(b[1]!);
        time = Hm(h == 12 ? 12 : (h <= 6 ? h + 12 : h), 0);
      }
    }
  }

  final title = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (title.isEmpty) return Quick(raw.trim());

  final passed = time != null && time.minutes <= now.hour * 60 + now.minute;
  if (day == null && weekday != null) {
    var ahead = (weekday - t0.weekday) % 7;
    if (ahead == 0 && passed) ahead = 7;
    day = addDays(t0, ahead);
  }
  // A time with no day: today, or tomorrow when that time is already gone.
  if (day == null && time != null) day = addDays(t0, passed ? 1 : 0);

  return Quick(
    title[0].toUpperCase() + title.substring(1),
    day: day,
    time: time,
    mins: mins?.clamp(15, 12 * 60),
  );
}
