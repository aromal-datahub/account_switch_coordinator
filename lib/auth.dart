/// A small in-memory login session.
library;

import 'dart:convert';
import 'dart:math';

import 'account_switch_coordinator.dart';

class AuthException implements Exception {
  AuthException(this.message);
  final String message;

  @override
  String toString() => message;
}

class Session {
  Session(this.userId, this.token, this.expiresAt);
  final String userId;
  final String token;
  final DateTime expiresAt;

  bool get isExpired => !DateTime.now().isBefore(expiresAt);
}

/// Keeps one session in memory. Nothing is saved, so a restart logs out.
class SessionManager {
  SessionManager({
    required this.verify,
    this.lifetime = const Duration(hours: 1),
  });

  /// Your check of the PIN or password, for example a server call.
  final Future<bool> Function(String userId, String secret) verify;
  final Duration lifetime;
  Session? _session;

  Session? get current => (_session?.isExpired ?? true) ? null : _session;

  Future<Session> login(String userId, String secret) async {
    if (!await verify(userId, secret)) {
      throw AuthException('Wrong PIN or password');
    }
    final random = Random.secure();
    final token = base64UrlEncode(
      List.generate(32, (_) => random.nextInt(256)),
    );
    return _session = Session(userId, token, DateTime.now().add(lifetime));
  }

  Future<void> logout(String userId) async {
    if (_session?.userId == userId) _session = null;
  }
}

class AuthStep extends SwitchStep {
  AuthStep(this.sessions);
  final SessionManager sessions;

  @override
  String get name => 'Login session';

  @override
  Future<void> leave(String userId) => sessions.logout(userId);
}
