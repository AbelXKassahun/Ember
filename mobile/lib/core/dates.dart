/// Small date helpers. A day is stored as a "yyyy-MM-dd" key.
library;

DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime today() => dayOnly(DateTime.now());

String keyOf(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime parseKey(String k) {
  final p = k.split('-');
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}

/// Adds days by calendar date, so daylight-saving shifts never skip a day.
DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

/// The Monday of the week holding [d].
DateTime weekStart(DateTime d) => addDays(dayOnly(d), -(d.weekday - 1));

bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

const weekdayShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const weekdayLetter = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
const weekdayLong = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const monthShort = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const monthLong = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December'
];

/// "Thursday, 10 March"
String longDate(DateTime d) => '${weekdayLong[d.weekday - 1]}, ${d.day} ${monthLong[d.month - 1]}';

/// A time of day as minutes after midnight, stored as "HH:mm".
class Hm {
  final int h, m;
  const Hm(this.h, this.m);

  static Hm? tryParse(String? s) {
    if (s == null || !s.contains(':')) return null;
    final p = s.split(':');
    return Hm(int.parse(p[0]), int.parse(p[1]));
  }

  int get minutes => h * 60 + m;
  String get key => '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';

  /// "7:30 am"
  String get label {
    final hh = h % 12 == 0 ? 12 : h % 12;
    return '$hh:${m.toString().padLeft(2, '0')} ${h < 12 ? 'am' : 'pm'}';
  }

  static Hm now() {
    final n = DateTime.now();
    return Hm(n.hour, n.minute);
  }
}

String greeting([DateTime? at]) {
  final h = (at ?? DateTime.now()).hour;
  if (h < 5) return 'Night';
  if (h < 12) return 'Morning';
  if (h < 17) return 'Afternoon';
  return 'Evening';
}
