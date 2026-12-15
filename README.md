# Ember

Habits and daily tasks, with Momo the red panda. Android only.

## Run it

```bash
flutter run
```

Install the release build on a plugged-in phone:

```bash
flutter build apk --release --split-per-abi && adb install build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

## Where things are

| What | File |
| --- | --- |
| Colors, fonts, motion timings | `lib/core/theme.dart` |
| Habit / task data, streak rules | `lib/data/models.dart` |
| App state, save, progress math | `lib/data/store.dart` |
| Flutter ↔ Kotlin calls | `lib/data/bridge.dart` ↔ `android/.../MainActivity.kt` |
| Momo (drawn in code) | `lib/ui/panda.dart` |
| Heatmap, pill bars, ring, flame, confetti | `lib/ui/charts.dart` |
| Buttons, check circle, week strip, time wheel | `lib/ui/kit.dart` |
| Screens | `lib/screens/` |
| Streak rules again, for widgets | `android/.../Data.kt` |
| Reminder alarms + notifications | `android/.../Reminders.kt` |
| The 3 home screen widgets | `android/.../Widgets.kt`, `res/layout/widget_*.xml` |

No pub packages. Storage, alarms and widgets are plain Kotlin.

## Momo pictures for Android

The launcher icon and widget faces are PNGs rendered from `lib/ui/panda.dart`.
After changing Momo, render them again:

```bash
flutter test tool/render_assets_test.dart
```

## Demo data

```bash
flutter run --dart-define=DEMO=true
```

Skips onboarding and fills 4 months of fake history.
