import 'dart:async';
import 'dart:io';

import 'package:account_switch_coordinator/account_switch_coordinator.dart';
import 'package:flutter_test/flutter_test.dart';

class Fake extends SwitchStep {
  Fake(this.name, this.log);
  @override
  final String name;
  final List<String> log;
  bool failLeave = false, failEnter = false;
  Completer<void>? hold;

  @override
  Future<void> leave(String userId) async {
    if (hold != null) await hold!.future;
    if (failLeave) throw StateError('leave');
    log.add('leave $name $userId');
  }

  @override
  Future<void> enter(String userId) async {
    if (failEnter) throw StateError('enter');
    log.add('enter $name $userId');
  }
}

void main() {
  late List<String> log;
  late Fake tasks, storage;
  late MemoryJournal journal;
  late AccountSwitchCoordinator coordinator;

  setUp(() {
    log = [];
    tasks = Fake('tasks', log);
    storage = Fake('storage', log);
    journal = MemoryJournal();
    coordinator = AccountSwitchCoordinator(
      steps: [tasks, storage],
      journal: journal,
    );
  });

  test('enters in reverse order', () async {
    await coordinator.switchTo('a');
    expect(log, ['enter storage a', 'enter tasks a']);
    expect(await coordinator.activeUser(), 'a');
  });

  test('leaves the old user completely before entering the new one', () async {
    await coordinator.switchTo('a');
    log.clear();
    await coordinator.switchTo('b');
    expect(log, [
      'leave tasks a',
      'leave storage a',
      'enter storage b',
      'enter tasks b',
    ]);
  });

  test('logout leaves nothing open', () async {
    await coordinator.switchTo('a');
    await coordinator.switchTo(null);
    expect(await coordinator.activeUser(), null);
  });

  test('failed cleanup opens nobody and can be retried', () async {
    await coordinator.switchTo('a');
    storage.failLeave = true;
    log.clear();
    await expectLater(
      coordinator.switchTo('b'),
      throwsA(isA<SwitchException>()),
    );
    expect(log.where((l) => l.startsWith('enter')), isEmpty);
    expect(journal.state.active, 'a');
    storage.failLeave = false;
    expect(await coordinator.recover(), true);
    expect(journal.state.active, null);
  });

  test('failed enter cleans up the new user', () async {
    storage.failEnter = false;
    tasks.failEnter = true;
    await expectLater(
      coordinator.switchTo('b'),
      throwsA(isA<SwitchException>()),
    );
    expect(log, ['enter storage b', 'leave tasks b', 'leave storage b']);
    expect(journal.state.opening, null);
    expect(await coordinator.activeUser(), null);
  });

  test('recover finishes a switch interrupted while opening', () async {
    journal.state = const SwitchState(opening: 'b');
    expect(await coordinator.recover(), true);
    expect(log, ['leave tasks b', 'leave storage b']);
  });

  test('recover does nothing when clean', () async {
    expect(await coordinator.recover(), false);
    expect(log, isEmpty);
  });

  test('only one switch runs at a time', () async {
    await coordinator.switchTo('a');
    tasks.hold = Completer<void>();
    final first = coordinator.switchTo('b');
    await expectLater(
      coordinator.switchTo(null),
      throwsA(isA<SwitchBusyException>()),
    );
    tasks.hold!.complete();
    await first;
    expect(await coordinator.activeUser(), 'b');
    expect(coordinator.isBusy, false);
  });

  test('file journal survives a restart', () async {
    final dir = await Directory.systemTemp.createTemp();
    final path = '${dir.path}/journal.json';
    await AccountSwitchCoordinator(
      steps: [storage],
      journal: FileJournal(path),
    ).switchTo('a');
    log.clear();
    final restarted = AccountSwitchCoordinator(
      steps: [storage],
      journal: FileJournal(path),
    );
    expect(await restarted.recover(), true);
    expect(log, ['leave storage a']);
    await dir.delete(recursive: true);
  });
}
