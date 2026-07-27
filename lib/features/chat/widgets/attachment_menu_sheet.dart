import 'package:chat_app/core/services/media_picker_service.dart';
import 'package:chat_app/features/chat/models/message_model.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';


class AttachResult {
  AttachResult({required this.media, required this.type});
  final PickedMedia media;
  final MessageType type;
}


class AttachmentMenuSheet extends StatelessWidget {
  const AttachmentMenuSheet({super.key});

  static Future<AttachResult?> show(BuildContext context) {
    return showModalBottomSheet<AttachResult?>(context: context, builder: (_) => const AttachmentMenuSheet());
  }

  Future<void> _handle(BuildContext context, Future<PickedMedia?> Function() picker, MessageType type) async {
    try {
      final media = await picker();
      if (context.mounted) Navigator.of(context).pop(media != null ? AttachResult(media: media, type: type) : null);
    } catch (e) {
      debugPrint('picking media error is: $e');
      if (context.mounted) Navigator.of(context).pop();
    }
  }

  Future<void> _handleDocument(BuildContext context) async {
    try {
      final files = await MediaPickerService.instance.pickFiles();
      if (!context.mounted) return;
      if (files.isEmpty) {
        Navigator.of(context).pop();
        return;
      }
      final picked = files.first;
      final mime = picked.mimeType ?? '';
      MessageType type;
      if (mime.startsWith('image/')) {
        type = MessageType.image;
      } else if (mime.startsWith('video/')) {
        type = MessageType.video;
      } else if (mime.startsWith('audio/')) {
        type = MessageType.audio;
      } else {
        type = MessageType.file;
      }
      Navigator.of(context).pop(AttachResult(media: picked, type: type));
    } catch (e) {
      debugPrint('picking file error is: $e');

      if (context.mounted) Navigator.of(context).pop();
    }
  }

  Future<void> _showPhotoVideoChoice(BuildContext context) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) {
        return SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.photo_rounded),
                title: const Text('Photo'),
                onTap: () => Navigator.of(sheetContext).pop('photo'),
              ),
              ListTile(
                leading: const Icon(Icons.videocam_rounded),
                title: const Text('Video'),
                onTap: () => Navigator.of(sheetContext).pop('video'),
              ),
            ],
          ),
        );
      },
    );
    if (!context.mounted) return;
    if (choice == 'photo') {
      await _handle(context, () => MediaPickerService.instance.pickImage(source: ImageSource.gallery), MessageType.image);
    } else if (choice == 'video') {
      await _handle(context, () => MediaPickerService.instance.pickVideo(source: ImageSource.gallery), MessageType.video);
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 22, 16, 24),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _Tile(
              icon: Icons.photo_camera_rounded,
              label: 'Camera',
              color: const Color(0xFFE8618C),
              onTap: () => _handle(context, () => MediaPickerService.instance.pickImage(source: ImageSource.camera), MessageType.image),
            ),
            _Tile(
              icon: Icons.collections_rounded,
              label: 'Photo/Video',
              color: const Color(0xFF8B6BE0),
              onTap: () => _showPhotoVideoChoice(context),
            ),
            _Tile(
              icon: Icons.insert_drive_file_rounded,
              label: 'Document',
              color: const Color(0xFF5AA7E8),
              onTap: () => _handleDocument(context),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.label, required this.color, required this.onTap});

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(30),
          onTap: onTap,
          child: Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: Icon(icon, color: Colors.white, size: 26),
          ),
        ),
        const SizedBox(height: 8),
        Text(label, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}
