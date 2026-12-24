import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../data/store.dart';
import '../data/sync.dart';
import '../ui/kit.dart';
import '../ui/mark.dart';
import 'onboarding.dart';
import 'shell.dart';

/// The grid mark pops in square by square, then "ember" bounces in letter by letter.
class Splash extends StatefulWidget {
  const Splash({super.key});

  @override
  State<Splash> createState() => _SplashState();
}

class _SplashState extends State<Splash> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    final load = Store.i.load();
    await _c.forward();
    await load;
    if (!const bool.fromEnvironment('DEMO')) Sync.i.start();
    if (!mounted) return;
    final next = Store.i.settings.onboarded ? const Shell() : const Onboarding();
    Navigator.of(context).pushReplacement(fadeRoute(next));
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double _iv(double a, double b, [Curve curve = Curves.easeOutCubic]) =>
      curve.transform(((_c.value - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    const word = 'ember';
    return Scaffold(
      body: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final tag = _iv(.62, .8);
          final out = _iv(.88, 1, Curves.easeInCubic);
          return Opacity(
            opacity: 1 - out,
            child: Transform.scale(
              scale: 1 + out * .06,
              child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  AppMark(size: 150, t: _iv(0, .45)),
                  const SizedBox(height: 28),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(word.length, (i) {
                      final v = _iv(.42 + i * .045, .62 + i * .045, Curves.elasticOut);
                      return Transform.translate(
                        offset: Offset(0, (1 - v) * -40),
                        child: Opacity(
                          opacity: (v * 3).clamp(0.0, 1.0),
                          child: Text(word[i],
                              style: T.h1.copyWith(fontSize: 46, fontWeight: FontWeight.w800, letterSpacing: -1)),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 6),
                  Opacity(
                    opacity: tag,
                    child: Transform.translate(
                      offset: Offset(0, 8 * (1 - tag)),
                      child: Text('small habits, warm days', style: T.small.copyWith(fontSize: 14)),
                    ),
                  ),
                ]),
              ),
            ),
          );
        },
      ),
    );
  }
}
