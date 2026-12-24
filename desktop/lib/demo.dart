import 'package:ember/core/dates.dart';
import 'package:ember/data/models.dart';
import 'package:ember/data/store.dart';

/// A planned week for the desktop demo.
void seedWeek(Store s, DateTime t0) {
  final mon = weekStart(t0);
  List<SubTask> steps(List<String> names, int done) =>
      [for (var i = 0; i < names.length; i++) SubTask(id: '${names[i]}$i', title: names[i], done: i < done)];
  Task on(String id, int day, String? time, int mins, String title, String emoji, int color, {List<SubTask>? subs, bool? done}) {
    final d = addDays(mon, day);
    return Task(
        id: id, title: title, emoji: emoji, color: color, date: keyOf(d), time: time, mins: mins, subs: subs, done: done ?? d.isBefore(t0));
  }

  s.tasks = [
    on('w1', 0, '09:00', 90, 'Plan the week', '🗒️', 4),
    on('w2', 0, '18:00', 60, 'Gym, legs', '🏋️', 1),
    on('w3', 1, '10:00', 120, 'Write the proposal', '✍️', 0, subs: steps(['Outline', 'Prices', 'Timeline'], 3)),
    on('w4', 1, '14:00', 45, 'Dentist', '🦷', 3, done: false),
    on('w5', 2, '09:30', 60, 'Call the bank', '🏦', 2),
    on('w6', 2, '10:00', 60, 'Reply to emails', '📧', 4),
    on('w7', 3, '09:00', 180, 'Landing page', '🚀', 0, subs: steps(['Hero section', 'Pricing table', 'Contact form', 'Test on phone'], 2), done: false),
    on('w8', 3, '13:30', 30, 'Call mom', '📞', 2, done: false),
    on('w9', 3, '18:00', 60, 'Gym, back', '🏋️', 1, done: false),
    on('w10', 3, null, 60, 'Buy coffee', '☕', 4, done: false),
    on('w11', 4, '11:00', 90, 'Edit the demo video', '🎬', 3, subs: steps(['Cut', 'Captions', 'Export'], 0), done: false),
    on('w12', 4, null, 60, 'Pay rent', '🏠', 0, done: false),
    on('w13', 5, '10:00', 120, 'Clean the flat', '🧹', 1, subs: steps(['Kitchen', 'Bathroom', 'Floors'], 0), done: false),
    on('w14', 6, '17:00', 60, 'Read', '📚', 2, done: false),
    Task(id: 'i1', title: 'Renew passport', emoji: '✈️', color: 3, date: '', subs: steps(['Photos', 'Fill the form', 'Book a slot'], 1)),
    Task(id: 'i2', title: 'Fix the shelf', emoji: '🔧', color: 4, date: '', mins: 45),
    Task(id: 'i3', title: 'Pick a gift for Sara', emoji: '🎁', color: 2, date: '', mins: 30),
  ];
}
