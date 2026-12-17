// Renders the app mark into the launcher icon PNGs.
// Run: flutter test tool/render_assets_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:ember/ui/mark.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const res = 'android/app/src/main/res';

Future<void> render(WidgetTester t, Widget w, double size, String path) async {
  final key = GlobalKey();
  await t.pumpWidget(Directionality(
    textDirection: TextDirection.ltr,
    child: Center(
      child: RepaintBoundary(key: key, child: SizedBox.square(dimension: size, child: w)),
    ),
  ));
  await t.pump();
  await t.runAsync(() async {
    final ro = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await ro.toImage(pixelRatio: 1);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path)
      ..createSync(recursive: true)
      ..writeAsBytesSync(data!.buffer.asUint8List());
  });
}

Widget mark(double s) => AppMark(size: s);

void main() {
  testWidgets('render icon assets', (t) async {
    t.view.physicalSize = const Size(1200, 1200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final font = FontLoader('Urbanist')..addFont(rootBundle.load('assets/fonts/Urbanist-800.ttf'));
    await font.load();

    // Adaptive icon foreground: 108dp, art inside the middle 66dp.
    const fg = {'mdpi': 108, 'hdpi': 162, 'xhdpi': 216, 'xxhdpi': 324, 'xxxhdpi': 432};
    for (final e in fg.entries) {
      final s = e.value.toDouble();
      await render(
        t,
        Center(child: mark(s * .4)),
        s,
        '$res/mipmap-${e.key}/ic_launcher_foreground.png',
      );
    }

    // Legacy round icon: dark circle + mark.
    const legacy = {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192};
    for (final e in legacy.entries) {
      final s = e.value.toDouble();
      await render(
        t,
        Container(
          decoration: const BoxDecoration(color: Color(0xFF111113), shape: BoxShape.circle),
          alignment: Alignment.center,
          child: mark(s * .5),
        ),
        s,
        '$res/mipmap-${e.key}/ic_launcher.png',
      );
    }

  });
}
