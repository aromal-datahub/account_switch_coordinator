/// Ends the old user's login session.
library;

import 'package:flutter/foundation.dart';
import 'package:zero_auth/zero_auth.dart';

import 'account_switch_coordinator.dart';

export 'package:zero_auth/zero_auth.dart';

class AuthStep extends SwitchStep {
  AuthStep(this.accounts);
  final AuthManagerGroup accounts;

  @override
  String get name => 'Login session';

  @override
  Future<void> leave(String userId) async {
    try {
      await accounts.forAccount(userId).logout();
    } catch (e) {
      // Suits in-memory tokens. Saved tokens must also be deleted here.
      debugPrint('Sign out: $e');
    }
  }
}
