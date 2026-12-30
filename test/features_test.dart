import 'dart:async';
import 'dart:io';

import 'package:account_switch_coordinator/auth.dart';
import 'package:account_switch_coordinator/cache.dart';
import 'package:account_switch_coordinator/storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory dir;
  late UserStorage storage;
  late Collection<String> notes;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp();
    storage = UserStorage()..init(dir.path);
    notes = storage.collection<String>(
      'note',
      getId: (s) => s,
      toJson: (s) => {'text': s},
      fromJson: (j) => j['text'] as String,
    );
  });

  test('one user cannot read another user records', () async {
    await storage.open('a');
    await notes.save('secret');
    await storage.close();
    expect(await notes.getAll(), <String>[]);
    await storage.open('b');
    expect(await notes.getAll(), <String>[]);
    await storage.open('a');
    expect(await notes.getAll(), ['secret']);
  });

  test('saving with no user is refused', () async {
    await expectLater(notes.save('x'), throwsA(isA<StateError>()));
  });

  test('many saves at once are all kept', () async {
    await storage.open('a');
    await Future.wait([for (var i = 0; i < 20; i++) notes.save('n$i')]);
    expect((await notes.getAll()).length, 20);
    expect((await notes.pending()).length, 20);
  });

  test('a save started before logout stays with its user', () async {
    await storage.open('a');
    final saving = notes.save('late');
    await storage.close();
    await storage.open('b');
    await saving;
    expect(await notes.getAll(), <String>[]);
  });

  test('bad user ids are refused', () async {
    await expectLater(storage.open('../x'), throwsA(isA<ArgumentError>()));
  });

  test('cache is separate and can be cleared', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen(
      (r) => r.response
        ..write('picture')
        ..close(),
    );
    final url = 'http://127.0.0.1:${server.port}/p';
    final cache = UserCache()..init(dir.path);
    final file = await cache.of('a').getSingleFile(url);
    expect(await file.readAsString(), 'picture');
    expect(await cache.of('b').getFileFromCache(url), null);
    await cache.clear('a');
    expect(await cache.of('a').getFileFromCache(url), null);
    await server.close(force: true);
  });

  test('a download that finishes after logout is not kept', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final arrived = Completer<HttpRequest>();
    server.listen(arrived.complete);
    final url = 'http://127.0.0.1:${server.port}/p';
    final cache = UserCache()..init(dir.path);
    final download = cache.of('a').getSingleFile(url);
    final failed = expectLater(download, throwsA(isA<StateError>()));
    final request = await arrived.future;
    await cache.clear('a');
    request.response.write('picture');
    await request.response.close();
    await failed;
    expect(await cache.of('a').getFileFromCache(url), null);
    await server.close(force: true);
  });

  test('session: wrong PIN is refused and logout ends it', () async {
    final sessions = SessionManager(verify: (u, s) async => s == '1111');
    await expectLater(
      sessions.login('a', '0000'),
      throwsA(isA<AuthException>()),
    );
    await sessions.login('a', '1111');
    expect(sessions.current?.userId, 'a');
    await sessions.logout('a');
    expect(sessions.current, null);
  });
}
