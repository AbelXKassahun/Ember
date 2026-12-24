import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Talks to the Kotlin side (MainActivity.kt).
/// Kotlin keeps the saved state, sets reminder alarms and redraws home widgets.
/// The desktop app has no Kotlin. It sets [fileLoad] and [fileSave] instead.
/// When the Kotlin side is missing (for example a web preview), it keeps data in memory.
class Bridge {
  static const _ch = MethodChannel('ember/native');
  static String? _memory;

  static Future<String?> Function()? fileLoad;
  static Future<void> Function(String json)? fileSave;

  /// False in the desktop app, which has no home screen widgets.
  static bool get onPhone => fileLoad == null;

  static Future<String?> load() async {
    if (fileLoad != null) return fileLoad!();
    try {
      return await _ch.invokeMethod<String>('load');
    } on MissingPluginException {
      return _memory;
    }
  }

  /// Saves the state, then Kotlin reschedules reminders and redraws widgets.
  static Future<void> save(String json) async {
    if (fileSave != null) return fileSave!(json);
    try {
      await _ch.invokeMethod('save', json);
    } on MissingPluginException {
      _memory = json;
    }
  }

  /// Small private files next to the saved state, for sync. The desktop app sets these two.
  static Future<String?> Function(String name)? smallRead;
  static Future<void> Function(String name, String? text)? smallWrite;

  static Future<String?> readFile(String name) async {
    if (smallRead != null) return smallRead!(name);
    try {
      return await _ch.invokeMethod<String>('readFile', name);
    } on MissingPluginException {
      return null;
    }
  }

  /// Null deletes the file.
  static Future<void> writeFile(String name, String? text) async {
    if (smallWrite != null) return smallWrite!(name, text);
    try {
      await _ch.invokeMethod('writeFile', {'name': name, 'text': text});
    } on MissingPluginException {
      // nothing to keep it in
    }
  }

  /// "SM-A346E", or the PC's name.
  static Future<String> deviceName() async {
    if (!onPhone) return Platform.localHostname;
    try {
      return await _ch.invokeMethod<String>('deviceName') ?? 'Phone';
    } on MissingPluginException {
      return 'Phone';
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
