import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// True for the desktop app. The phone app and tests get false.
bool get isDesktop => !kIsWeb && defaultTargetPlatform == TargetPlatform.linux;

/// Keeps the saved state in one JSON file: ~/.local/share/ember/ember.json.
/// Same format as the phone app.
class Disk {
  static const _name = bool.fromEnvironment('DEMO') ? 'ember-demo.json' : 'ember.json';

  static File get file {
    final env = Platform.environment;
    final base = env['XDG_DATA_HOME'] ?? '';
    return File('${base.isEmpty ? '${env['HOME']}/.local/share' : base}/ember/$_name');
  }

  static Future<void> _last = Future.value();

  static Future<String?> load() => read(file);

  /// Saves one at a time, in order.
  static Future<void> save(String json) => _last = _last.then((_) => write(file, json)).catchError((Object e) {
        debugPrint('Could not save: $e');
      });

  /// Reads the state. A broken file is set aside as "….bad", so the next save can't wipe it.
  static Future<String?> read(File f) async {
    if (!await f.exists()) return null;
    try {
      final raw = await f.readAsString();
      if (jsonDecode(raw) is Map) return raw;
    } on FormatException {
      // handled below
    }
    await f.rename('${f.path}.bad');
    return null;
  }

  /// Writes a temp file first, then swaps it in. A crash midway leaves the old file whole.
  static Future<void> write(File f, String json) async {
    await f.parent.create(recursive: true);
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(json, flush: true);
    await tmp.rename(f.path);
  }
}
