import 'dart:math';

import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../data/store.dart';
import '../ui/kit.dart';
import '../ui/panda.dart';
import 'onboarding.dart';
import 'shell.dart';

/// Orange sun rises, Momo peeks up and waves, "ember" bounces in letter by letter.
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
          final sun = _iv(0, .28, Curves.easeOutBack);
          final peek = _iv(.18, .5, Curves.easeOutBack);
          final tag = _iv(.62, .8);
          final out = _iv(.88, 1, Curves.easeInCubic);
          return Opacity(
            opacity: 1 - out,
            child: Transform.scale(
              scale: 1 + out * .06,
              child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  SizedBox(
                    width: 220,
                    height: 220,
                    child: Stack(alignment: Alignment.bottomCenter, clipBehavior: Clip.none, children: [
                      // Sun.
                      Positioned(
                        bottom: 0,
                        child: Transform.scale(
                          scale: sun,
                          child: Container(
                            width: 200,
                            height: 200,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [C.peach, C.peachSoft],
                              ),
                            ),
                          ),
                        ),
                      ),
                      // Momo peeks up from inside the sun.
                      ClipOval(
                        child: SizedBox(
                          width: 200,
                          height: 200,
                          child: Stack(children: [
                            Positioned(
                              left: 20,
                              bottom: -170 + 160 * peek,
                              child: Panda(size: 160, mood: _c.value > .5 && _c.value < .9 ? Mood.wave : Mood.happy),
                            ),
                          ]),
                        ),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 28),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(word.length, (i) {
                      final v = _iv(.42 + i * .045, .62 + i * .045, Curves.elasticOut);
                      return Transform.translate(
                        offset: Offset(0, (1 - v) * -40),
                        child: Opacity(
                          opacity: min(1, v * 3).clamp(0, 1),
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
