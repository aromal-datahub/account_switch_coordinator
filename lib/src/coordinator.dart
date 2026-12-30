import 'journal.dart';
import 'switch_step.dart';

enum SwitchPhase { leave, enter }

enum SwitchStatus { started, done, failed }

/// Progress of one step, for logs and progress screens.
class SwitchEvent {
  const SwitchEvent(this.step, this.userId, this.phase, this.status);
  final String step;
  final String userId;
  final SwitchPhase phase;
  final SwitchStatus status;

  @override
  String toString() => '${phase.name} $userId: $step ${status.name}';
}

/// A step failed. No user is left open unless a later retry succeeds.
class SwitchException implements Exception {
  SwitchException(this.step, this.userId, this.phase, this.cause);
  final String step;
  final String userId;
  final SwitchPhase phase;
  final Object cause;

  @override
  String toString() => 'Step "$step" failed to ${phase.name} $userId: $cause';
}

/// Another switch or recovery is still running.
class SwitchBusyException implements Exception {
  @override
  String toString() => 'An account switch is already running';
}

class AccountSwitchCoordinator {
  /// [steps] are given in leave order. They are entered in reverse order.
  AccountSwitchCoordinator({
    required List<SwitchStep> steps,
    required this.journal,
    this.onEvent,
  }) : steps = List.unmodifiable(steps);

  final List<SwitchStep> steps;
  final SwitchJournal journal;
  final void Function(SwitchEvent event)? onEvent;

  bool _busy = false;
  bool get isBusy => _busy;

  /// The user whose switch finished successfully, or null.
  Future<String?> activeUser() async {
    final state = await journal.read();
    return state.opening == null ? state.active : null;
  }

  /// Call at app start, before showing any data. Cleans up whatever an earlier
  /// run left open, and returns true if there was something to clean.
  Future<bool> recover() => _locked(_leaveAll);

  /// Leaves the current user, then enters [userId]. Null means logout.
  /// Check the person's PIN or password before calling this.
  Future<void> switchTo(String? userId) => _locked(() async {
    await _leaveAll();
    if (userId == null) return;
    await journal.write(SwitchState(opening: userId));
    try {
      for (final step in steps.reversed) {
        await _run(step, userId, SwitchPhase.enter);
      }
      await journal.write(SwitchState(active: userId));
    } catch (_) {
      try {
        await _leaveAll();
      } catch (_) {
        // The journal still names the user, so recover() will retry.
      }
      rethrow;
    }
  });

  /// The journal is cleared only after every step has succeeded.
  Future<bool> _leaveAll() async {
    final state = await journal.read();
    final users = {state.opening, state.active}.whereType<String>().toList();
    if (users.isEmpty) return false;
    for (final user in users) {
      for (final step in steps) {
        await _run(step, user, SwitchPhase.leave);
      }
    }
    await journal.write(const SwitchState());
    return true;
  }

  Future<void> _run(SwitchStep step, String user, SwitchPhase phase) async {
    void report(SwitchStatus status) =>
        onEvent?.call(SwitchEvent(step.name, user, phase, status));

    report(SwitchStatus.started);
    try {
      await (phase == SwitchPhase.leave ? step.leave(user) : step.enter(user));
    } catch (error, stack) {
      report(SwitchStatus.failed);
      Error.throwWithStackTrace(
        SwitchException(step.name, user, phase, error),
        stack,
      );
    }
    report(SwitchStatus.done);
  }

  Future<T> _locked<T>(Future<T> Function() job) async {
    if (_busy) throw SwitchBusyException();
    _busy = true;
    try {
      return await job();
    } finally {
      _busy = false;
    }
  }
}
