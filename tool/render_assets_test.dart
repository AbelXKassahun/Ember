// Renders Momo into PNGs for the Android side (launcher icon, widgets, notifications).
// Run: flutter test tool/render_assets_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:ember/ui/panda.dart';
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

Widget head(Mood m, double s) => Panda(size: s, body: false, mood: m, animate: false);

void main() {
  testWidgets('render Momo assets', (t) async {
    t.view.physicalSize = const Size(1200, 1200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final font = FontLoader('Urbanist')..addFont(rootBundle.load('assets/fonts/Urbanist-800.ttf'));
    await font.load();

    // Widget faces.
    for (final e in {
      'momo_happy': Mood.happy,
      'momo_party': Mood.celebrate,
      'momo_sad': Mood.sad,
      'momo_sleepy': Mood.sleepy,
    }.entries) {
      await render(t, head(e.value, 256), 256, '$res/drawable-nodpi/${e.key}.png');
    }


    // Adaptive icon foreground: 108dp, art inside the middle 66dp.
    const fg = {'mdpi': 108, 'hdpi': 162, 'xhdpi': 216, 'xxhdpi': 324, 'xxxhdpi': 432};
    for (final e in fg.entries) {
      final s = e.value.toDouble();
      await render(
        t,
        Center(child: Padding(padding: EdgeInsets.only(top: s * .04), child: head(Mood.happy, s * .58))),
        s,
        '$res/mipmap-${e.key}/ic_launcher_foreground.png',
      );
    }

    // Legacy round icon: peach circle + head.
    const legacy = {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192};
    for (final e in legacy.entries) {
      final s = e.value.toDouble();
      await render(
        t,
        Container(
          decoration: const BoxDecoration(color: Color(0xFFFFD8BE), shape: BoxShape.circle),
          alignment: Alignment.center,
          child: head(Mood.happy, s * .82),
        ),
        s,
        '$res/mipmap-${e.key}/ic_launcher.png',
      );
    }

  });
}
