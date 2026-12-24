import 'package:flutter/services.dart';

/// Ember's font ships inside the phone app's package. This loads it under its plain name,
/// which is what the shared text styles ask for.
Future<void> loadFonts() async {
  final f = FontLoader('Urbanist');
  for (final w in [400, 500, 600, 700, 800]) {
    f.addFont(rootBundle.load('packages/ember/assets/fonts/Urbanist-$w.ttf'));
  }
  await f.load();
}
