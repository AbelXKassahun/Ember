import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import 'bridge.dart';
import 'sha256.dart';
import 'store.dart';

/// Keeps the phone and the PC the same while both have Ember open on one network.
///
/// The phone waits on [port] and the PC calls it. That way round, the PC's firewall can stay shut.
/// Everything travels over TLS:
/// - The PC has its own certificate. The phone remembers it at pairing and talks to no other.
/// - The phone proves itself with a secret it got from the PC at pairing.
/// - At pairing, both show 6 digits made from that certificate and two random numbers.
///   If someone sits in between, the digits differ. The phone promises its number (a hash)
///   before it sees the PC's, so nobody can pick numbers that make the digits match.
///
/// Then each side sends all its data, and again after every change. merge.dart does the rest.
enum Pairing { off, looking, code, waiting }

class Sync extends ChangeNotifier {
  static final Sync i = Sync(Store.i, calls: !Bridge.onPhone, read: Bridge.readFile, write: Bridge.writeFile);

  Sync(this.store, {required this.calls, required this.read, required this.write, this.port = 28319, Future<List<String>> Function()? hosts})
      : _hosts = hosts ?? nearby;

  final Store store;

  /// True on the PC, which looks for the phone. False on the phone, which waits.
  final bool calls;
  final Future<String?> Function(String name) read;
  final Future<void> Function(String name, String? text) write;
  final int port;
  final Future<List<String>> Function() _hosts;

  static const _conf = 'sync.json', _backup = 'before-sync.json', _version = 1;

  /// What pairing saved: "token" and "name", on the phone "pc" (the PC's certificate, hashed),
  /// on the PC "cert" and "addrs".
  Map<String, dynamic> _saved = {};
  Pairing pairing = Pairing.off;
  String code = '';
  String? error;
  bool hasBackup = false;

  /// The other device's name while pairing.
  String _other = '';

  _Wire? _live;
  final _open = <_Wire>{};
  ServerSocket? _server;
  Timer? _tick, _push;
  bool _running = false, _busy = false, _scanNow = false;
  DateTime _scanned = DateTime(0);
  String _net = '';
  Completer<void>? _agreed;

  /// The [Store.syncPrint] the other side has, as far as we know.
  String _theirs = '';

  bool get paired => _saved['token'] != null;
  bool get connected => _live != null;
  bool get searching => _busy;
  String get name => pairing == Pairing.off ? _saved['name'] ?? '' : _other;
  DateTime? get last => DateTime.tryParse(_saved['last'] ?? '');

  // ---------- on and off ----------

  Future<void> start() async {
    if (_running) return;
    try {
      _saved = jsonDecode(await read(_conf) ?? '{}');
    } on FormatException {
      _saved = {};
    }
    hasBackup = await read(_backup) != null;
    if (paired) await _run();
    notifyListeners();
  }

  /// The phone app went to the background, or pairing was closed.
  Future<void> stop() async {
    _running = false;
    pairing = Pairing.off;
    _agreed = null;
    _tick?.cancel();
    _push?.cancel();
    final s = _server;
    _server = null;
    await s?.close();
    for (final w in [..._open]) {
      w.close();
    }
    notifyListeners();
  }

  Future<void> _run() async {
    if (_running) return;
    _running = true;
    _scanNow = true;
    _tick = Timer.periodic(const Duration(seconds: 5), (_) => _beat());
    await _beat();
  }

  Future<void> _beat() async {
    if (!_running) return;
    if (calls) return _call();
    if (_server != null) return;
    try {
      final s = await ServerSocket.bind(InternetAddress.anyIPv4, port);
      if (!_running || _server != null) {
        await s.close();
        return;
      }
      _server = s;
      s.listen((c) => _open.length > 3 ? c.destroy() : _answer(c), onError: (_) {});
    } on SocketException catch (e) {
      debugPrint('Sync cannot listen: $e');
    }
  }

  /// "Sync now". The PC looks around at once. The phone can only send what it has.
  Future<void> now() async {
    if (connected) return _send();
    if (!calls) return;
    _scanNow = true;
    await _call();
  }

  Future<void> _save() => write(_conf, jsonEncode(_saved));

  // ---------- pairing ----------

  Future<void> pair() async {
    await stop();
    error = null;
    try {
      if (calls) await _makeCert();
    } catch (e) {
      debugPrint('$e');
      error = 'Could not make a key. Is openssl installed?';
      return notifyListeners();
    }
    pairing = Pairing.looking;
    notifyListeners();
    await _run();
  }

  /// You checked that the digits match.
  void agree() {
    if (pairing != Pairing.code) return;
    pairing = Pairing.waiting;
    _agreed?.complete();
    notifyListeners();
  }

  Future<void> cancelPairing() async {
    if (pairing != Pairing.off) await stop();
  }

  Future<void> unpair() async {
    _live?.send({'t': 'bye'});
    await _live?.flush();
    await _forget();
  }

  Future<void> _forget() async {
    _saved = {if (_saved['cert'] != null) 'cert': _saved['cert']};
    await _save();
    await stop();
  }

  /// Goes back to how things were before pairing. Unpairs too, or sync would undo it.
  Future<void> restoreBackup() async {
    final old = await read(_backup);
    if (old == null) return;
    if (paired) await unpair();
    await store.restore(old);
    notifyListeners();
  }

  Future<void> _makeCert() async {
    if (_saved['cert'] != null) return;
    final r = await Process.run('openssl', [
      ...'req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -noenc -keyout - -out - -days 36500 -subj /CN=Ember'.split(' ')
    ]);
    final pem = r.stdout as String;
    if (r.exitCode != 0 || !pem.contains('BEGIN CERTIFICATE')) throw StateError('openssl: ${r.stderr}');
    _saved['cert'] = pem;
    await _save();
  }

  String get _myCert {
    final pem = _saved['cert'] as String;
    final body = pem.split('-----BEGIN CERTIFICATE-----')[1].split('-----END CERTIFICATE-----')[0];
    return sha256(base64Decode(body.replaceAll(RegExp(r'\s'), '')));
  }

  Future<void> _pairOn(_Wire w, String cert, Map first) async {
    final mine = _random();
    final String theirs;
    if (calls) {
      w.send({'t': 'nonce', 'n': mine, 'name': await Bridge.deviceName()});
      final open = await w.next('open');
      theirs = open['n'] as String;
      if (sha256(utf8.encode(theirs)) != first['promise']) throw const FormatException('broken promise');
      _other = first['name'];
      code = _digits(cert, theirs, mine);
    } else {
      w.send({'t': 'pair', 'v': _version, 'promise': sha256(utf8.encode(mine)), 'name': await Bridge.deviceName()});
      final n = await w.next('nonce');
      theirs = n['n'] as String;
      _other = n['name'];
      w.send({'t': 'open', 'n': mine});
      code = _digits(cert, mine, theirs);
    }
    if (pairing != Pairing.looking) throw StateError('stopped');
    pairing = Pairing.code;
    final agreed = _agreed = Completer<void>();
    notifyListeners();

    final token = calls ? _random() : null;
    // Both people-taps are needed, in any order. If the other side stops, this stops too.
    final r = await Future.wait([
      w.next('yes', const Duration(minutes: 3)),
      agreed.future.then((_) {
        w.send({'t': 'yes', 'token': ?token});
        return const <String, dynamic>{};
      }),
    ], eagerError: true);

    await write(_backup, store.toJson());
    hasBackup = true;
    _saved = {
      if (calls) 'cert': _saved['cert'] else 'pc': cert,
      if (calls) 'addrs': [w.address],
      'token': token ?? r[0]['token'] as String,
      'name': _other,
    };
    await _save();
    pairing = Pairing.off;
  }

  static String _digits(String cert, String phone, String pc) {
    final h = sha256(utf8.encode('ember|$cert|$phone|$pc'));
    return '${int.parse(h.substring(0, 12), radix: 16) % 1000000}'.padLeft(6, '0');
  }

  static String _random() {
    final r = Random.secure();
    return List.generate(32, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  }

  // ---------- the phone's side ----------

  Future<void> _answer(Socket raw) async {
    String? cert;
    _Wire? w;
    try {
      final from = raw.remoteAddress.address;
      final s = await _inTime(SecureSocket.secure(raw, context: SecurityContext(withTrustedRoots: false), onBadCertificate: (c) {
        cert = sha256(c.der);
        return pairing == Pairing.looking || (paired && cert == _saved['pc']);
      }));
      w = _Wire(s, from);
      _open.add(w);
      if (cert == null || !_running) return;
      if (pairing == Pairing.looking) {
        await _pairOn(w, cert!, const {});
      } else {
        w.send({'t': 'hi', 'v': _version, 'token': _saved['token']});
        final m = await w.next();
        if (m['t'] == 'no') {
          error = m['why'] == 'version' ? 'Update Ember on both devices.' : '${_saved['name']} no longer knows this phone. Unpair, then pair again.';
          return;
        }
        if (m['t'] != 'ok') return;
      }
      await _talk(w);
    } catch (e) {
      _failed(e);
    } finally {
      raw.destroy();
      _done(w);
    }
  }

  // ---------- the PC's side ----------

  Future<void> _call() async {
    if (_busy || connected || !_running) return;
    _busy = true;
    try {
      final known = [for (final a in _saved['addrs'] as List? ?? []) a as String];
      for (final a in known) {
        if (await _dial(a)) return;
      }
      final all = await _hosts();
      final net = all.join();
      final age = DateTime.now().difference(_scanned);
      if (!_scanNow && net == _net && pairing == Pairing.off && age < const Duration(minutes: 2)) return;
      _scanNow = false;
      _net = net;
      _scanned = DateTime.now();
      notifyListeners();
      final left = [...all.where((a) => !known.contains(a))].reversed.toList();
      var found = false;
      await Future.wait(List.generate(64, (_) async {
        while (left.isNotEmpty && !found && _running) {
          if (await _dial(left.removeLast())) found = true;
        }
      }));
    } finally {
      _busy = false;
      if (_running) notifyListeners();
    }
  }

  /// True if Ember on the right phone answered. From there it runs on its own.
  Future<bool> _dial(String address) async {
    final Socket raw;
    try {
      raw = await Socket.connect(address, port, timeout: const Duration(milliseconds: 900));
    } on SocketException {
      return false;
    }
    _Wire? w;
    try {
      final pem = utf8.encode(_saved['cert'] as String);
      final ctx = SecurityContext(withTrustedRoots: false)
        ..useCertificateChainBytes(pem)
        ..usePrivateKeyBytes(pem);
      final s = await _inTime(SecureSocket.secureServer(raw, ctx));
      w = _Wire(s, address);
      _open.add(w);
      final m = await w.next();
      final looking = pairing == Pairing.looking;
      if (m['v'] != _version) {
        error = 'Update Ember on both devices.';
        w.send({'t': 'no', 'why': 'version'});
        await w.flush();
      } else if (!_running || connected) {
        // Too late: stopped, or another try got there first.
      } else if (looking && m['t'] == 'pair') {
        unawaited(_carryOn(w, () => _pairOn(w!, _myCert, m)));
        return true;
      } else if (!looking && m['t'] == 'hi') {
        if (paired && _equal('${m['token']}', _saved['token'])) {
          w.send({'t': 'ok'});
          final addrs = [address, for (final a in _saved['addrs'] as List? ?? []) if (a != address) a as String];
          _saved['addrs'] = addrs.take(4).toList();
          unawaited(_carryOn(w, () async {}));
          return true;
        }
        w.send({'t': 'no', 'why': 'token'});
        await w.flush();
      }
    } catch (e) {
      debugPrint('Sync: $address: $e');
    }
    raw.destroy();
    _done(w);
    return false;
  }

  Future<void> _carryOn(_Wire w, Future<void> Function() first) async {
    try {
      await first();
      await _talk(w);
    } catch (e) {
      _failed(e);
    } finally {
      _done(w);
    }
  }

  /// Gives up on a slow handshake, and closes it if it finishes after all.
  static Future<SecureSocket> _inTime(Future<SecureSocket> f) => f.timeout(const Duration(seconds: 6), onTimeout: () {
        f.then((s) => s.destroy()).ignore();
        throw TimeoutException('handshake');
      });

  /// Compares every letter, so timing gives no hints.
  static bool _equal(String a, String b) {
    if (a.length != b.length) return false;
    var d = 0;
    for (var i = 0; i < a.length; i++) {
      d |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return d == 0;
  }

  // ---------- both sides ----------

  Future<void> _talk(_Wire w) async {
    if (!_running) return;
    _live?.close();
    _live = w;
    error = null;
    _theirs = '';
    store.addListener(_changed);
    final ping = Timer.periodic(const Duration(seconds: 8), (_) => w.send({'t': 'ping'}));
    notifyListeners();
    try {
      _send();
      while (true) {
        final m = await w.next(null, const Duration(seconds: 25));
        if (m['t'] == 'bye') return await _forget();
        if (m['t'] != 'state') continue;
        _theirs = store.mergeFrom(m['data']);
        if (store.syncPrint != _theirs) _send();
        _saved['last'] = DateTime.now().toIso8601String();
        await _save();
        notifyListeners();
      }
    } finally {
      ping.cancel();
      if (_live == w) {
        _live = null;
        _push?.cancel();
        store.removeListener(_changed);
      }
    }
  }

  void _send() {
    _live?.send({'t': 'state', 'data': jsonDecode(store.toJson())});
    _theirs = store.syncPrint;
  }

  void _changed() {
    _push?.cancel();
    _push = Timer(const Duration(milliseconds: 700), () {
      if (connected && store.syncPrint != _theirs) _send();
    });
  }

  void _failed(Object e) {
    debugPrint('Sync: $e');
    if (pairing == Pairing.code || pairing == Pairing.waiting) {
      error = 'The other device stopped. Try again.';
      unawaited(stop());
    }
  }

  void _done(_Wire? w) {
    w?.close();
    _open.remove(w);
    notifyListeners();
  }

  /// Every address on the networks this PC is on, 254 per network.
  static Future<List<String>> nearby() async {
    final skip = RegExp(r'^(docker|br-|veth|virbr|tailscale|tun|wg|lo)');
    final out = <String>[];
    for (final n in await NetworkInterface.list(type: InternetAddressType.IPv4)) {
      if (skip.hasMatch(n.name)) continue;
      for (final a in n.addresses) {
        final base = a.address.substring(0, a.address.lastIndexOf('.') + 1);
        out.addAll([for (var i = 1; i < 255; i++) '$base$i'].where((x) => x != a.address));
      }
    }
    return out;
  }
}

/// One connection. Messages are JSON, one per line.
class _Wire {
  _Wire(this._s, this.address) {
    // A dropped connection also fails here. next() already reports it.
    _s.done.ignore();
  }

  final SecureSocket _s;
  final String address;
  bool _closed = false;
  late final _lines = StreamIterator(_split());

  /// No real save comes near this. Stops a stranger from filling the memory.
  static const _most = 16 << 20;

  Stream<String> _split() async* {
    var buf = BytesBuilder(copy: false);
    await for (final chunk in _s) {
      var from = 0;
      for (var i = chunk.indexOf(10); i != -1; i = chunk.indexOf(10, from)) {
        buf.add(chunk.sublist(from, i));
        yield utf8.decode(buf.takeBytes());
        from = i + 1;
      }
      buf.add(chunk.sublist(from));
      if (buf.length > _most) throw const FormatException('message too long');
    }
  }

  void send(Map<String, dynamic> m) {
    if (_closed) return;
    try {
      _s.write('${jsonEncode(m)}\n');
    } catch (_) {
      close();
    }
  }

  Future<void> flush() async {
    try {
      await _s.flush().timeout(const Duration(seconds: 2));
    } catch (_) {
      // It is gone already.
    }
  }

  /// The next message. With [type], anything else is an error.
  Future<Map<String, dynamic>> next([String? type, Duration wait = const Duration(seconds: 10)]) async {
    if (!await _lines.moveNext().timeout(wait)) throw const SocketException.closed();
    final m = jsonDecode(_lines.current) as Map<String, dynamic>;
    if (type != null && m['t'] != type) throw FormatException('wanted $type, got ${m['t']}');
    return m;
  }

  void close() {
    if (_closed) return;
    _closed = true;
    _s.destroy();
  }
}
