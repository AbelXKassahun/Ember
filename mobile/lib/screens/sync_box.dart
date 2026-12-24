import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../data/sync.dart';
import '../ui/kit.dart';

/// Pairing and sync, inside Settings. The same box on the phone and the PC.
class SyncBox extends StatefulWidget {
  final Sync sync;
  const SyncBox(this.sync, {super.key});

  @override
  State<SyncBox> createState() => _SyncBoxState();
}

class _SyncBoxState extends State<SyncBox> {
  Sync get y => widget.sync;
  String get here => y.calls ? 'PC' : 'phone';
  String get there => y.calls ? 'phone' : 'PC';

  @override
  void dispose() {
    // Leaving Settings stops pairing. A finished pairing keeps running.
    y.cancelPairing();
    super.dispose();
  }

  Future<void> _ask(String title, String text, String yes, Future<void> Function() then) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: C.card,
        title: Text(title, style: T.h3),
        content: Text(text, style: T.body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text('Cancel', style: T.label.copyWith(color: C.muted))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(yes, style: T.label.copyWith(color: C.orange))),
        ],
      ),
    );
    if (ok == true) await then();
  }

  String get _lastText {
    final l = y.last;
    if (l == null) return 'Not synced yet.';
    final d = DateTime.now().difference(l);
    if (d.inMinutes < 1) return 'Last synced just now.';
    if (d.inMinutes < 60) return 'Last synced ${d.inMinutes} min ago.';
    if (d.inHours < 24) return 'Last synced ${d.inHours} h ago.';
    return 'Last synced ${d.inDays} ${d.inDays == 1 ? 'day' : 'days'} ago.';
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: y,
        builder: (_, _) => Box(
          padding: const EdgeInsets.all(16),
          radius: 20,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ...switch (y.pairing) {
              Pairing.off => y.paired ? _paired() : _new(),
              Pairing.looking => [
                  _head(Icons.wifi_find_rounded, y.calls ? 'Looking for your phone' : 'Waiting for your PC'),
                  _text('Open Ember on your $there, go to Settings and press Pair there too. Both need to be on the same Wi-Fi.'),
                  _buttons([Chip2('Cancel', on: false, onTap: y.cancelPairing)]),
                ],
              Pairing.code => [
                  _head(Icons.link_rounded, 'Is ${y.name} showing this number?'),
                  _digits(),
                  _buttons([
                    Chip2('Yes, pair', on: true, onTap: y.agree),
                    Chip2('No', on: false, onTap: y.cancelPairing),
                  ]),
                ],
              Pairing.waiting => [
                  _head(Icons.link_rounded, 'Now say yes on ${y.name}'),
                  _digits(),
                  _buttons([Chip2('Cancel', on: false, onTap: y.cancelPairing)]),
                ],
            },
            if (y.error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(y.error!, style: T.small.copyWith(color: C.orange)),
              ),
          ]),
        ),
      );

  List<Widget> _new() => [
        _head(Icons.sync_rounded, 'Same tasks on your phone and PC'),
        _text('Put both on the same Wi-Fi. Open Settings on both, then press Pair on each.'),
        _buttons([
          Chip2('Pair', on: true, onTap: y.pair),
          if (y.hasBackup) _undo(),
        ]),
      ];

  List<Widget> _paired() => [
        _head(y.connected ? Icons.sync_rounded : Icons.sync_disabled_rounded, y.name, on: y.connected),
        _text(y.connected
            ? 'Connected. Changes show up on both.'
            : y.searching
                ? 'Looking for your phone…'
                : '$_lastText Open Ember on your $there, on the same Wi-Fi.'),
        _buttons([
          // Only the PC can go and look. The phone waits to be found.
          if (y.calls || y.connected) Chip2('Sync now', on: true, onTap: y.now),
          Chip2('Unpair',
              on: false,
              onTap: () => _ask('Unpair?', 'Both keep their tasks and habits. They just stop sharing changes.', 'Unpair', y.unpair)),
          if (y.hasBackup) _undo(),
        ]),
      ];

  Widget _undo() => Chip2('Go back to before pairing',
      on: false,
      onTap: () => _ask('Go back?', 'This $here goes back to how it was before you paired. Changes since then are lost here, and it unpairs.',
          'Go back', y.restoreBackup));

  Widget _head(IconData icon, String text, {bool on = true}) => Row(children: [
        Icon(icon, size: 20, color: on ? C.orange : C.muted),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: T.label)),
      ]);

  Widget _text(String s) => Padding(padding: const EdgeInsets.only(top: 6), child: Text(s, style: T.small));

  Widget _digits() => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Center(
          child: Text('${y.code.substring(0, 3)} ${y.code.substring(3)}', style: T.h1.copyWith(fontSize: 40, letterSpacing: 4)),
        ),
      );

  Widget _buttons(List<Widget> list) =>
      Padding(padding: const EdgeInsets.only(top: 14), child: Wrap(spacing: 8, runSpacing: 8, children: list));
}
