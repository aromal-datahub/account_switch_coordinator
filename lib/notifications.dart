/// Local notifications that are removed when the user leaves. Android only.
library;

import 'package:flutter/foundation.dart';

import 'account_switch_coordinator.dart';
import 'src/native.dart';

class UserNotifications {
  var _nextId = 0;

  /// A notification problem must never stop app start or saving.
  Future<void> _safe(String method, [Map<String, Object>? arguments]) async {
    try {
      await native.invokeMethod<void>(method, arguments);
    } catch (e) {
      debugPrint('Notification error: $e');
    }
  }

  Future<void> askPermission() => _safe('requestPermission');

  Future<void> show(String title, String body) => _safe('show', {
    'id': _nextId++ + DateTime.now().millisecondsSinceEpoch % 100000000,
    'title': title,
    'body': body,
  });

  /// Errors are not hidden here, so a failed cleanup can be retried.
  Future<void> cancelAll() => native.invokeMethod<void>('cancelAll');
}

class NotificationStep extends SwitchStep {
  NotificationStep(this.notifications);
  final UserNotifications notifications;

  @override
  String get name => 'Notifications';

  @override
  Future<void> leave(String userId) => notifications.cancelAll();
}
