/// One job in an account switch, for example "close storage".
abstract class SwitchStep {
  /// Shown in progress events and errors.
  String get name;

  /// Cleans up after [userId]. It MUST be safe to run twice, and safe to run
  /// after an app restart when nothing was opened. Throw if cleanup fails.
  Future<void> leave(String userId);

  /// Prepares things for [userId]. Does nothing unless overridden.
  Future<void> enter(String userId) async {}
}

/// A step made from two functions, for background tasks and streams.
class CallbackStep extends SwitchStep {
  CallbackStep(this.name, {required this.onLeave, this.onEnter});

  @override
  final String name;
  final Future<void> Function(String userId) onLeave;
  final Future<void> Function(String userId)? onEnter;

  @override
  Future<void> leave(String userId) => onLeave(userId);

  @override
  Future<void> enter(String userId) async => onEnter?.call(userId);
}
