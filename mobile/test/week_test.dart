import 'package:ember/core/dates.dart';
import 'package:ember/core/theme.dart';
import 'package:ember/data/models.dart';
import 'package:ember/data/store.dart';
import 'package:ember/screens/plan.dart';
import 'package:ember/screens/shell.dart';
import 'package:ember/screens/week.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 15; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> show(WidgetTester t, Widget w) async {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 2.75;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: buildTheme(), home: w));
  await settle(t);
}

Future<void> openWeek(WidgetTester t) async {
  await show(t, const Shell());
  await t.tap(find.byIcon(Icons.calendar_view_week_rounded));
  await settle(t);
}

void main() {
  final s = Store.i;
  setUpAll(() async {
    final f = FontLoader('Urbanist');
    for (final w in [400, 500, 600, 700, 800]) {
      f.addFont(rootBundle.load('assets/fonts/Urbanist-$w.ttf'));
    }
    await f.load();
  });
  setUp(() {
    s.seedDemo();
    s.tasks = [
      Task(id: 'in', title: 'Passport', date: '', subs: [SubTask(id: '1', title: 'Photos'), SubTask(id: '2', title: 'Form')]),
      Task(id: 'day', title: 'Report', date: keyOf(today()), time: '09:00'),
      Task(id: 'late', title: 'Dentist', date: keyOf(addDays(today(), -1)), time: '14:00'),
    ];
  });

  testWidgets('hold a task and drop it on a day, then on the inbox', (t) async {
    await openWeek(t);
    final row = find.descendant(of: find.byType(WeekRow), matching: find.text('Passport'));
    final monday = weekStart(today());
    var g = await t.startGesture(t.getCenter(row));
    await t.pump(const Duration(milliseconds: 400));
    await g.moveTo(t.getCenter(find.text('Sun')));
    await t.pump();
    await g.up();
    await settle(t);
    expect(s.tasks[0].date, keyOf(addDays(monday, 6)));

    g = await t.startGesture(t.getCenter(find.descendant(of: find.byType(WeekRow), matching: find.text('Report'))));
    await t.pump(const Duration(milliseconds: 400));
    await g.moveTo(t.getCenter(find.text('Tasks with no day land here.')));
    await t.pump();
    await g.up();
    await settle(t);
    expect((s.tasks[1].inInbox, s.tasks[1].time), (true, null));
  });

  testWidgets('moving to another day keeps the time', (t) async {
    await openWeek(t);
    final g = await t.startGesture(t.getCenter(find.descendant(of: find.byType(WeekRow), matching: find.text('Report'))));
    await t.pump(const Duration(milliseconds: 400));
    await g.moveTo(t.getCenter(find.text(today().weekday == 1 ? 'Tue' : 'Mon')));
    await t.pump();
    await g.up();
    await settle(t);
    expect(s.tasks[1].date, keyOf(addDays(weekStart(today()), today().weekday == 1 ? 1 : 0)));
    expect(s.tasks[1].time, '09:00');
  });

  testWidgets('quick add, and steps open in place', (t) async {
    await openWeek(t);
    await t.enterText(find.byType(TextField), 'gym tomorrow 6pm');
    await t.pump();
    expect(find.text('Goes to: Tomorrow, 6:00 pm'), findsOneWidget);
    await t.testTextInput.receiveAction(TextInputAction.done);
    await settle(t);
    expect((s.tasks.last.title, s.tasks.last.time), ('Gym', '18:00'));

    // Adding for tomorrow can jump to next week. The inbox is there in every week.
    await t.tap(find.text('0/2'));
    await settle(t);
    await t.tap(find.text('Photos'));
    await settle(t);
    expect(s.tasks[0].subsDone, 1);
  });

  testWidgets('unfinished tasks come to today, with undo', (t) async {
    await openWeek(t);
    await t.tap(find.text('Move to today'));
    await settle(t);
    expect(s.tasks[2].date, keyOf(today()));
    await t.tap(find.text('Undo'));
    await settle(t);
    expect(s.tasks[2].date, keyOf(addDays(today(), -1)));
  });

  testWidgets('editor: a step typed but not entered is kept, and an inbox task opens', (t) async {
    await openWeek(t);
    await t.tap(find.descendant(of: find.byType(WeekRow), matching: find.text('Passport')));
    await settle(t);
    await t.enterText(find.widgetWithText(TextField, 'Add a step'), 'Book a slot');
    await t.tap(find.text('Save'));
    await settle(t);
    expect(s.tasks[0].subs.last.title, 'Book a slot');
    expect(s.tasks[0].inInbox, true);
  });

  testWidgets('plan tomorrow pulls from today and the inbox', (t) async {
    await show(t, const PlanTomorrow());
    await t.tap(find.text('+ Report'));
    await settle(t);
    await t.tap(find.text('+ Passport'));
    await settle(t);
    final tomorrow = keyOf(addDays(today(), 1));
    expect([s.tasks[0].date, s.tasks[1].date], [tomorrow, tomorrow]);
  });

  testWidgets('small phone fits', (t) async {
    t.view.physicalSize = const Size(720, 1280);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(theme: buildTheme(), home: const Scaffold(body: WeekPlan())));
    await settle(t);
    expect(find.text('Inbox'), findsOneWidget);
  });
}
