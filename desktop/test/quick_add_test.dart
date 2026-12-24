import 'package:ember/core/dates.dart';
import 'package:ember_desktop/quick_add.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Thursday 24 December 2026, 3 pm.
  final now = DateTime(2026, 12, 24, 15);
  String read(String s) {
    final q = parseQuick(s, at: now);
    return [q.title, q.day == null ? 'inbox' : keyOf(q.day!), q.time?.key ?? '-', q.mins ?? '-'].join(' | ');
  }

  test('time, day and length', () {
    expect(read('gym 6pm'), 'Gym | 2026-12-24 | 18:00 | -');
    expect(read('gym fri 6pm'), 'Gym | 2026-12-25 | 18:00 | -');
    expect(read('gym at 6:30 pm for 45min'), 'Gym | 2026-12-24 | 18:30 | 45');
    expect(read('standup tomorrow 9:15'), 'Standup | 2026-12-25 | 09:15 | -');
    expect(read('write report monday 10am 1h 30min'), 'Write report | 2026-12-28 | 10:00 | 90');
    expect(read('dinner at 7 tomorrow'), 'Dinner | 2026-12-25 | 07:00 | -');
    expect(read('gym at 6 fri'), 'Gym | 2026-12-25 | 18:00 | -');
    expect(read('dentist next monday'), 'Dentist | 2026-12-28 | - | -');
    expect(read('lunch 12pm sat'), 'Lunch | 2026-12-26 | 12:00 | -');
    expect(read('backup 12am sat'), 'Backup | 2026-12-26 | 00:00 | -');
  });

  test('no day goes to the inbox', () {
    expect(read('renew passport'), 'Renew passport | inbox | - | -');
    expect(read('buy sun cream'), 'Buy sun cream | inbox | - | -');
    expect(read("read today's paper"), "Read today's paper | inbox | - | -");
    expect(read('buy 5 eggs'), 'Buy 5 eggs | inbox | - | -');
  });

  test('a time that is gone moves on', () {
    expect(read('run 7am'), 'Run | 2026-12-25 | 07:00 | -');
    expect(read('run thu 7am'), 'Run | 2026-12-31 | 07:00 | -');
    expect(read('call mom thursday'), 'Call mom | 2026-12-24 | - | -');
  });

  test('only a time is kept as the title', () => expect(read('6pm'), '6pm | inbox | - | -'));

  test('time field', () {
    expect(parseTime('6pm')?.key, '18:00');
    expect(parseTime(' 6:30 pm ')?.key, '18:30');
    expect(parseTime('18:30')?.key, '18:30');
    expect(parseTime('25:00'), isNull);
    expect(parseTime('soon'), isNull);
  });
}
