import 'dart:io';

import 'package:permission_handler/permission_handler.dart';

class PermissionsService {
  PermissionsService._();

  static Future<bool> ensureMicrophone() => _ensure(Permission.microphone);

  static Future<bool> ensureCamera() => _ensure(Permission.camera);

  static Future<bool> ensurePhotos() async {
    if (Platform.isAndroid) {
      final photos = await Permission.photos.status;
      if (photos.isGranted) return true;
      final storage = await Permission.storage.request();
      final granted = await Permission.photos.request();
      return granted.isGranted || storage.isGranted;
    }
    return _ensure(Permission.photos);
  }

  static Future<bool> _ensure(Permission permission) async {
    final status = await permission.status;
    if (status.isGranted || status.isLimited) return true;
    final result = await permission.request();
    return result.isGranted || result.isLimited;
  }
}
