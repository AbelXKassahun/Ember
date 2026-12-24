<p align="center">
  <img src="docs/banner.png" alt="Ember on a PC and a phone, both showing the same week" width="100%">
</p>

# Ember

A week planner, habit tracker and quit tracker for one person. It runs on Android and Linux, and the two sync over your own Wi-Fi.

Built with Flutter. On the phone, the home screen widgets, reminders and storage are plain Kotlin. No pub packages.

| Folder | What it is |
| --- | --- |
| `mobile/` | The phone app (Android). Also holds the data, theme and screens both apps use. |
| `desktop/` | The desktop app (Linux): the week planner. Uses `../mobile` for the shared parts. |

All screenshots use sample data.

## On the PC

<img src="docs/desktop/week.png" alt="The week planner: inbox on the left, seven days on the right" width="100%">

Drag tasks from the inbox onto a day, or type `gym fri 6pm` in the box on top.

| One task | Habits |
| :---: | :---: |
| <img src="docs/desktop/task.png" alt="A task with its steps, day, time and length"> | <img src="docs/desktop/habits.png" alt="Habits and progress side by side"> |
| Steps, day, time, length and color | Habits, quits and progress on their own page |

## On the phone

| Week | Steps | One task | Sync |
| :---: | :---: | :---: | :---: |
| <img src="docs/screens/11-week.png" width="200"> | <img src="docs/screens/12-steps.png" width="200"> | <img src="docs/screens/13-task.png" width="200"> | <img src="docs/screens/14-sync.png" width="200"> |
| Hold a task, drop it on a day | Tick steps without opening the task | Steps, day, time and color | Pair once by checking 6 digits |

| Today | Habit | Quit tracker | Progress |
| :---: | :---: | :---: | :---: |
| <img src="docs/screens/01-today.png" width="200"> | <img src="docs/screens/03-habit.png" width="200"> | <img src="docs/screens/04-quit.png" width="200"> | <img src="docs/screens/05-progress.png" width="200"> |
| Mission, day score and your routine | Streak, stats and full history | Time since your last slip | Consistency and 30-day rates |

| Routine | Streaks | Habit editor | Emoji picker |
| :---: | :---: | :---: | :---: |
| <img src="docs/screens/02-routine.png" width="200"> | <img src="docs/screens/06-streaks.png" width="200"> | <img src="docs/screens/08-editor-schedule.png" width="200"> | <img src="docs/screens/10-emoji.png" width="200"> |
| Each habit with its own chart | One commit chart per habit | Times a day, times a week, reminders | 198 emoji in 6 groups, or type any |

## Home screen widgets

| Today | Habit commits | Habit commits: quit page |
| :---: | :---: | :---: |
| <img src="docs/widgets/today.png" width="270"> | <img src="docs/widgets/habit.png" width="270"> | <img src="docs/widgets/quit.png" width="270"> |
| Tick off tasks from home | Tap to flip to the next habit | Quits share the same widget |

The widgets draw their own text and charts as images, so they use the app's font (Urbanist) and fit any widget size.

## Features

**Habits**
- Every day, weekdays, weekends or set days.
- Times a week: "3× a week, any days". The streak counts in weeks.
- Times a day: "Drink water 3×". The check fills as a ring: 1/3, 2/3, done.
- More than one reminder per habit, with AM/PM times.
- A "Show in the Today widget" switch per habit.

**Tasks**
- Today, tomorrow or any date, with an optional time and reminder.
- Steps inside tasks. Tick the last step and the task is done.
- A Week tab: hold a task and drop it on another day, or on the inbox.
- Quick add: `gym fri 6pm 45min`. No day means it goes to the inbox.
- Bring unfinished tasks to today, or move what is left to tomorrow.
- An evening "plan tomorrow" nudge at a time you pick.

**Quit trackers**
- Counts the days, hours and minutes since your last slip.
- "I slipped" resets the clock. You can undo it.
- Private mode shows "🔒 Private" everywhere, so the name stays yours.
- Best run, slip count and a clean/slip chart.

**Progress**
- Day score ring, all-time checks, a consistency heatmap and 30-day rate bars.
- A commit chart and streak for every habit.

## Sync

The phone and the PC share tasks, habits and quits over the same Wi-Fi. No account, no server.

1. Open Ember on both, go to Settings and press Pair on each.
2. Check that both show the same 6 digits, then say yes on both.
3. From then on they sync by themselves while both are open.

- The newest change wins, per task and per habit day. Deleted things stay deleted.
- Before pairing, each app keeps a backup. Settings can go back to it.
- The phone listens on TCP port 28319 and the PC calls it, so the PC's firewall can stay shut.
- The connection is TLS. The phone only talks to the PC it paired with, and the PC only to that phone.
- The PC needs `openssl` once, to make its key.

## Desktop (Linux)

A week planner with the same data format and look.

- Plan the whole week: drag tasks to a day and time, pull the bottom edge to change the length.
- Steps inside tasks. Tick the last step and the task is done.
- Quick add: `gym fri 6pm 45min`. No day means it goes to the inbox.
- Move what is left to tomorrow, with undo.
- Reminders ring while the app is open.
- Habits, quits and progress sit on their own page.

Keys: `Ctrl+N` add, `Ctrl+F` search, `Alt+←/→` change week, `Ctrl+1/2` switch page.

Install it for your user, with a menu entry. Run it again to update:

```bash
desktop/install.sh
```

Or run it from source:

```bash
cd desktop && flutter run -d linux
```

Data is one file: `~/.local/share/ember/ember.json`. The sync key is next to it, in `sync.json`. With `--dart-define=DEMO=true` it uses its own demo file.

## Run the phone app

From the `mobile/` folder:

```bash
flutter run
```

With 4 months of sample data (skips onboarding):

```bash
flutter run --dart-define=DEMO=true
```

Install the release build on a plugged-in phone:

```bash
flutter build apk --release --split-per-abi && adb install build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

Run the tests (in either folder):

```bash
flutter test
```

## Where things are

| What | File |
| --- | --- |
| Colors, fonts, motion timings | `mobile/lib/core/theme.dart` |
| Habit, task and quit data, streak rules | `mobile/lib/data/models.dart` |
| App state, save, progress math | `mobile/lib/data/store.dart` |
| Flutter ↔ Kotlin calls | `mobile/lib/data/bridge.dart` ↔ `mobile/android/.../MainActivity.kt` |
| Commit charts, quit chart, habit tiles | `mobile/lib/ui/rows.dart` |
| Heatmap, pill bars, ring, flame, confetti | `mobile/lib/ui/charts.dart` |
| Buttons, steppers, week strip, AM/PM time wheel | `mobile/lib/ui/kit.dart` |
| Emoji picker | `mobile/lib/ui/emoji_picker.dart` |
| App mark (icon and splash) | `mobile/lib/ui/mark.dart` |
| Screens | `mobile/lib/screens/` |
| Desktop app | `desktop/lib/` |
| Desktop save file | `desktop/lib/disk.dart` |
| Reading "gym fri 6pm" | `mobile/lib/data/quick_add.dart` |
| Steps in a task | `mobile/lib/ui/steps.dart` |
| Sync: pairing and the connection | `mobile/lib/data/sync.dart` |
| Sync: which change wins | `mobile/lib/data/merge.dart` |
| Streak rules again, for widgets | `mobile/android/.../Data.kt` |
| Reminder alarms and notifications | `mobile/android/.../Reminders.kt` |
| The 3 home screen widgets | `mobile/android/.../Widgets.kt`, `res/layout/widget_*.xml` |

The streak rules live twice: in Dart for the app, and in Kotlin so widgets and reminders work while the app is closed. `mobile/test/streak_test.dart` covers the Dart side.

## App icon

The launcher icon is rendered from `mobile/lib/ui/mark.dart`. After changing it, render it again:

```bash
cd mobile && flutter test tool/render_assets_test.dart
```
