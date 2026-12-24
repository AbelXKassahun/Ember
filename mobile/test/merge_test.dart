import 'dart:convert';
import 'dart:math';

import 'package:ember/data/bridge.dart';
import 'package:ember/data/models.dart';
import 'package:ember/data/store.dart';
import 'package:flutter_test/flutter_test.dart';

/// Swaps data until both sides match, the way sync does. Returns how many messages it took.
int swap(Store a, Store b) {
  for (var i = 1; i < 6; i++) {
    if (b.mergeFrom(jsonDecode(a.toJson())) == b.syncPrint) return i;
    (a, b) = (b, a);
  }
  fail('never settled');
}

void same(Store a, Store b) => expect(a.syncPrint, b.syncPrint);
Future<void> tick() => Future.delayed(const Duration(milliseconds: 3));

/// A phone that was used before sync existed: no stamps at all.
Store oldPhone() => Store.other()
  ..mergeFrom({
    'at': {},
    'settings': {'name': 'Abel', 'planTime': '20:00', 'onboarded': true, 'mission': 'to show up'},
    'habits': [
      Habit(id: 'h', name: 'Read', created: '2026-12-01', done: {'2026-12-20', '2026-12-21'}, partial: {'2026-12-22': 1}, perDay: 2).toJson()
    ],
    'tasks': [Task(id: 't', title: 'Report', date: '2026-12-24').toJson()],
    'quits': [Quit(id: 'q', name: 'Sugar', since: '2026-12-01T10:00:00.000', slips: ['2026-12-05T09:00:00.000']).toJson()],
  });

void main() {
  late Store phone, pc;
  final day = DateTime(2026, 12, 23), other = DateTime(2026, 12, 24);
  setUp(() {
    Bridge.fileLoad = () async => null;
    Bridge.fileSave = (_) async {};
    phone = oldPhone();
    pc = Store.other();
  });

  test('an empty PC fills from the phone, and the phone loses nothing', () {
    final before = phone.toJson();
    swap(pc, phone);
    same(phone, pc);
    expect(phone.toJson(), before);
    expect((pc.settings.name, pc.settings.planTime, pc.settings.onboarded), ('Abel', '20:00', true));
    expect((pc.habits.single.done.length, pc.habits.single.partial['2026-12-22']), (2, 1));
    expect(pc.quits.single.slips.length, 1);
  });

  test('things made on both sides before pairing are all kept', () {
    pc.saveTask(Task(id: 'p', title: 'From the PC', date: ''));
    swap(phone, pc);
    same(phone, pc);
    expect(phone.tasks.map((t) => t.id).toSet(), {'t', 'p'});
  });

  test('same task changed on both: the newest wins', () async {
    swap(phone, pc);
    phone.saveTask(phone.tasks.single.copy()..title = 'Phone');
    await tick();
    pc.saveTask(pc.tasks.single.copy()..title = 'PC');
    swap(phone, pc);
    same(phone, pc);
    expect(phone.tasks.single.title, 'PC');
  });

  test('ticks on different days are all kept, and a cleared tick stays cleared', () {
    swap(phone, pc);
    phone.toggleHabitDay(phone.habits.single, day);
    pc.toggleHabitDay(pc.habits.single, other);
    pc.toggleHabitDay(pc.habits.single, DateTime(2026, 12, 20));
    swap(pc, phone);
    same(phone, pc);
    expect(phone.habits.single.done, {'2026-12-21', '2026-12-23', '2026-12-24'});
  });

  test('a deleted task stays deleted, and undo brings it back on both', () async {
    swap(phone, pc);
    final t = pc.tasks.single;
    pc.deleteTask('t');
    swap(phone, pc);
    expect(phone.tasks, isEmpty);
    swap(phone, pc);
    expect(pc.tasks, isEmpty);
    pc.saveTask(t);
    swap(pc, phone);
    same(phone, pc);
    expect(phone.tasks.single.title, 'Report');
  });

  test('a deleted habit takes its days along, and undo brings them back', () {
    swap(phone, pc);
    final h = phone.habits.single;
    phone.deleteHabit('h');
    swap(phone, pc);
    same(phone, pc);
    expect(pc.habits, isEmpty);
    phone.saveHabit(h);
    swap(phone, pc);
    same(phone, pc);
    expect(pc.habits.single.done.length, 2);
  });

  test('a removed slip is removed on both', () {
    swap(phone, pc);
    pc.undoSlip(pc.quits.single);
    phone.slip(phone.quits.single, DateTime(2026, 12, 24, 8));
    swap(phone, pc);
    same(phone, pc);
    expect(phone.quits.single.slips, ['2026-12-24T08:00:00.000']);
  });

  test('a later change wins even when this clock runs an hour behind', () {
    swap(phone, pc);
    // The other device stamped the task in our future.
    final ahead = jsonDecode(phone.toJson()) as Map<String, dynamic>;
    (ahead['at'] as Map)['t|t'] = DateTime.now().millisecondsSinceEpoch + 3600000;
    ahead['tasks'][0]['title'] = 'Ahead';
    pc.mergeFrom(ahead);
    phone.mergeFrom(ahead);
    pc.saveTask(pc.tasks.single.copy()..title = 'Later');
    swap(phone, pc);
    expect(phone.tasks.single.title, 'Later');
  });

  test('a screen holding an old copy still changes the real task', () {
    swap(phone, pc);
    final old = pc.tasks.single;
    phone.saveTask(phone.tasks.single.copy()..title = 'New name');
    swap(phone, pc);
    pc.toggleTask(old);
    expect((pc.tasks.single.title, pc.tasks.single.done), ('New name', true));
  });

  test('broken data changes nothing', () {
    final before = phone.toJson();
    expect(() => phone.mergeFrom({'at': {'t|z': 9}, 'tasks': [{'id': 'z', 'title': 5}]}), throwsA(anything));
    expect(phone.toJson(), before);
  });

  test('stamps survive a save and a load', () async {
    phone.toggleTask(phone.tasks.single);
    final copy = Store.other();
    await copy.restore(phone.toJson());
    same(phone, copy);
  });

  test('300 random edits on both sides always settle, in at most 3 messages', () {
    final r = Random(4);
    swap(phone, pc);
    for (var n = 0; n < 300; n++) {
      for (final s in [phone, pc]) {
        for (var k = r.nextInt(3); k > 0; k--) {
          final id = 'x${r.nextInt(6)}', d = DateTime(2026, 12, 1 + r.nextInt(8));
          final h = s.habits.where((h) => h.id == id).firstOrNull, q = s.quits.where((q) => q.id == id).firstOrNull;
          switch (r.nextInt(10)) {
            case 0:
              s.saveTask(Task(id: id, title: 'v${r.nextInt(99)}', date: ''));
            case 1:
              s.deleteTask(id);
            case 2:
              s.saveHabit((h?.copy() ?? Habit(id: id, name: 'h', created: '2026-12-01'))
                ..perDay = 1 + r.nextInt(3)
                ..tidy());
            case 3:
              s.deleteHabit(id);
            case 4:
              s.saveQuit(q?.copy() ?? Quit(id: id, since: '2026-12-01T00:00:00.000'));
            case 5:
              s.deleteQuit(id);
            case 6:
              if (q != null) r.nextBool() ? s.slip(q, d) : s.undoSlip(q);
            case 7:
              s.setName('n${r.nextInt(3)}');
            default:
              if (h != null) s.toggleHabit(h, d);
          }
        }
      }
      expect(swap(phone, pc), lessThanOrEqualTo(3));
      same(phone, pc);
    }
  });
}
