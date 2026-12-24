import 'dart:math';

import 'package:ember/core/dates.dart';
import 'package:ember/data/models.dart';

/// Where a timed task sits in its day: which column, out of how many.
class Slot {
  final Task task;
  final int start, end;
  int col = 0;
  int cols = 1;
  Slot(this.task, this.start, this.end);
}

/// Tasks that overlap share the width side by side. Short ones count as 30 minutes,
/// because their cards are never drawn smaller than that.
List<Slot> layoutDay(List<Task> tasks) {
  final slots = [
    for (final t in tasks)
      if (Hm.tryParse(t.time) case final time?) Slot(t, time.minutes, time.minutes + max(30, t.mins)),
  ]..sort((a, b) => a.start != b.start ? a.start - b.start : b.end - a.end);

  var group = <Slot>[];
  var groupEnd = -1;
  void close() {
    final n = group.fold(0, (m, s) => max(m, s.col + 1));
    for (final s in group) {
      s.cols = n;
    }
    group = [];
  }

  for (final s in slots) {
    if (s.start >= groupEnd) close();
    final busy = {for (final g in group) if (g.end > s.start) g.col};
    while (busy.contains(s.col)) {
      s.col++;
    }
    group.add(s);
    groupEnd = max(group.length == 1 ? -1 : groupEnd, s.end);
  }
  close();
  return slots;
}

/// Minutes after midnight for a spot on the calendar, to the nearest quarter hour.
int snap(double y, double hourHeight) => ((y / hourHeight * 4).round() * 15).clamp(0, 24 * 60 - 15);

Hm hmOf(int minutes) => Hm(minutes ~/ 60, minutes % 60);
