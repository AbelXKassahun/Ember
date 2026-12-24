// Renders the app mark into the desktop icon.
// Run: flutter test tool/render_icon_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:ember/ui/mark.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('render icon', (t) async {
    t.view.physicalSize = const Size(512, 512);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    await t.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: RepaintBoundary(
        key: key,
        child: Container(
          margin: const EdgeInsets.all(24),
          decoration: BoxDecoration(color: const Color(0xFF141415), borderRadius: BorderRadius.circular(108)),
          alignment: Alignment.center,
          child: const AppMark(size: 288),
        ),
      ),
    ));
    await t.runAsync(() async {
      final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage();
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      File('linux/icon.png').writeAsBytesSync(data!.buffer.asUint8List());
    });
  });
}
