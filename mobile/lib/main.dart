import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/theme.dart';
import 'data/bridge.dart';
import 'data/store.dart';
import 'data/sync.dart';
import 'screens/splash.dart';

final navKey = GlobalKey<NavigatorState>();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  runApp(const EmberApp());
}

class EmberApp extends StatefulWidget {
  const EmberApp({super.key});

  @override
  State<EmberApp> createState() => _EmberAppState();
}

class _EmberAppState extends State<EmberApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Bridge.onLaunchAction((a) {
      if (a == 'reload') {
        Store.i.reload();
      } else {
        LaunchActions.push(a);
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // A widget or notification may have ticked something while we were away.
    // Read that before sync starts, so sync sends the newest.
    if (state == AppLifecycleState.resumed && Store.i.loaded) Store.i.reload().then((_) => Sync.i.start());
    if (state == AppLifecycleState.paused) {
      Store.i.flush();
      Sync.i.stop();
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Ember',
        navigatorKey: navKey,
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const Splash(),
      );
}

