import 'package:ember/core/dates.dart';
import 'package:ember/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 16); // a Wednesday
  String k(int daysAgo) => keyOf(addDays(now, -daysAgo));

  Habit daily(Set<int> doneAgo) =>
      Habit(id: 'x', name: 'x', created: k(30), done: doneAgo.map(k).toSet());

  test('streak counts back from yesterday when today is open', () {
    expect(daily({1, 2, 3}).currentStreak(now), 3);
  });

  test('ticking today adds one', () {
    expect(daily({0, 1, 2, 3}).currentStreak(now), 4);
  });

  test('a missed day breaks it', () {
    expect(daily({1, 3, 4}).currentStreak(now), 1);
  });

  test('days off do not break a weekday habit', () {
    // Mon/Wed/Fri habit. Now is Wed. Done Mon (2 ago) and Fri (5 ago).
    final h = Habit(id: 'y', name: 'y', days: {1, 3, 5}, created: k(30), done: {k(2), k(5)});
    expect(h.currentStreak(now), 2);
  });

  test('slipping counts missed due days', () {
    expect(daily({4}).slipping(now), 3);
    expect(daily({1}).slipping(now), 0);
  });

  test('best streak', () {
    expect(daily({20, 19, 18, 17, 10, 9}).bestStreak(now), 4);
  });
}
