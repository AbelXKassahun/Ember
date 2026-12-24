import 'dart:convert';

import 'package:ember/core/theme.dart';
import 'package:ember/data/store.dart';
import 'package:ember/data/sync.dart';
import 'package:ember/screens/sync_box.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Map<String, String> files;
  Sync make({bool pc = false}) => Sync(Store.other(),
      calls: pc, read: (n) async => files[n], write: (n, t) async => t == null ? files.remove(n) : files[n] = t);
  Future<void> show(WidgetTester t, Sync y) => t.pumpWidget(
      MaterialApp(theme: buildTheme(), home: Scaffold(body: Padding(padding: const EdgeInsets.all(20), child: SyncBox(y)))));
  setUp(() => files = {});

  testWidgets('each step of pairing says what to do next', (t) async {
    t.view.physicalSize = const Size(720, 1280);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final y = make();
    await show(t, y);
    expect(find.text('Pair'), findsOneWidget);
    y.pairing = Pairing.looking;
    await show(t, make()..pairing = Pairing.looking);
    expect(find.text('Waiting for your PC'), findsOneWidget);
    final z = make(pc: true)
      ..pairing = Pairing.code
      ..code = '012345';
    await show(t, z);
    expect(find.text('012 345'), findsOneWidget);
    await t.tap(find.text('Yes, pair'));
    await t.pump(const Duration(seconds: 1));
    expect(z.pairing, Pairing.waiting);
  });

  testWidgets('going back to the backup asks first', (t) async {
    final y = make();
    files['sync.json'] = jsonEncode({'name': 'omarchy', 'last': DateTime.now().subtract(const Duration(minutes: 5)).toIso8601String()});
    files['before-sync.json'] = '{}';
    await t.runAsync(y.start);
    expect((y.paired, y.hasBackup), (false, true));
    await show(t, y);
    await t.tap(find.text('Go back to before pairing'));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Go back?'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await t.pump(const Duration(seconds: 1));
    expect(files.containsKey('before-sync.json'), true);
  });
}
