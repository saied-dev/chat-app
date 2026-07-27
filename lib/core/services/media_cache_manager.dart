import 'package:flutter_cache_manager/flutter_cache_manager.dart';


class ChatImageCacheManager extends CacheManager {
  factory ChatImageCacheManager() => _instance;

  ChatImageCacheManager._()
    : super(
        Config(
          key,
          stalePeriod: const Duration(days: 30),
          maxNrOfCacheObjects: 500,
        ),
      );
  static const key = 'chatImageCache';

  static final ChatImageCacheManager _instance = ChatImageCacheManager._();
}

class ChatVideoCacheManager extends CacheManager {
  factory ChatVideoCacheManager() => _instance;

  ChatVideoCacheManager._()
    : super(
        Config(
          key,
          stalePeriod: const Duration(days: 7),
          maxNrOfCacheObjects: 60,
        ),
      );
  static const key = 'chatVideoCache';

  static final ChatVideoCacheManager _instance = ChatVideoCacheManager._();
}


class ChatVoiceCacheManager extends CacheManager {
  factory ChatVoiceCacheManager() => _instance;

  ChatVoiceCacheManager._()
    : super(
        Config(
          key,
          stalePeriod: const Duration(days: 30),
          maxNrOfCacheObjects: 300,
        ),
      );
  static const key = 'chatVoiceCache';

  static final ChatVoiceCacheManager _instance = ChatVoiceCacheManager._();
}


class ChatFileCacheManager extends CacheManager {
  factory ChatFileCacheManager() => _instance;

  ChatFileCacheManager._()
    : super(
        Config(
          key,
          stalePeriod: const Duration(days: 30),
          maxNrOfCacheObjects: 200,
        ),
      );
  static const key = 'chatFileCache';

  static final ChatFileCacheManager _instance = ChatFileCacheManager._();
}


Future<void> clearAllMediaCaches() async {
  await ChatImageCacheManager().emptyCache();
  await ChatVideoCacheManager().emptyCache();
  await ChatVoiceCacheManager().emptyCache();
  await ChatFileCacheManager().emptyCache();
}
