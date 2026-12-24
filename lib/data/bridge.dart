import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'disk.dart';

/// Talks to the Kotlin side (MainActivity.kt).
/// Kotlin keeps the saved state, sets reminder alarms and redraws home widgets.
/// On desktop there is no Kotlin: the state is a file instead (disk.dart).
/// When the Kotlin side is missing (for example a web preview), it keeps data in memory.
class Bridge {
  static const _ch = MethodChannel('ember/native');
  static String? _memory;

  static Future<String?> load() async {
    if (isDesktop) return Disk.load();
    try {
      return await _ch.invokeMethod<String>('load');
    } on MissingPluginException {
      return _memory;
    }
  }

  /// Saves the state, then Kotlin reschedules reminders and redraws widgets.
  static Future<void> save(String json) async {
    if (isDesktop) return Disk.save(json);
    try {
      await _ch.invokeMethod('save', json);
    } on MissingPluginException {
      _memory = json;
    }
  }

  static Future<bool> askNotifications() async {
    try {
      return await _ch.invokeMethod<bool>('askNotifications') ?? false;
    } on MissingPluginException {
      return true;
    }
  }

  /// What a widget or notification asked the app to open, like "plan" or "addTask".
  static Future<String?> takeLaunchAction() async {
    try {
      return await _ch.invokeMethod<String>('takeLaunchAction');
    } on MissingPluginException {
      return null;
    }
  }

  static Future<void> pinWidget(String kind) async {
    try {
      await _ch.invokeMethod('pinWidget', kind);
    } on MissingPluginException {
      // nothing to pin off Android
    }
  }

  static void onLaunchAction(void Function(String action) cb) {
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'launchAction' && call.arguments is String) cb(call.arguments as String);
      if (call.method == 'reload') cb('reload');
    });
  }
}

/// Actions asked for by widgets and notifications: "addTask", "plan", "progress".
class LaunchActions {
  static final ValueNotifier<String?> pending = ValueNotifier(null);
  static void push(String a) => pending.value = a;
  static String? take() {
    final a = pending.value;
    pending.value = null;
    return a;
  }
}
