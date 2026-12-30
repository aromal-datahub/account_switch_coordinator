import 'dart:convert';
import 'dart:io';

/// What must survive an app restart.
class SwitchState {
  const SwitchState({this.active, this.opening});

  /// User whose data is open.
  final String? active;

  /// User being opened by a switch that has not finished.
  final String? opening;
}

/// Where the state is kept. Implement this to use another store.
abstract class SwitchJournal {
  Future<SwitchState> read();
  Future<void> write(SwitchState state);
}

/// For tests only: forgets everything when the app closes.
class MemoryJournal implements SwitchJournal {
  SwitchState state = const SwitchState();

  @override
  Future<SwitchState> read() async => state;

  @override
  Future<void> write(SwitchState value) async => state = value;
}

/// Keeps the state in a small JSON file (not for web).
class FileJournal implements SwitchJournal {
  FileJournal(this.path);
  final String path;

  @override
  Future<SwitchState> read() async {
    final file = File(path);
    if (!await file.exists()) return const SwitchState();
    final json = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    return SwitchState(
      active: json['active'] as String?,
      opening: json['opening'] as String?,
    );
  }

  @override
  Future<void> write(SwitchState state) async {
    // Write a temporary file, then rename, so a crash cannot leave half a file.
    final temp = File('$path.tmp');
    await temp.writeAsString(
      jsonEncode({'active': state.active, 'opening': state.opening}),
      flush: true,
    );
    await temp.rename(path);
  }
}
