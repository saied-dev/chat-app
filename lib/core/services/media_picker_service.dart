import 'dart:developer' as dev;
import 'dart:io';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';
import 'package:mime/mime.dart';
import 'package:path/path.dart' as path;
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
    final file = File(xfile.path);
    final bytes = await file.readAsBytes();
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
      file: file,
      fileName: path.basename(xfile.path),
      fileSize: bytes.length,
      mimeType: lookupMimeType(xfile.path) ?? 'image/jpeg',
      width: width,
      height: height,
    );
  }

  Future<PickedMedia?> pickVideo({required ImageSource source}) async {
    final xfile = await _imagePicker.pickVideo(source: source, maxDuration: const Duration(minutes: 10));
    if (xfile == null) return null;
    final file = File(xfile.path);
    final fileSize = await file.length();

    int? width;
    int? height;
    int? durationSeconds;
    try {
      final controller = VideoPlayerController.file(file);
      await controller.initialize();
      width = controller.value.size.width.round();
      height = controller.value.size.height.round();
      durationSeconds = controller.value.duration.inSeconds;
      await controller.dispose();
    } catch (e) {
      dev.log(name: 'MediaPickerServices.pickVideo', 'picking video error is: $e');
    }

    File? thumbnailFile;
    try {
      final tempDir = await getTemporaryDirectory();
      final thumbPath = await video_thump.VideoThumbnail.thumbnailFile(
        video: file.path,
        thumbnailPath: tempDir.path,
        imageFormat: video_thump.ImageFormat.JPEG,
        maxWidth: 480,
        quality: 70,
      );
      if (thumbPath != null) thumbnailFile = File(thumbPath);
    } catch (e) {
      dev.log(name: 'MediaPickerServices.pickVideo', 'video thumbnail error is: $e');
    }

    return PickedMedia(
      file: file,
      fileName: path.basename(xfile.path),
      fileSize: fileSize,
      mimeType: lookupMimeType(xfile.path) ?? 'video/mp4',
      width: width,
      height: height,
      durationSeconds: durationSeconds,
      thumbnailFile: thumbnailFile,
    );
  }

  Future<List<PickedMedia>> pickFiles({bool allowMultiple = false}) async {
    final result = await FilePicker.pickFiles(allowMultiple: allowMultiple);
    if (result == null) return [];

    final picked = <PickedMedia>[];
    for (final platformFile in result.files) {
      final path = platformFile.path;
      if (path == null) continue;
      final file = File(path);
      picked.add(PickedMedia(file: file, fileName: platformFile.name, fileSize: platformFile.size, mimeType: lookupMimeType(path)));
    }
    return picked;
  }
}
