import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/theme.dart';
import 'data/bridge.dart';
import 'data/disk.dart';
import 'data/store.dart';
import 'desktop/shell.dart';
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

  /// Closing the desktop window: save first.
  @override
  Future<AppExitResponse> didRequestAppExit() async {
    if (Store.i.loaded) await Store.i.flush();
    return AppExitResponse.exit;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (isDesktop) return; // no widgets there, so nothing changes behind our back
    // A widget or notification may have ticked something while we were away.
    if (state == AppLifecycleState.resumed && Store.i.loaded) Store.i.reload();
    if (state == AppLifecycleState.paused) Store.i.flush();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Ember',
        navigatorKey: navKey,
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: isDesktop ? const DesktopShell() : const Splash(),
      );
}

