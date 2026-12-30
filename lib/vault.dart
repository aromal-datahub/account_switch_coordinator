/// Everything together: storage, cache, notifications, login and switching.
library;

import 'package:flutter/painting.dart';

import 'account_switch_coordinator.dart';
import 'auth.dart';
import 'cache.dart';
import 'notifications.dart';
import 'src/native.dart';
import 'storage.dart';

export 'account_switch_coordinator.dart';
export 'auth.dart';
export 'cache.dart';
export 'notifications.dart';
export 'storage.dart';

class ImageMemoryStep extends SwitchStep {
  @override
  String get name => 'Images in memory';

  @override
  Future<void> leave(String userId) async {
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages();
  }
}

class AccountVault {
  AccountVault({required this.sessions});

  final SessionManager sessions;
  final storage = UserStorage();
  final cache = UserCache();
  final notifications = UserNotifications();
  late final AccountSwitchCoordinator coordinator;

  /// Call once at app start, before anything else.
  Future<void> init() async {
    final folder = await native.invokeMethod<String>('documentsDirectory');
    if (folder == null) throw StateError('No app folder');
    storage.init(folder);
    cache.init(folder);
  }

  /// Call once, after [init].
  /// [appSteps] are your own jobs; they are left first and entered last.
  /// [wrap] can decorate every step, for example to test failures.
  void createCoordinator({
    List<SwitchStep> appSteps = const [],
    SwitchStep Function(SwitchStep step)? wrap,
    void Function(SwitchEvent event)? onEvent,
  }) {
    final steps = <SwitchStep>[
      ...appSteps,
      AuthStep(sessions),
      StorageStep(storage),
      CacheStep(cache),
      ImageMemoryStep(),
      NotificationStep(notifications),
    ];
    coordinator = AccountSwitchCoordinator(
      steps: wrap == null ? steps : steps.map(wrap).toList(),
      journal: FileJournal('${storage.root}/switch_journal.json'),
      onEvent: onEvent,
    );
  }
}
