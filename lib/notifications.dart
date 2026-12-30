/// Local notifications that are removed when the user leaves.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'account_switch_coordinator.dart';

export 'package:flutter_local_notifications/flutter_local_notifications.dart';

class UserNotifications {
  final plugin = FlutterLocalNotificationsPlugin();
  var _nextId = 0;

  /// A notification problem must never stop app start or saving.
  Future<void> _safe(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      debugPrint('Notification error: $e');
    }
  }

  Future<void> init({String androidIcon = '@mipmap/ic_launcher'}) =>
      _safe(() async {
        await plugin.initialize(
          settings: InitializationSettings(
            android: AndroidInitializationSettings(androidIcon),
          ),
        );
      });

  Future<void> askPermission() => _safe(() async {
    await plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
  });

  Future<void> show(String title, String body) => _safe(() async {
    await plugin.show(
      id: _nextId++ + DateTime.now().millisecondsSinceEpoch % 100000000,
      title: title,
      body: body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'saved_notes',
          'Saved notes',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
    );
  });

  /// Errors are not hidden here, so a failed cleanup can be retried.
  Future<void> cancelAll() => plugin.cancelAll();
}

class NotificationStep extends SwitchStep {
  NotificationStep(this.notifications);
  final UserNotifications notifications;

  @override
  String get name => 'Notifications';

  @override
  Future<void> leave(String userId) => notifications.cancelAll();
}
