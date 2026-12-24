import 'package:ember/core/dates.dart';
import 'package:ember/ui/kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('TimeWheel builds and reports a time', (tester) async {
    Hm? got;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: TimeWheel(value: const Hm(21, 30), onChanged: (t) => got = t)),
    ));
    await tester.pump();
    expect(find.text('9'), findsOneWidget);
    expect(find.text('PM'), findsOneWidget);
    expect(got, isNull);
  });
}
