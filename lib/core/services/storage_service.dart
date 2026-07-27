import 'dart:io';
import 'dart:typed_data';
import 'package:chat_app/core/constants/app_constants.dart';
import 'package:chat_app/core/constants/constants.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _SignedUrlEntry {
  _SignedUrlEntry(this.url, this.expiresAt);

  final String url;
  final DateTime expiresAt;
}

class StorageService {
  StorageService._();

  static final StorageService instance = StorageService._();

  final Map<String, _SignedUrlEntry> _signedUrlCache = {};

  Future<String> uploadChatMedia({
    required String roomId,
    required String messageId,
    required String fileName,
    File? file,
    Uint8List? bytes,
    void Function(double progress)? onProgress,
  }) async {
    assert(file != null || bytes != null, 'uploadChatMedia needs either a file or bytes');
    onProgress?.call(0);
    final path = '$roomId/$messageId/$fileName';
    if (bytes != null) {
      await supabase.storage.from(StorageBuckets.chatMedia).uploadBinary(path, bytes, fileOptions: const FileOptions(upsert: true));
    } else {
      await supabase.storage.from(StorageBuckets.chatMedia).upload(path, file!, fileOptions: const FileOptions(upsert: true));
    }
    onProgress?.call(1);
    return path;
  }

  Future<String> getSignedUrl(String storagePath) async {
    final cached = _signedUrlCache[storagePath];
    final safetyMargin = DateTime.now().add(const Duration(minutes: 2));
    if (cached != null && cached.expiresAt.isAfter(safetyMargin)) {
      return cached.url;
    }
    final url = await supabase.storage.from(StorageBuckets.chatMedia).createSignedUrl(storagePath, AppConfig.signedUrlTtlSeconds);
    _signedUrlCache[storagePath] = _SignedUrlEntry(url, DateTime.now().add(const Duration(seconds: AppConfig.signedUrlTtlSeconds)));
    return url;
  }

  Future<File> fetchWithCache({
    required String storagePath,
    required BaseCacheManager cacheManager,
    void Function(double progress)? onProgress,
  }) async {
    final cached = await cacheManager.getFileFromCache(storagePath);
    if (cached != null) return cached.file;
    final url = await getSignedUrl(storagePath);
    File? result;
    await for (final response in cacheManager.getFileStream(url, key: storagePath, withProgress: true)) {
      if (response is DownloadProgress) {
        if (onProgress != null) onProgress(response.progress ?? 0);
      } else if (response is FileInfo) {
        result = response.file;
      }
    }
    if (result == null) {
      throw StateError('Download of $storagePath did not complete');
    }
    return result;
  }

  Future<String> uploadAvatar({
    required String userId,
    required File file,
    required String extension,
    void Function(double progress)? onProgress,
  }) async {
    onProgress?.call(0);
    final path = '$userId/${DateTime.now().millisecondsSinceEpoch}.$extension';
    await supabase.storage.from(StorageBuckets.avatars).upload(path, file, fileOptions: const FileOptions(upsert: true));
    onProgress?.call(1);
    return path;
  }

  String getAvatarPublicUrl(String path) {
    return supabase.storage.from(StorageBuckets.avatars).getPublicUrl(path);
  }

  Future<void> deleteChatMedia(List<String> paths) async {
    if (paths.isEmpty) return;
    await supabase.storage.from(StorageBuckets.chatMedia).remove(paths);
  }
}
