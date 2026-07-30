import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:chat_app/core/services/media_cache_manager.dart';
import 'package:chat_app/core/services/media_fetch_controller.dart';
import 'package:chat_app/core/utils/file_utils.dart';
import 'package:chat_app/core/widgets/media_progress_ring.dart';
import 'package:chat_app/features/chat/models/message_model.dart';
import 'package:chat_app/features/chat/ui/media_viewer_page.dart';
import 'package:chat_app/features/chat/ui/widgets/message_meta_row.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'chat_bubble_container.dart';

const double _kMaxBubbleWidth = 260;

class VideoMessageBubble extends StatefulWidget {
  const VideoMessageBubble({required this.message, required this.isRead, super.key, this.onRetry, this.onCancel, this.uploadProgress});

  final Message message;
  final bool isRead;
  final VoidCallback? onRetry;
  final double? uploadProgress;
  final VoidCallback? onCancel;

  @override
  State<VideoMessageBubble> createState() => _VideoMessageBubbleState();
}

class _VideoMessageBubbleState extends State<VideoMessageBubble> {
  MediaFetchController? _thumbController;
  MediaFetchController? _videoController;

  bool get _hasLocalOriginal => widget.message.localFilePath != null;

  @override
  void initState() {
    super.initState();
    _maybeCreateThumbController();
    _maybeCreateVideoController();
  }

  @override
  void didUpdateWidget(covariant VideoMessageBubble oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.message.mediaThumbnailPath != widget.message.mediaThumbnailPath) {
      _thumbController?.removeListener(_onUpdate);
      _thumbController?.dispose();
      _thumbController = null;
      _maybeCreateThumbController();
    }
    if (oldWidget.message.mediaPath != widget.message.mediaPath) {
      _videoController?.removeListener(_onUpdate);
      _videoController?.dispose();
      _videoController = null;
      _maybeCreateVideoController();
    }
  }

  void _maybeCreateThumbController() {
    final message = widget.message;
    if (_thumbController != null || _hasLocalOriginal || message.mediaThumbnailPath == null) return;
    _thumbController = MediaFetchController(
      messageId: message.id,
      storagePath: message.mediaThumbnailPath!,
      fileName: 'thumb_${message.fileName ?? 'video.jpg'}.jpg',
      type: MessageType.video,
      cacheManager: ChatImageCacheManager(),
    )..addListener(_onUpdate);
    _thumbController!.ensureLocal(auto: true);
  }

  void _maybeCreateVideoController() {
    final message = widget.message;
    if (_videoController != null || _hasLocalOriginal || message.mediaPath == null) return;
    _videoController = MediaFetchController(
      messageId: message.id,
      storagePath: message.mediaPath!,
      fileName: message.fileName ?? 'video.mp4',
      type: MessageType.video,
      cacheManager: ChatVideoCacheManager(),
    )..addListener(_onUpdate);
    _videoController!.ensureLocal();
  }

  void _onUpdate() => setState(() {});

  @override
  void dispose() {
    _thumbController?.removeListener(_onUpdate);
    _videoController?.removeListener(_onUpdate);
    super.dispose();
  }

  File? get _posterFile {
    if (kIsWeb) return null;
    if (_hasLocalOriginal && widget.message.localThumbnailPath != null) {
      return File(widget.message.localThumbnailPath!);
    }
    return _thumbController?.file;
  }

  String? get _posterUrl => kIsWeb ? _thumbController?.url : null;

  File? get _videoFile {
    if (kIsWeb) return null;
    if (_hasLocalOriginal) return File(widget.message.localFilePath!);
    return _videoController?.file;
  }

  String? get _videoUrl => kIsWeb ? _videoController?.url : null;

  void _onTap() {
    final message = widget.message;
    if (_hasLocalOriginal && message.sendStatus == MessageSendStatus.uploading) return;

    if (kIsWeb) {
      final url = _videoUrl;
      if (url != null) {
        Navigator.of(context).push(MediaViewerPage.route(videoUrl: url, heroTag: message.id));
        return;
      }
      _videoController?.start();
      return;
    }

    final ready = _videoFile;
    if (ready != null) {
      Navigator.of(context).push(MediaViewerPage.route(videoFile: ready, heroTag: message.id));
      return;
    }
    _videoController?.start();
  }

  @override
  Widget build(BuildContext context) {
    final message = widget.message;
    final poster = _posterFile;
    final posterUrl = _posterUrl;
    final hasCaption = message.content != null && message.content!.trim().isNotEmpty;

    MediaTransferPhase phase;
    double progress;
    IconData? doneIcon = Icons.play_arrow_rounded;
    if (_hasLocalOriginal) {
      if (message.sendStatus == MessageSendStatus.uploading) {
        phase = MediaTransferPhase.transferring;
        progress = widget.uploadProgress ?? 0;
        doneIcon = null;
      } else {
        phase = MediaTransferPhase.ready;
        progress = 1;
      }
    } else if (_videoController?.isReady ?? false) {
      phase = MediaTransferPhase.ready;
      progress = 1;
    } else if (_videoController?.isLoading ?? false) {
      phase = MediaTransferPhase.transferring;
      progress = _videoController?.progress ?? 0;
    } else {
      phase = MediaTransferPhase.notDownloaded;
      progress = 0;
    }

    return ChatBubbleContainer(
      isMine: message.isMine,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: _kMaxBubbleWidth,
            child: GestureDetector(
              onTap: _onTap,
              child: Hero(
                tag: message.id,
                child: AspectRatio(
                  aspectRatio: (message.aspectRatio ?? (16 / 9)).clamp(0.6, 1.8),
                  child: Stack(
                    alignment: Alignment.center,
                    fit: StackFit.expand,
                    children: [
                      if (poster != null)
                        Image.file(poster, fit: BoxFit.cover)
                      else if (posterUrl != null)
                        CachedNetworkImage(imageUrl: posterUrl, fit: BoxFit.cover)
                      else
                        Container(color: Colors.black87),
                      MediaProgressRing(phase: phase, progress: progress, size: 52, doneIcon: doneIcon),
                      if (message.durationSeconds != null)
                        Positioned(
                          left: 8,
                          bottom: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(6)),
                            child: Text(
                              FileUtils.formatDuration(message.durationSeconds),
                              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                      if (!hasCaption)
                        Positioned(
                          right: 8,
                          bottom: 6,
                          child: MessageMetaRow(
                            time: message.createdAt,
                            isMine: message.isMine,
                            sendStatus: message.sendStatus,
                            isRead: widget.isRead,
                            onRetry: widget.onRetry,
                            light: true,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (hasCaption)
            SizedBox(
              width: _kMaxBubbleWidth,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(message.content!, style: TextStyle(color: message.isMine ? Colors.white : null, fontSize: 15, height: 1.3)),
                    const SizedBox(height: 4),
                    MessageMetaRow(
                      time: message.createdAt,
                      isMine: message.isMine,
                      sendStatus: message.sendStatus,
                      isRead: widget.isRead,
                      onRetry: widget.onRetry,
                      light: message.isMine,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
