import 'package:ember/core/theme.dart';
import 'package:ember/data/store.dart';
import 'package:ember/screens/editors.dart';
import 'package:ember/screens/habit_detail.dart';
import 'package:ember/screens/onboarding.dart';
import 'package:ember/screens/plan.dart';
import 'package:ember/screens/settings.dart';
import 'package:ember/screens/shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> show(WidgetTester t, Widget w) async {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 2.75;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: buildTheme(), home: w));
  for (var i = 0; i < 20; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(() => Store.i.seedDemo());

  testWidgets('Today and Progress tabs', (t) async {
    await show(t, const Shell());
    expect(find.text('Daily routine'), findsOneWidget);
    await t.tap(find.byIcon(Icons.insights_rounded));
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Consistency'), findsOneWidget);
  });

  testWidgets('Plus menu opens', (t) async {
    await show(t, const Shell());
    await t.tap(find.byIcon(Icons.add_rounded).last);
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Plan tomorrow'), findsWidgets);
  });

  testWidgets('Onboarding first page', (t) async {
    await show(t, const Onboarding());
    expect(find.text('Welcome to Ember'), findsOneWidget);
  });

  testWidgets('Habit detail', (t) async {
    await show(t, HabitDetail(id: Store.i.habits.first.id));
    expect(find.text('current streak'), findsOneWidget);
  });

  testWidgets('Editors', (t) async {
    await show(t, const HabitEditor());
    expect(find.text('New habit'), findsOneWidget);
    await show(t, const TaskEditor());
    expect(find.text('New task'), findsOneWidget);
  });

  testWidgets('Plan tomorrow and settings', (t) async {
    await show(t, const PlanTomorrow());
    expect(find.text('Tomorrow'), findsOneWidget);
    await show(t, const SettingsScreen());
    expect(find.text('Settings'), findsOneWidget);
  });
}
