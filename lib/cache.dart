/// Separate download cache for each user.
library;

import 'dart:io';

import 'account_switch_coordinator.dart';
import 'src/names.dart';

class UserCache {
  UserCache({this.stalePeriod = const Duration(days: 7), this.maxFiles = 50});

  final Duration stalePeriod;
  final int maxFiles;
  final _spaces = <String, CacheSpace>{};
  String? _root;

  void init(String rootDirectory) => _root = rootDirectory;

  CacheSpace of(String userId) =>
      _spaces.putIfAbsent(checkName(userId), () => CacheSpace._(this, userId));

  Future<void> clear(String userId) => of(userId).clear();
}

class CacheSpace {
  CacheSpace._(this._cache, this.userId);

  final UserCache _cache;
  final String userId;
  int _clears = 0;
  int _downloads = 0;

  Directory get _folder {
    final root = _cache._root ?? (throw StateError('Call init() first'));
    return Directory('$root/cache/$userId');
  }

  File _fileFor(String url) => File('${_folder.path}/${_hash(url)}');

  /// The saved copy, or null when missing or too old.
  Future<File?> getFileFromCache(String url) async {
    final file = _fileFor(url);
    if (!await file.exists()) return null;
    final age = DateTime.now().difference(await file.lastModified());
    return age < _cache.stalePeriod ? file : null;
  }

  /// The saved copy, downloading it first when needed.
  Future<File> getSingleFile(String url) async {
    final clearsAtStart = _clears;
    final cached = await getFileFromCache(url);
    if (cached != null) return cached;

    final file = _fileFor(url);
    final part = File('${file.path}.${_downloads++}.part');
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    try {
      await _folder.create(recursive: true);
      final request = await client.getUrl(Uri.parse(url));
      final response = await request.close();
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('Download failed (${response.statusCode})');
      }
      await response.pipe(part.openWrite());
      // The user left while downloading: do not keep the file.
      if (clearsAtStart != _clears) {
        throw StateError('Cache was cleared during the download');
      }
      await part.rename(file.path);
      await _trim();
      return file;
    } catch (_) {
      if (clearsAtStart != _clears) {
        throw StateError('Cache was cleared during the download');
      }
      rethrow;
    } finally {
      client.close(force: true);
      if (await part.exists()) await part.delete();
    }
  }

  Future<void> clear() async {
    _clears++;
    final folder = _folder;
    if (await folder.exists()) await folder.delete(recursive: true);
  }

  /// Deletes the oldest files above the limit.
  Future<void> _trim() async {
    final files = [
      await for (final entry in _folder.list())
        if (entry is File && !entry.path.endsWith('.part')) entry,
    ];
    if (files.length <= _cache.maxFiles) return;
    files.sort((a, b) => a.lastModifiedSync().compareTo(b.lastModifiedSync()));
    for (final file in files.take(files.length - _cache.maxFiles)) {
      await file.delete();
    }
  }

  /// FNV-1a: a short file name for any link.
  static String _hash(String text) {
    var hash = 0xcbf29ce484222325;
    for (final unit in text.codeUnits) {
      hash = (hash ^ unit) * 0x100000001b3;
    }
    return '${hash.toUnsigned(63).toRadixString(16)}_${text.length}';
  }
}

class CacheStep extends SwitchStep {
  CacheStep(this.cache);
  final UserCache cache;

  @override
  String get name => 'Download cache';

  @override
  Future<void> leave(String userId) => cache.clear(userId);
}
