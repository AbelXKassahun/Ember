// Two stores, two Syncs, one real TLS connection over this machine's own network.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ember/data/bridge.dart';
import 'package:ember/data/models.dart';
import 'package:ember/data/sha256.dart';
import 'package:ember/data/store.dart';
import 'package:ember/data/sync.dart';
import 'package:flutter_test/flutter_test.dart';

class Device {
  final store = Store.other();
  final files = <String, String>{};
  late Sync sync;
  Device(bool pc, int port) {
    sync = make(pc, port);
  }
  Sync make(bool pc, int port) => Sync(store,
      calls: pc,
      port: port,
      hosts: () async => ['127.0.0.1'],
      read: (n) async => files[n],
      write: (n, t) async => t == null ? files.remove(n) : files[n] = t);
}

Future<void> until(bool Function() ok, [String what = '']) async {
  for (var i = 0; i < 150; i++) {
    if (ok()) return;
    await Future.delayed(const Duration(milliseconds: 100));
  }
  fail('Waited too long: $what');
}

void main() {
  late Device phone, pc;
  late int port;

  setUp(() async {
    Bridge.fileLoad = () async => null;
    Bridge.fileSave = (_) async {};
    final s = await ServerSocket.bind('127.0.0.1', 0);
    port = s.port;
    await s.close();
    phone = Device(false, port);
    pc = Device(true, port);
    phone.store.saveTask(Task(id: 't', title: 'Report', date: '2026-12-24'));
  });
  tearDown(() async {
    await phone.sync.stop();
    await pc.sync.stop();
  });

  Future<void> showCodes() async {
    await phone.sync.pair();
    unawaited(pc.sync.pair());
    await until(() => phone.sync.pairing == Pairing.code && pc.sync.pairing == Pairing.code, 'codes');
  }

  Future<void> pairUp() async {
    await showCodes();
    phone.sync.agree();
    pc.sync.agree();
    await until(() => phone.sync.connected && pc.sync.connected && phone.store.syncPrint == pc.store.syncPrint, 'first sync');
  }

  test('sha256 matches the official examples', () {
    expect(sha256([]), 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855');
    expect(sha256(utf8.encode('abc')), 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');
    expect(sha256(utf8.encode('abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq')),
        '248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1');
    expect(sha256(List.filled(1000000, 97)), 'cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0');
  });

  test('same digits on both, nothing moves before both agree, then changes flow both ways', () async {
    await showCodes();
    expect(phone.sync.code, pc.sync.code);
    expect(phone.sync.code.length, 6);
    phone.sync.agree();
    await Future.delayed(const Duration(milliseconds: 400));
    expect((pc.store.tasks.length, pc.sync.paired, phone.sync.paired), (0, false, false));
    pc.sync.agree();
    await until(() => pc.store.tasks.isNotEmpty, 'first sync');
    expect(jsonDecode(phone.files['before-sync.json']!)['tasks'][0]['title'], 'Report');

    pc.store.saveTask(Task(id: 'p', title: 'From the PC', date: ''));
    await until(() => phone.store.tasks.length == 2, 'PC to phone');
    phone.store.deleteTask('t');
    await until(() => pc.store.tasks.length == 1, 'phone to PC');
    expect(pc.sync.last, isNotNull);
  });

  test('comes back by itself with offline changes from both sides', () async {
    await pairUp();
    await phone.sync.stop();
    await until(() => !pc.sync.connected, 'PC notices');
    phone.store.saveTask(Task(id: 'a', title: 'Offline phone', date: ''));
    pc.store.saveTask(Task(id: 'b', title: 'Offline PC', date: ''));
    // As after closing the app: only the files are left.
    phone.sync = phone.make(false, port);
    await phone.sync.start();
    await until(() => phone.store.tasks.length == 3 && pc.store.tasks.length == 3, 'reconnect');
  }, timeout: const Timeout(Duration(seconds: 40)));

  test('saying no on one side stops the other, and nothing is paired', () async {
    await showCodes();
    phone.sync.agree();
    await pc.sync.cancelPairing();
    await until(() => phone.sync.pairing == Pairing.off, 'phone stops');
    expect((phone.sync.paired, pc.sync.paired, phone.sync.error != null), (false, false, true));
    expect(pc.store.tasks, isEmpty);
  });

  test('a stranger PC gets nothing from a paired phone', () async {
    await pairUp();
    await pc.sync.stop();
    await until(() => !phone.sync.connected, 'phone notices');
    final thief = Device(true, port);
    await thief.sync.pair();
    final cert = jsonDecode(thief.files['sync.json']!)['cert'];
    await thief.sync.stop();
    // Knows the secret, but has another certificate.
    final secret = jsonDecode(pc.files['sync.json']!)['token'];
    thief.files['sync.json'] = jsonEncode({'cert': cert, 'token': secret, 'addrs': ['127.0.0.1']});
    await thief.sync.start();
    await Future.delayed(const Duration(seconds: 1));
    expect((thief.sync.connected, phone.sync.connected, thief.store.tasks.length), (false, false, 0));
    await thief.sync.stop();
  });

  test('a phone with the wrong secret gets nothing, and is told', () async {
    await pairUp();
    await phone.sync.stop();
    await pc.sync.stop();
    phone.files['sync.json'] = jsonEncode(jsonDecode(phone.files['sync.json']!)..['token'] = '0' * 64);
    pc.store.saveTask(Task(id: 'x', title: 'Secret', date: ''));
    await phone.sync.start();
    await pc.sync.start();
    await until(() => phone.sync.error != null, 'told');
    expect((pc.sync.connected, phone.store.tasks.length), (false, 1));
  });

  test('noise on the port does not hurt', () async {
    await pairUp();
    final s = await Socket.connect('127.0.0.1', port);
    s.done.ignore();
    s.listen((_) {}, onError: (_) {});
    s.add(List.filled(5000, 65));
    await Future.delayed(const Duration(milliseconds: 300));
    s.destroy();
    pc.store.saveTask(Task(id: 'p', title: 'Still works', date: ''));
    await until(() => phone.store.tasks.length == 2, 'still syncing');
  });

  test('unpairing on one side unpairs both and keeps the data', () async {
    await pairUp();
    await pc.sync.unpair();
    await until(() => !phone.sync.paired, 'phone unpairs');
    expect((pc.sync.paired, pc.store.tasks.length, phone.store.tasks.length), (false, 1, 1));
    // And they can pair again.
    await pairUp();
  });

  test('the backup brings back how it was', () async {
    pc.store.saveTask(Task(id: 'p', title: 'PC', date: ''));
    await pairUp();
    expect(phone.store.tasks.length, 2);
    await phone.sync.restoreBackup();
    expect((phone.store.tasks.single.id, phone.sync.paired), ('t', false));
  });
}
