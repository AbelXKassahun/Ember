import 'dart:convert';

import 'models.dart';

/// How two copies of the data become one.
///
/// The state is cut into small parts, each with its own key:
///   s|name                 one setting
///   t|ID                 a task, steps included
///   h|ID                 a habit, without its ticks
///   d|ID|2026-12-24      one day of a habit
///   q|ID                 a quit, without its slips
///   x|ID|date and time     one slip
///
/// Every part has a stamp: when it last changed, in milliseconds. No stamp counts as 0.
/// A stamp with no part means it was deleted. For each part, the newest stamp wins.
/// Both sides run the same rules, so they always end up the same.
typedef Parts = Map<String, Object>;
typedef Stamps = Map<String, int>;

/// Day value for "fully done". Below it: how many ticks so far.
const _full = 1 << 20;

Parts split(Map<String, dynamic> state) {
  final p = <String, Object>{};
  // Settings still on their default are left out, so a fresh app never overrides a used one.
  final normal = Settings().toJson();
  for (final e in (state['settings'] as Map? ?? {}).entries) {
    if (e.value != null && e.value != normal[e.key]) p['s|${e.key}'] = e.value;
  }
  for (final t in state['tasks'] as List? ?? []) {
    p['t|${t['id']}'] = t;
  }
  for (final h in state['habits'] as List? ?? []) {
    p['h|${h['id']}'] = {...h as Map<String, dynamic>}
      ..remove('done')
      ..remove('partial');
    for (final e in (h['partial'] as Map? ?? {}).entries) {
      p['d|${h['id']}|${e.key}'] = e.value;
    }
    for (final d in h['done'] as List) {
      p['d|${h['id']}|$d'] = _full;
    }
  }
  for (final q in state['quits'] as List? ?? []) {
    p['q|${q['id']}'] = {...q as Map<String, dynamic>}..remove('slips');
    for (final s in q['slips'] as List? ?? []) {
      p['x|${q['id']}|$s'] = 1;
    }
  }
  return p;
}

Map<String, dynamic> join(Parts parts) {
  final settings = Settings().toJson();
  final tasks = [], habits = <String, Map<String, dynamic>>{}, quits = <String, Map<String, dynamic>>{};
  parts.forEach((k, v) {
    switch (k[0]) {
      case 's':
        settings[k.substring(2)] = v;
      case 't':
        tasks.add(v);
      case 'h':
        habits[k] = {...v as Map<String, dynamic>, 'done': <String>[], 'partial': <String, int>{}};
      case 'q':
        quits[k] = {...v as Map<String, dynamic>, 'slips': <String>[]};
    }
  });
  parts.forEach((k, v) {
    final last = k.substring(k.lastIndexOf('|') + 1);
    if (k[0] == 'd') {
      final h = habits[_owner(k)]!;
      if ((v as int) >= _full) {
        (h['done'] as List).add(last);
      } else {
        (h['partial'] as Map)[last] = v;
      }
    }
    if (k[0] == 'x') (quits[_owner(k)]!['slips'] as List).add(last);
  });
  return {'settings': settings, 'tasks': tasks, 'habits': [...habits.values], 'quits': [...quits.values]};
}

/// The habit a day belongs to, or the quit a slip belongs to. Null for everything else.
String? _owner(String k) => switch (k[0]) {
      'd' => 'h${k.substring(1, k.lastIndexOf('|'))}',
      'x' => 'q${k.substring(1, k.lastIndexOf('|'))}',
      _ => null,
    };

(Parts, Stamps) merge(Parts a, Stamps aAt, Parts b, Stamps bAt) {
  final parts = <String, Object>{};
  final at = <String, int>{};
  for (final k in {...a.keys, ...b.keys, ...aAt.keys, ...bAt.keys}) {
    final ta = aAt[k] ?? 0, tb = bAt[k] ?? 0;
    final v = ta > tb ? a[k] : (tb > ta ? b[k] : _tie(a[k], b[k]));
    if (v != null) parts[k] = v;
    if (ta > 0 || tb > 0) at[k] = ta > tb ? ta : tb;
  }
  dropOrphans(parts, at);
  return (parts, at);
}

/// Same age on both sides: keep what exists, then the bigger one. Any rule works, if both sides use it.
Object? _tie(Object? x, Object? y) {
  if (x == null || y == null) return x ?? y;
  if (x is int && y is int) return x > y ? x : y;
  return jsonEncode(x).compareTo(jsonEncode(y)) >= 0 ? x : y;
}

/// Days and slips go when their habit or quit goes.
void dropOrphans(Parts parts, Stamps at) {
  bool orphan(String k) {
    final o = _owner(k);
    return o != null && !parts.containsKey(o);
  }

  parts.removeWhere((k, _) => orphan(k));
  at.removeWhere((k, _) => orphan(k));
}

/// Same content gives the same text, whatever the order. For "does the other side have this already?".
String fingerprint(Parts parts, Stamps at) {
  final keys = {...parts.keys, ...at.keys}.toList()..sort();
  return jsonEncode([
    for (final k in keys) [k, at[k] ?? 0, parts[k]]
  ]);
}
