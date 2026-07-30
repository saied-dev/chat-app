import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:chat_app/core/services/media_cache_manager.dart';
import 'package:chat_app/core/services/media_fetch_controller.dart';
import 'package:chat_app/core/widgets/media_progress_ring.dart';
import 'package:chat_app/features/chat/models/message_model.dart';
import 'package:chat_app/features/chat/ui/media_viewer_page.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../message_meta_row.dart';
import 'chat_bubble_container.dart';

const double _kMaxBubbleWidth = 260;

class ImageMessageBubble extends StatefulWidget {
  const ImageMessageBubble({required this.message, required this.isRead, super.key, this.onRetry, this.uploadProgress, this.onCancel});

  final Message message;
  final bool isRead;
  final VoidCallback? onRetry;
  final double? uploadProgress;
  final VoidCallback? onCancel;

  @override
  State<ImageMessageBubble> createState() => _ImageMessageBubbleState();
}

class _ImageMessageBubbleState extends State<ImageMessageBubble> {
  MediaFetchController? _controller;

  bool get _hasLocalOriginal => widget.message.localFilePath != null;

  @override
  void initState() {
    super.initState();
    _maybeCreateController();
  }

  @override
  void didUpdateWidget(covariant ImageMessageBubble oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.message.mediaPath != widget.message.mediaPath) {
      _controller?.removeListener(_onControllerUpdate);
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
      fileName: widget.message.fileName ?? 'photo.jpg',
      type: MessageType.image,
      cacheManager: ChatImageCacheManager(),
    )..addListener(_onControllerUpdate);
    _controller!.ensureLocal(auto: true);
  }

  void _onControllerUpdate() => setState(() {});

  @override
  void dispose() {
    _controller?.removeListener(_onControllerUpdate);
    super.dispose();
  }

  double get _aspectRatio => widget.message.aspectRatio ?? (4 / 3);

  File? get _displayFile {
    if (kIsWeb) return null;
    if (_hasLocalOriginal) return File(widget.message.localFilePath!);
    return _controller?.file;
  }

  String? get _displayUrl => kIsWeb ? _controller?.url : null;

  @override
  Widget build(BuildContext context) {
    final message = widget.message;
    final file = _displayFile;
    final url = _displayUrl;
    final hasMedia = file != null || url != null;
    final hasCaption = message.content != null && message.content!.trim().isNotEmpty;

    final Widget imageArea = AspectRatio(
      aspectRatio: _aspectRatio.clamp(0.6, 1.8),
      child: file != null
          ? Image.file(file, fit: BoxFit.cover, width: double.infinity, height: double.infinity)
          : url != null
          ? CachedNetworkImage(imageUrl: url, fit: BoxFit.cover, width: double.infinity, height: double.infinity)
          : Container(color: Colors.black12),
    );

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

    return ChatBubbleContainer(
      isMine: message.isMine,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: _kMaxBubbleWidth,
            child: Stack(
              alignment: Alignment.center,
              fit: StackFit.passthrough,
              children: [
                GestureDetector(
                  onTap: hasMedia
                      ? () => Navigator.of(context).push(MediaViewerPage.route(imageFile: file, imageUrl: url, heroTag: message.id))
                      : null,
                  child: Hero(tag: message.id, child: imageArea),
                ),
                if (phase != MediaTransferPhase.ready)
                  MediaProgressRing(
                    phase: phase,
                    progress: progress,
                    onTap: phase == MediaTransferPhase.notDownloaded ? () => _controller?.start() : widget.onCancel?.call,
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
