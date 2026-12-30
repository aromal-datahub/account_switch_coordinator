/// Separate download cache for each user.
library;

import 'package:flutter/painting.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

import 'account_switch_coordinator.dart';

export 'package:flutter_cache_manager/flutter_cache_manager.dart';

class UserCache {
  final _managers = <String, CacheManager>{};

  CacheManager of(String userId) => _managers.putIfAbsent(
    userId,
    () => CacheManager(
      Config(
        'cache_$userId',
        stalePeriod: const Duration(days: 7),
        maxNrOfCacheObjects: 50,
      ),
    ),
  );

  Future<void> clear(String userId) => of(userId).emptyCache();
}

class CacheStep extends SwitchStep {
  CacheStep(this.cache);
  final UserCache cache;

  @override
  String get name => 'Download cache';

  @override
  Future<void> leave(String userId) => cache.clear(userId);
}

class ImageMemoryStep extends SwitchStep {
  @override
  String get name => 'Images in memory';

  @override
  Future<void> leave(String userId) async {
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages();
  }
}
