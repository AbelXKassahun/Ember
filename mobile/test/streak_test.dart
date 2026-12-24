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

  group('times a day', () {
    test('a day counts only when every tick is in', () {
      final h = Habit(id: 'w', name: 'water', perDay: 3, created: k(30));
      h.tap(now);
      h.tap(now);
      expect(h.count(now), 2);
      expect(h.isDone(now), false);
      h.tap(now);
      expect(h.isDone(now), true);
      h.tap(now); // a tap when full clears it
      expect(h.count(now), 0);
    });

    test('old saves with one reminder still load', () {
      final h = Habit.fromJson({
        'id': 'o', 'name': 'o', 'days': [1, 2, 3, 4, 5, 6, 7], 'reminder': '07:30', 'created': k(3), 'done': [k(1)],
      });
      expect(h.reminders, ['07:30']);
      expect(h.perDay, 1);
      expect(h.isDone(addDays(now, -1)), true);
    });

    test('partial ticks survive a save', () {
      final h = Habit(id: 'p', name: 'p', perDay: 3, created: k(3))..tap(now);
      expect(Habit.fromJson(h.toJson()).count(now), 1);
    });
  });

  group('times a week', () {
    // now is Wednesday 16 Dec. Weeks start Monday 14, 7, 30 Nov, 23 Nov.
    Habit weekly(Set<int> doneAgo) =>
        Habit(id: 'k', name: 'k', perWeek: 2, created: k(40), done: doneAgo.map(k).toSet());

    test('counts weeks that hit the goal', () {
      // Last week: Mon 7 + Thu 10 (9 and 6 ago). Week before: 14, 13 ago.
      expect(weekly({9, 6, 14, 13}).currentStreak(now), 2);
    });

    test('this week does not break it until it is over', () {
      expect(weekly({9, 6}).currentStreak(now), 1);
      expect(weekly({9, 6, 1, 0}).currentStreak(now), 2);
    });

    test('a short week breaks it', () {
      expect(weekly({9, 6, 13}).currentStreak(now), 1);
      expect(weekly({13}).slipping(now), 6); // every missed week back to the start (6 Nov)
    });

    test('shows in the list until the week is done', () {
      final h = weekly({1});
      expect(h.showsOn(now), true);
      h.done.add(k(0));
      expect(h.showsOn(now), true); // done today, still listed
      expect(h.showsOn(addDays(now, 1)), false); // goal met, gone tomorrow
      expect(h.isDue(now), false); // never a strict miss on one day
    });
  });

  group('quit', () {
    final start = DateTime(2026, 12, 1, 20);
    final at = DateTime(2026, 12, 16, 22);

    test('counts time since the start with no slips', () {
      final q = Quit(id: 'q', name: 'x', since: start.toIso8601String());
      expect(q.days(at), 15);
      expect(q.elapsed(at).inHours, 15 * 24 + 2);
    });

    test('a slip restarts the clock, best keeps the longest run', () {
      final q = Quit(id: 'q', name: 'x', since: start.toIso8601String(), slips: [
        DateTime(2026, 12, 11, 20).toIso8601String(),
      ]);
      expect(q.days(at), 5);
      expect(q.best(at).inDays, 10);
      expect(q.slippedOn(DateTime(2026, 12, 11)), true);
    });

    test('private hides the name and note', () {
      final q = Quit(id: 'q', name: 'Smoking', note: 'for my lungs', private: true);
      expect(q.shownName, 'Private');
      expect(q.shownNote, '');
      expect(Quit.fromJson(q.toJson()).name, 'Smoking'); // still saved
    });
  });
}
