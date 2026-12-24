import 'package:ember/core/dates.dart';
import 'package:ember/core/theme.dart';
import 'package:ember/data/models.dart';
import 'package:ember/data/store.dart';
import 'package:ember/desktop/cards.dart';
import 'package:ember/desktop/shell.dart';
import 'package:ember/desktop/side_panel.dart';
import 'package:ember/desktop/week.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> show(WidgetTester t, [Size size = const Size(1440, 900)]) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: buildTheme(), home: const DesktopShell()));
  await settle(t);
  // Stops the timers that run while the app is open.
  addTearDown(() => t.pumpWidget(const SizedBox()));
}

Future<void> dragTo(WidgetTester t, Finder from, Offset to) async {
  final g = await t.startGesture(t.getCenter(from), kind: PointerDeviceKind.mouse);
  await t.pump(const Duration(milliseconds: 50));
  await g.moveTo(to - const Offset(20, 20));
  await t.pump(const Duration(milliseconds: 20));
  await g.moveTo(to);
  await t.pump(const Duration(milliseconds: 20));
  await g.up();
  await settle(t);
}

Finder card(String title) => find.descendant(of: find.byType(TaskCard), matching: find.text(title));

void main() {
  final s = Store.i;
  // The real font, so widths match the app.
  setUpAll(() async {
    final f = FontLoader('Urbanist');
    for (final w in [400, 500, 600, 700, 800]) {
      f.addFont(rootBundle.load('assets/fonts/Urbanist-$w.ttf'));
    }
    await f.load();
  });
  setUp(() {
    s.seedDemo();
    s.loaded = true;
    s.tasks = [
      Task(id: 'in', title: 'Passport', date: '', subs: [SubTask(id: '1', title: 'Photos')]),
      Task(id: 'day', title: 'Report', date: keyOf(today()), time: '09:00'),
    ];
  });

  for (final size in const [Size(1920, 1080), Size(1440, 900), Size(960, 1040), Size(700, 600)]) {
    testWidgets('lays out at ${size.width.toInt()} wide', (t) async {
      await show(t, size);
      expect(card('Report'), findsOneWidget);
      expect(find.byType(SidePanel), size.width > 1200 ? findsOneWidget : findsNothing);
    });
  }

  testWidgets('quick add puts a task on the week', (t) async {
    await show(t);
    await t.enterText(find.byType(TextField).first, 'gym tomorrow 6pm');
    await t.pump();
    expect(find.text('Tomorrow, 6:00 pm'), findsOneWidget);
    await t.testTextInput.receiveAction(TextInputAction.done);
    await settle(t);
    final n = s.tasks.last;
    expect((n.title, n.date, n.time), ('Gym', keyOf(addDays(today(), 1)), '18:00'));
  });

  testWidgets('drag from the inbox to a day and time, then back', (t) async {
    await show(t);
    final col = find.byType(DayColumn).at(today().weekday - 1);
    // The card's top marks the time, so aim lower by where it is held.
    final top = t.getTopLeft(col);
    final grab = t.getCenter(find.text('Passport')) - t.getTopLeft(find.ancestor(of: find.text('Passport'), matching: find.byType(DragTask)));
    await dragTo(t, find.text('Passport'), Offset(top.dx + 60, top.dy + 13 * hourHeight + grab.dy));
    final p = s.tasks.first;
    expect((p.date, p.time), (keyOf(today()), '13:00'));
    expect(card('Passport'), findsOneWidget);

    await dragTo(t, card('Passport'), t.getCenter(find.textContaining('Tasks with no day land here')));
    expect(p.inInbox, true);
  });

  testWidgets('pull the bottom edge to make a task longer', (t) async {
    await show(t);
    final r = t.getRect(find.ancestor(of: card('Report'), matching: find.byType(TaskCard)));
    final g = await t.startGesture(Offset(r.center.dx, r.bottom - 2), kind: PointerDeviceKind.mouse);
    for (var i = 0; i < 29; i++) {
      await g.moveBy(const Offset(0, 2));
    }
    await g.up();
    await settle(t);
    expect(s.tasks[1].mins, 120);
  });

  testWidgets('click a slot, add a task with a step', (t) async {
    await show(t);
    final col = t.getTopLeft(find.byType(DayColumn).at(4));
    await t.tapAt(col + const Offset(60, 11 * hourHeight + 10));
    await settle(t);
    expect(find.text('Steps'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextField, 'What needs doing?'), 'Website');
    await t.enterText(find.widgetWithText(TextField, 'Add a step, then press Enter'), 'Hero');
    await t.tap(find.text('Done'));
    await settle(t);
    final n = s.tasks.last;
    expect((n.title, n.time, n.subs.single.title), ('Website', '11:00', 'Hero'));
  });

  testWidgets('Esc closes an open task and keeps its changes', (t) async {
    await show(t);
    await t.tap(card('Report'));
    await settle(t);
    await t.tap(find.text('2h'));
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(t);
    expect(find.text('Steps'), findsNothing);
    expect(s.tasks[1].mins, 120);
  });

  testWidgets('closing an empty new task adds nothing', (t) async {
    await show(t);
    await t.tapAt(t.getTopLeft(find.byType(DayColumn).at(4)) + const Offset(60, 11 * hourHeight + 10));
    await settle(t);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(t);
    expect(s.tasks.length, 2);
  });

  testWidgets('move what is left to tomorrow, and undo', (t) async {
    await show(t);
    await t.tap(find.text('Move 1 left to tomorrow'));
    await settle(t);
    expect(s.tasks[1].date, keyOf(addDays(today(), 1)));
    await t.tap(find.text('Undo'));
    await settle(t);
    expect(s.tasks[1].date, keyOf(today()));
  });

  testWidgets('habits page, search and settings open', (t) async {
    await show(t);
    await t.tap(find.byIcon(Icons.local_fire_department_rounded).first);
    await settle(t);
    expect(find.text('Daily routine'), findsOneWidget);
    expect(find.text('Consistency'), findsOneWidget);
    await t.tap(find.text('New habit'));
    await settle(t);
    expect(find.text('Name your habit'), findsOneWidget);
    await t.tap(find.byIcon(Icons.search_rounded));
    await settle(t);
    await t.enterText(find.widgetWithText(TextField, 'Search tasks and steps'), 'photo');
    await t.pump();
    await t.tap(find.text('Passport').last);
    await settle(t);
    expect(find.text('Steps'), findsOneWidget);
  });
}
