import 'dart:ui';

import 'package:ember/core/theme.dart';
import 'package:ember/data/bridge.dart';
import 'package:ember/data/store.dart';
import 'package:flutter/material.dart';

import 'disk.dart';
import 'fonts.dart';
import 'shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Bridge.fileLoad = Disk.load;
  Bridge.fileSave = Disk.save;
  Bridge.smallRead = Disk.readSmall;
  Bridge.smallWrite = Disk.writeSmall;
  await loadFonts();
  runApp(const EmberDesktop());
}

class EmberDesktop extends StatefulWidget {
  const EmberDesktop({super.key});

  @override
  State<EmberDesktop> createState() => _EmberDesktopState();
}

class _EmberDesktopState extends State<EmberDesktop> {
  /// Closing the window: save first.
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(onExitRequested: () async {
      if (Store.i.loaded) await Store.i.flush();
      return AppExitResponse.exit;
    });
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Ember',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const DesktopShell(),
      );
}
