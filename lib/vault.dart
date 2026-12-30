/// Everything together: storage, cache, notifications, login and switching.
library;

import 'account_switch_coordinator.dart';
import 'auth.dart';
import 'cache.dart';
import 'notifications.dart';
import 'storage.dart';

export 'account_switch_coordinator.dart';
export 'auth.dart' show AuthStep;
export 'cache.dart' show CacheStep, ImageMemoryStep, UserCache;
export 'notifications.dart' show NotificationStep, UserNotifications;
export 'storage.dart' show StorageStep, UserStorage;

class AccountVault {
  AccountVault({required this.accounts});

  final AuthManagerGroup accounts;
  final storage = UserStorage();
  final cache = UserCache();
  final notifications = UserNotifications();
  late final AccountSwitchCoordinator coordinator;

  /// Call once, after storage.init().
  /// [appSteps] are your own jobs; they are left first and entered last.
  /// [wrap] can decorate every step, for example to test failures.
  void createCoordinator({
    List<SwitchStep> appSteps = const [],
    SwitchStep Function(SwitchStep step)? wrap,
    void Function(SwitchEvent event)? onEvent,
  }) {
    final steps = <SwitchStep>[
      ...appSteps,
      AuthStep(accounts),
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
