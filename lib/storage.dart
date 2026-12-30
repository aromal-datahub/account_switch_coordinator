/// Separate records and files for each user, kept in JSON files.
library;

import 'dart:convert';
import 'dart:io';

import 'account_switch_coordinator.dart';
import 'src/names.dart';

class UserStorage {
  String? _root;
  String? _user;
  Future<void> _queue = Future.value();

  /// Call once at app start with a private app folder.
  void init(String rootDirectory) => _root = rootDirectory;

  String get root => _root ?? (throw StateError('Call init() first'));

  /// The user whose records are open, or null.
  String? get openUser => _user;

  Future<void> open(String userId) async {
    await _queue;
    folder(userId);
    _user = userId;
  }

  /// Blocks new reads and writes, then waits for running ones.
  Future<void> close() async {
    _user = null;
    await _queue;
  }

  Directory folder(String userId) =>
      Directory('$root/users/${checkName(userId)}')
        ..createSync(recursive: true);

  Collection<T> collection<T>(
    String name, {
    required String Function(T item) getId,
    required Map<String, dynamic> Function(T item) toJson,
    required T Function(Map<String, dynamic> json) fromJson,
  }) => Collection<T>._(this, checkName(name), getId, toJson, fromJson);

  /// Runs one job at a time, so two writes cannot overwrite each other.
  Future<R> _locked<R>(Future<R> Function() job) {
    final result = _queue.then((_) => job());
    _queue = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }
}

/// A set of records that belongs to whichever user is open.
class Collection<T> {
  Collection._(
    this._storage,
    this.name,
    this._getId,
    this._toJson,
    this._fromJson,
  );

  final UserStorage _storage;
  final String name;
  final String Function(T item) _getId;
  final Map<String, dynamic> Function(T item) _toJson;
  final T Function(Map<String, dynamic> json) _fromJson;

  /// Empty when no user is open.
  Future<List<T>> getAll() {
    final user = _storage._user; // fixed now, even if a switch follows
    return _storage._locked(() async {
      if (user == null) return <T>[];
      final data = await _read(user);
      return [
        for (final json in data.items.values)
          _fromJson(Map<String, dynamic>.from(json as Map)),
      ];
    });
  }

  Future<T?> get(String id) async {
    for (final item in await getAll()) {
      if (_getId(item) == id) return item;
    }
    return null;
  }

  /// Adds or replaces a record. [needSync] marks it as not yet uploaded.
  Future<void> save(T item, {bool needSync = true}) {
    final id = _getId(item);
    final json = _toJson(item);
    return _change((data) {
      data.items[id] = json;
      needSync ? data.pending[id] = 'save' : data.pending.remove(id);
    });
  }

  Future<void> delete(String id) => _change((data) {
    data.items.remove(id);
    data.pending[id] = 'delete';
  });

  /// Changes still to upload: record id to 'save' or 'delete'.
  Future<Map<String, String>> pending() {
    final user = _storage._user;
    return _storage._locked(() async {
      if (user == null) return <String, String>{};
      return Map<String, String>.from((await _read(user)).pending);
    });
  }

  Future<void> markSynced(String id) =>
      _change((data) => data.pending.remove(id));

  Future<void> _change(void Function(_Data data) edit) {
    final user = _storage._user;
    if (user == null) return Future.error(StateError('No user is open'));
    return _storage._locked(() async {
      final data = await _read(user);
      edit(data);
      final file = _file(user);
      await file.parent.create(recursive: true);
      // Write a temporary file, then rename, so a crash cannot leave half a file.
      final temp = File('${file.path}.tmp');
      await temp.writeAsString(
        jsonEncode({'items': data.items, 'pending': data.pending}),
        flush: true,
      );
      await temp.rename(file.path);
    });
  }

  File _file(String user) =>
      File('${_storage.folder(user).path}/db/$name.json');

  Future<_Data> _read(String user) async {
    final file = _file(user);
    if (!await file.exists()) return _Data({}, {});
    final json = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    return _Data(
      Map<String, dynamic>.from(json['items'] as Map),
      Map<String, dynamic>.from(json['pending'] as Map),
    );
  }
}

class _Data {
  _Data(this.items, this.pending);
  final Map<String, dynamic> items, pending;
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
