import 'dart:io';

import 'package:ember/core/dates.dart';
import 'package:ember_desktop/disk.dart';
import 'package:ember/data/models.dart';
import 'package:ember/data/store.dart';
import 'package:ember_desktop/day_layout.dart';
import 'package:ember_desktop/reminders.dart';
import 'package:flutter_test/flutter_test.dart';

Task task(String id, {String? date, String? time, int mins = 60, List<SubTask>? subs, bool done = false}) =>
    Task(id: id, title: id, date: date ?? keyOf(today()), time: time, mins: mins, subs: subs, done: done);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final s = Store.i;
  setUp(() {
    s.habits = [];
    s.tasks = [];
    s.quits = [];
    s.settings = Settings();
  });

  test('steps finish the task, and the task finishes its steps', () {
    final t = task('a', subs: [SubTask(id: '1', title: 'x'), SubTask(id: '2', title: 'y')]);
    s.tasks = [t];
    s.toggleSub(t, t.subs[0]);
    expect(t.done, false);
    s.toggleSub(t, t.subs[1]);
    expect(t.done, true);
    s.toggleSub(t, t.subs[0]);
    expect(t.done, false);
    s.toggleTask(t);
    expect(t.subsDone, 2);
  });

  test('steps and length survive a save; old saves still open', () {
    final t = Task.fromJson(task('a', mins: 90, subs: [SubTask(id: '1', title: 'x', done: true)]).toJson());
    expect((t.mins, t.subs.single.title, t.subsDone), (90, 'x', 1));
    final old = Task.fromJson({'id': 'o', 'title': 'Old', 'date': '2026-12-01', 'time': '10:00'});
    expect((old.mins, old.subs.length), (60, 0));
  });

  test('inbox, late and moving with undo', () {
    final yesterday = keyOf(addDays(today(), -1)), tomorrow = addDays(today(), 1);
    s.tasks = [task('in', date: ''), task('late', date: yesterday, time: '09:00'), task('old done', date: yesterday, done: true)];
    expect(s.inbox.map((t) => t.id), ['in']);
    expect(s.late.map((t) => t.id), ['late']);
    expect(s.firstDay, addDays(today(), -1)); // the inbox has no date to trip over
    final undo = s.moveTasks(s.late, tomorrow);
    expect(s.tasks[1].date, keyOf(tomorrow));
    expect(s.tasks[1].time, '09:00');
    undo();
    expect(s.tasks[1].date, yesterday);
    s.placeTask(s.tasks[1], null);
    expect((s.tasks[1].inInbox, s.tasks[1].time), (true, null));
  });

  test('overlapping tasks sit side by side', () {
    final l = layoutDay([
      task('a', time: '09:00', mins: 120),
      task('b', time: '10:00'),
      task('c', time: '11:00'),
      task('d', time: '14:00'),
      task('loose'),
    ]);
    expect([for (final x in l) '${x.task.id} ${x.col}/${x.cols}'], ['a 0/2', 'b 1/2', 'c 0/1', 'd 0/1']);
  });

  test('snaps to quarter hours and stays inside the day', () {
    expect(hmOf(snap(58 * 9.3, 58)).key, '09:15');
    expect(snap(-50, 58), 0);
    expect(hmOf(snap(99999, 58)).key, '23:45');
  });

  test('reminders ring once, at their time', () {
    s.tasks = [
      task('a', time: '10:00', subs: [SubTask(id: '1', title: 'x')]),
      task('done', time: '10:00', done: true),
      task('b', time: '11:00'),
    ];
    DateTime at(int h, int m) => today().add(Duration(hours: h, minutes: m));
    expect(noticesBetween(s, at(9, 59), at(10, 0)).map((n) => n.body), ['10:00 am · 1 step left']);
    expect(noticesBetween(s, at(10, 0), at(10, 1)), isEmpty);
    expect(noticesBetween(s, at(21, 29), at(21, 30)).single.body, startsWith('2 tasks not done today'));
  });

  test('file: saves, reads back, and keeps a broken file', () async {
    final dir = await Directory.systemTemp.createTemp('ember_test');
    addTearDown(() => dir.delete(recursive: true));
    final f = File('${dir.path}/deep/ember.json');
    expect(await Disk.read(f), isNull);
    await Disk.write(f, '{"v":1}');
    await Disk.write(f, '{"v":2}');
    expect(await Disk.read(f), '{"v":2}');
    await f.writeAsString('{"v":');
    expect(await Disk.read(f), isNull);
    expect(await File('${f.path}.bad').readAsString(), '{"v":');
  });
}
