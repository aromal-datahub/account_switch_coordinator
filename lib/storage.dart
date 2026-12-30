/// Separate database and file folder for each user.
library;

import 'dart:io';

import 'package:local_first/local_first.dart';
import 'package:local_first_sqlite_storage/local_first_sqlite_storage.dart';
import 'package:path_provider/path_provider.dart';

import 'account_switch_coordinator.dart';

export 'package:local_first/local_first.dart';
export 'package:local_first_sqlite_storage/local_first_sqlite_storage.dart';
export 'package:path_provider/path_provider.dart';

class UserStorage {
  final SqliteLocalFirstStorage database = SqliteLocalFirstStorage();
  late final String root;

  /// Call once at app start with every repository of the app.
  Future<void> init(
    List<LocalFirstRepository> repositories, {
    List<DataSyncStrategy> syncStrategies = const [],
  }) async {
    root = (await getApplicationDocumentsDirectory()).path;
    final client = LocalFirstClient(
      repositories: repositories,
      localStorage: database,
      syncStrategies: syncStrategies,
    );
    await client.initialize();
    await close();
  }

  Future<void> open(String userId) => database.useNamespace('user_$userId');

  Future<void> close() => database.useNamespace('logged_out');

  Directory folder(String userId) =>
      Directory('$root/users/$userId')..createSync(recursive: true);
}

class StorageStep extends SwitchStep {
  StorageStep(this.storage);
  final UserStorage storage;

  @override
  String get name => 'Database';

  @override
  Future<void> enter(String userId) => storage.open(userId);

  @override
  Future<void> leave(String userId) => storage.close();
}
