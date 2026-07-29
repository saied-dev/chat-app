import 'dart:io' show File;

import 'package:chat_app/features/chat/models/message_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:http/http.dart' as http;

import 'local_media_store.dart';
import 'storage_service.dart';

class MediaFetchController extends ChangeNotifier {
  MediaFetchController({required this.messageId, required this.storagePath, required this.fileName, required this.type, required this.cacheManager});

  final String messageId;
  final String storagePath;
  final String fileName;
  final MessageType type;
  final BaseCacheManager cacheManager;

  File? file;
  String? url;
  Uint8List? bytes;
  double progress = 0;
  bool isLoading = false;
  Object? error;

  bool get isReady => kIsWeb ? url != null : file != null;

  Future<void> ensureLocal({bool auto = false}) async {
    if (isReady || isLoading) return;
    if (kIsWeb) {
      // Nothing to check on disk — just resolve the streaming URL.
      if (auto) await start();
      return;
    }
    final localFile = await LocalMediaStore.instance.fileFor(messageId: messageId, fileName: fileName, type: type);
    if (await localFile.exists()) {
      file = localFile;
      notifyListeners();
      return;
    }
    if (auto) await start();
  }

  Future<void> start() async {
    if (isLoading || isReady) return;
    isLoading = true;
    progress = 0;
    error = null;
    notifyListeners();
    try {
      if (kIsWeb) {
        url = await StorageService.instance.getSignedUrl(storagePath);
      } else {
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
      }
    } catch (e) {
      error = e;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<Uint8List> downloadBytes() async {
    if (bytes != null) return bytes!;
    final resolvedUrl = url ?? await StorageService.instance.getSignedUrl(storagePath);
    final response = await http.get(Uri.parse(resolvedUrl));
    if (response.statusCode >= 400) {
      throw StateError('Failed to download $fileName (${response.statusCode})');
    }
    bytes = response.bodyBytes;
    url ??= resolvedUrl;
    return bytes!;
  }
}
