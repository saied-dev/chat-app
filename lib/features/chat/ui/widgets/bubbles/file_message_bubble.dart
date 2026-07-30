import 'dart:io';

import 'package:chat_app/core/services/media_cache_manager.dart';
import 'package:chat_app/core/services/media_fetch_controller.dart';
import 'package:chat_app/core/services/web_downloader/web_downloader.dart' as web_downloader;
import 'package:chat_app/core/utils/file_utils.dart';
import 'package:chat_app/core/widgets/media_progress_ring.dart';
import 'package:chat_app/features/chat/models/message_model.dart';
import 'package:chat_app/features/chat/ui/widgets/message_meta_row.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';

import 'chat_bubble_container.dart';

class FileMessageBubble extends StatefulWidget {
  const FileMessageBubble({required this.message, required this.isRead, super.key, this.onRetry, this.uploadProgress, this.onCancel});

  final Message message;
  final bool isRead;
  final VoidCallback? onRetry;
  final double? uploadProgress;
  final VoidCallback? onCancel;

  @override
  State<FileMessageBubble> createState() => _FileMessageBubbleState();
}

class _FileMessageBubbleState extends State<FileMessageBubble> {
  MediaFetchController? _controller;

  bool get _hasLocalOriginal => widget.message.localFilePath != null;

  String get _fileName => widget.message.fileName ?? 'File';

  @override
  void initState() {
    super.initState();
    _maybeCreateController();
  }

  @override
  void didUpdateWidget(covariant FileMessageBubble oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.message.mediaPath != widget.message.mediaPath) {
      _controller?.removeListener(_onUpdate);
      _controller?.dispose();
      _controller = null;
      _maybeCreateController();
    }
  }

  void _maybeCreateController() {
    if (_controller != null || _hasLocalOriginal || widget.message.mediaPath == null) return;
    _controller = MediaFetchController(
      messageId: widget.message.id,
      storagePath: widget.message.mediaPath!,
      fileName: _fileName,
      type: widget.message.type,
      cacheManager: ChatFileCacheManager(),
    )..addListener(_onUpdate);
    _controller!.ensureLocal();
  }

  void _onUpdate() => setState(() {});

  @override
  void dispose() {
    _controller?.removeListener(_onUpdate);
    super.dispose();
  }

  File? get _file {
    if (kIsWeb) return null;
    if (_hasLocalOriginal) return File(widget.message.localFilePath!);
    return _controller?.file;
  }

  Future<void> _onTapLeading(MediaTransferPhase phase) async {
    if (phase == MediaTransferPhase.notDownloaded) {
      await _controller?.start();
      if (!kIsWeb) return;
    }
    if (kIsWeb) {
      final controller = _controller;
      if (controller == null) return;
      final bytes = await controller.downloadBytes();
      web_downloader.saveBytesAsFile(bytes, _fileName);
      return;
    }
    if (phase == MediaTransferPhase.ready) {
      final file = _file;
      if (file != null) await OpenFilex.open(file.path);
    }
  }

  @override
  Widget build(BuildContext context) {
    final message = widget.message;
    final isMine = message.isMine;
    final theme = Theme.of(context);
    final accent = isMine ? Colors.white : theme.colorScheme.primary;

    MediaTransferPhase phase;
    double progress;
    if (_hasLocalOriginal) {
      if (message.sendStatus == MessageSendStatus.uploading) {
        phase = MediaTransferPhase.transferring;
        progress = widget.uploadProgress ?? 0;
      } else {
        phase = MediaTransferPhase.ready;
        progress = 1;
      }
    } else if (_controller?.isReady ?? false) {
      phase = MediaTransferPhase.ready;
      progress = 1;
    } else if (_controller?.isLoading ?? false) {
      phase = MediaTransferPhase.transferring;
      progress = _controller?.progress ?? 0;
    } else {
      phase = MediaTransferPhase.notDownloaded;
      progress = 0;
    }

    final subtitleColor = isMine ? Colors.white.withValues(alpha: 0.75) : theme.colorScheme.onSurface.withValues(alpha: 0.55);
    final subtitle = '${FileUtils.extensionOf(_fileName)} · ${FileUtils.formatBytes(message.fileSize)}';

    return ChatBubbleContainer(
      isMine: isMine,
      child: SizedBox(
        width: 232,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            GestureDetector(
              onTap: () => _onTapLeading(phase),
              child: Row(
                children: [
                  SizedBox(
                    width: 40,
                    height: 40,
                    child: phase == MediaTransferPhase.ready
                        ? Container(
                            decoration: BoxDecoration(color: accent.withValues(alpha: 0.16), shape: BoxShape.circle),
                            alignment: Alignment.center,
                            child: Icon(FileUtils.iconForFile(_fileName), color: accent, size: 20),
                          )
                        : Stack(
                            alignment: Alignment.center,
                            children: [
                              if (phase == MediaTransferPhase.transferring)
                                CircularProgressIndicator(
                                  value: progress > 0 ? progress : null,
                                  strokeWidth: 2.4,
                                  color: accent,
                                  backgroundColor: accent.withValues(alpha: 0.16),
                                ),
                              InkWell(
                                onTap: () {
                                  if (phase != MediaTransferPhase.notDownloaded) {
                                    widget.onCancel?.call();
                                  }
                                },
                                child: Icon(
                                  phase == MediaTransferPhase.notDownloaded ? Icons.arrow_downward_rounded : Icons.close_rounded,
                                  color: accent,
                                  size: 18,
                                ),
                              ),
                            ],
                          ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _fileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5, color: isMine ? Colors.white : null),
                        ),
                        const SizedBox(height: 2),
                        Text(subtitle, style: TextStyle(fontSize: 12, color: subtitleColor)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            MessageMetaRow(
              time: message.createdAt,
              isMine: isMine,
              sendStatus: message.sendStatus,
              isRead: widget.isRead,
              onRetry: widget.onRetry,
              light: isMine,
            ),
          ],
        ),
      ),
    );
  }
}
