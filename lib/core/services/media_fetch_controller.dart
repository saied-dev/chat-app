import 'dart:io';

import 'package:chat_app/features/chat/models/message_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

import 'local_media_store.dart';
import 'storage_service.dart';


class MediaFetchController extends ChangeNotifier {
  MediaFetchController({
    required this.messageId,
    required this.storagePath,
    required this.fileName,
    required this.type,
    required this.cacheManager,
  });

  final String messageId;
  final String storagePath;
  final String fileName;
  final MessageType type;
  final BaseCacheManager cacheManager;

  File? file;
  double progress = 0;
  bool isLoading = false;
  Object? error;

  bool get isReady => file != null;


  Future<void> ensureLocal({bool auto = false}) async {
    if (file != null || isLoading) return;
    final localFile = await LocalMediaStore.instance.fileFor(messageId: messageId, fileName: fileName, type: type);
    if (await localFile.exists()) {
      file = localFile;
      notifyListeners();
      return;
    }
    if (auto) await start();
  }

  Future<void> start() async {
    if (isLoading || file != null) return;
    isLoading = true;
    progress = 0;
    error = null;
    notifyListeners();
    try {
      final cachedFile = await StorageService.instance.fetchWithCache(
        storagePath: storagePath,
        cacheManager: cacheManager,
        onProgress: (p) {
          progress = p;
          notifyListeners();
        },
      );
      final destination = await LocalMediaStore.instance.fileFor(messageId: messageId, fileName: fileName, type: type);
      if (await destination.exists()) {
        file = destination;
      } else {
        file = await cachedFile.copy(destination.path);
      }
    } catch (e) {
      error = e;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }
}
