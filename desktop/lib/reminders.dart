import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:ember/core/dates.dart';
import 'package:ember/data/store.dart';

class Notice {
  final String title, body;
  const Notice(this.title, this.body);
}

/// Everything that should have rung after [from], up to and including [to].
List<Notice> noticesBetween(Store s, DateTime from, DateTime to) {
  final out = <Notice>[];
  for (var d = dayOnly(from); !d.isAfter(to); d = addDays(d, 1)) {
    bool rings(Hm? t) {
      if (t == null) return false;
      final at = DateTime(d.year, d.month, d.day, t.h, t.m);
      return at.isAfter(from) && !at.isAfter(to);
    }

    for (final t in s.tasksOn(d)) {
      final time = Hm.tryParse(t.time);
      if (!t.remind || t.done || !rings(time)) continue;
      final left = t.subs.length - t.subsDone;
      out.add(Notice('${t.emoji} ${t.title}', left > 0 ? '${time!.label} · $left ${left == 1 ? 'step' : 'steps'} left' : time!.label));
    }
    for (final h in s.habits) {
      if (!h.showsOn(d) || h.isDone(d)) continue;
      for (final r in h.reminders) {
        if (rings(Hm.tryParse(r))) out.add(Notice('${h.emoji} ${h.name}', Hm.tryParse(r)!.label));
      }
    }
    if (rings(Hm.tryParse(s.settings.planTime))) {
      final left = s.tasksOn(d).where((t) => !t.done).length;
      out.add(Notice(
        'Plan tomorrow',
        left == 0 ? 'Nothing left over from today.' : '$left ${left == 1 ? 'task' : 'tasks'} not done today. Open Ember to move them.',
      ));
    }
  }
  return out;
}

/// Shows desktop notifications while Ember is open. Nothing rings once it is closed.
class Reminders {
  static Timer? _timer;
  static DateTime _last = DateTime.now();

  static void start() {
    _last = DateTime.now();
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => _check());
  }

  static void stop() => _timer?.cancel();

  static void _check() {
    final now = DateTime.now();
    // After sleep, show what was missed, but nothing older than 12 hours.
    final oldest = now.subtract(const Duration(hours: 12));
    final from = _last.isBefore(oldest) ? oldest : _last;
    _last = now;
    for (final n in noticesBetween(Store.i, from, now)) {
      _show(n);
    }
  }

  static Future<void> _show(Notice n) async {
    // Notification bodies can hold markup, so escape it.
    final body = n.body.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');
    try {
      await Process.run('notify-send', ['--app-name=Ember', '--', n.title, body]);
    } on ProcessException catch (e) {
      debugPrint('No notify-send: $e');
    }
  }
}
