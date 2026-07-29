import 'dart:developer' as dev;
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';
import 'package:mime/mime.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';
import 'package:video_thumbnail/video_thumbnail.dart' as video_thump;

class PickedMedia {
  PickedMedia({
    this.file,
    this.bytes,
    required this.fileName,
    required this.fileSize,
    this.mimeType,
    this.width,
    this.height,
    this.durationSeconds,
    this.thumbnailFile,
  }) : assert(file != null || bytes != null, 'PickedMedia needs either a file or bytes');

  final File? file;

  final Uint8List? bytes;
  final String fileName;
  final int fileSize;
  final String? mimeType;
  final int? width;
  final int? height;
  final int? durationSeconds;
  final File? thumbnailFile;
}

class MediaPickerService {
  MediaPickerService._();
  static final MediaPickerService instance = MediaPickerService._();

  final ImagePicker _imagePicker = ImagePicker();

  Future<PickedMedia?> pickImage({required ImageSource source}) async {
    final xfile = await _imagePicker.pickImage(source: source, maxWidth: 2048, maxHeight: 2048, imageQuality: 88);
    if (xfile == null) return null;
    final bytes = await xfile.readAsBytes();

    int? width;
    int? height;
    try {
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      width = frame.image.width;
      height = frame.image.height;
      frame.image.dispose();
    } catch (e) {
      dev.log(name: 'MediaPickerServices.pickImage', 'picking image error is: $e');
    }

    return PickedMedia(
      file: kIsWeb ? null : File(xfile.path),
      bytes: kIsWeb ? bytes : null,
      fileName: xfile.name,
      fileSize: bytes.length,
      mimeType: lookupMimeType(xfile.name, headerBytes: bytes) ?? 'image/jpeg',
      width: width,
      height: height,
    );
  }

  Future<PickedMedia?> pickVideo({required ImageSource source}) async {
    final xfile = await _imagePicker.pickVideo(source: source, maxDuration: const Duration(minutes: 10));
    if (xfile == null) return null;

    final fileSize = await xfile.length();

    int? width;
    int? height;
    int? durationSeconds;
    try {
      final controller = kIsWeb ? VideoPlayerController.networkUrl(Uri.parse(xfile.path)) : VideoPlayerController.file(File(xfile.path));
      await controller.initialize();
      width = controller.value.size.width.round();
      height = controller.value.size.height.round();
      durationSeconds = controller.value.duration.inSeconds;
      await controller.dispose();
    } catch (e) {
      dev.log(name: 'MediaPickerServices.pickVideo', 'picking video error is: $e');
    }

    File? thumbnailFile;
    if (!kIsWeb) {
      try {
        final tempDir = await getTemporaryDirectory();
        final thumbPath = await video_thump.VideoThumbnail.thumbnailFile(
          video: xfile.path,
          thumbnailPath: tempDir.path,
          imageFormat: video_thump.ImageFormat.JPEG,
          maxWidth: 480,
          quality: 70,
        );
        if (thumbPath != null) thumbnailFile = File(thumbPath);
      } catch (e) {
        dev.log(name: 'MediaPickerServices.pickVideo', 'video thumbnail error is: $e');
      }
    }

    return PickedMedia(
      file: kIsWeb ? null : File(xfile.path),
      bytes: kIsWeb ? await xfile.readAsBytes() : null,
      fileName: xfile.name,
      fileSize: fileSize,
      mimeType: lookupMimeType(xfile.name) ?? 'video/mp4',
      width: width,
      height: height,
      durationSeconds: durationSeconds,
      thumbnailFile: thumbnailFile,
    );
  }

  Future<List<PickedMedia>> pickFiles({bool allowMultiple = false}) async {
    final result = await FilePicker.pickFiles(allowMultiple: allowMultiple, withData: kIsWeb);
    if (result == null) return [];

    final picked = <PickedMedia>[];
    for (final platformFile in result.files) {
      if (kIsWeb) {
        final bytes = platformFile.bytes;
        if (bytes == null) continue;
        picked.add(
          PickedMedia(
            bytes: bytes,
            fileName: platformFile.name,
            fileSize: platformFile.size,
            mimeType: lookupMimeType(platformFile.name, headerBytes: bytes),
          ),
        );
      } else {
        final path = platformFile.path;
        if (path == null) continue;
        picked.add(PickedMedia(file: File(path), fileName: platformFile.name, fileSize: platformFile.size, mimeType: lookupMimeType(path)));
      }
    }
    return picked;
  }
}
