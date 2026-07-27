import 'dart:io';

import 'package:chat_app/features/chat/models/message_model.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';


class LocalMediaStore {
  LocalMediaStore._();
  static final LocalMediaStore instance = LocalMediaStore._();

  Directory? _root;

  Future<Directory> get _rootDir async {
    if (_root != null) return _root!;
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(path.join(docs.path, 'chat_media'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _root = dir;
    return dir;
  }

  String _folderFor(MessageType type) {
    switch (type) {
      case MessageType.image:
        return 'images';
      case MessageType.video:
        return 'videos';
      case MessageType.voice:
        return 'voice';
      case MessageType.audio:
        return 'audio';
      case MessageType.file:
        return 'files';
      case MessageType.text:
        return 'misc';
    }
  }

  Future<File> fileFor({required String messageId, required String fileName, required MessageType type}) async {
    final root = await _rootDir;
    final dir = Directory(path.join(root.path, _folderFor(type), messageId));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return File(path.join(dir.path, fileName));
  }

  Future<File> saveOutgoing({
    required String messageId,
    required String sourcePath,
    required String fileName,
    required MessageType type,
  }) async {
    final destination = await fileFor(messageId: messageId, fileName: fileName, type: type);
    if (await destination.exists()) return destination;
    return File(sourcePath).copy(destination.path);
  }

  Future<bool> exists({required String messageId, required String fileName, required MessageType type}) async {
    final file = await fileFor(messageId: messageId, fileName: fileName, type: type);
    return file.exists();
  }

  Future<void> delete({required String messageId, required MessageType type}) async {
    final root = await _rootDir;
    final dir = Directory(path.join(root.path, _folderFor(type), messageId));
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  }

  Future<int> totalSizeBytes() async {
    final root = await _rootDir;
    if (!await root.exists()) return 0;
    var total = 0;
    await for (final entity in root.list(recursive: true, followLinks: false)) {
      if (entity is File) {
        total += await entity.length();
      }
    }
    return total;
  }

  Future<void> clearAll() async {
    final root = await _rootDir;
    if (await root.exists()) {
      await root.delete(recursive: true);
      _root = null;
    }
  }
}
