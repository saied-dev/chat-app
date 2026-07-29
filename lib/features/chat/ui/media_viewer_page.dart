import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

class MediaViewerPage extends StatefulWidget {
  const MediaViewerPage({required this.heroTag, super.key, this.imageFile, this.imageUrl, this.videoFile, this.videoUrl});

  final File? imageFile;

  final String? imageUrl;

  final File? videoFile;
  final String? videoUrl;

  final String heroTag;

  static Route<void> route({required String heroTag, File? imageFile, String? imageUrl, File? videoFile, String? videoUrl}) {
    return MaterialPageRoute(
      builder: (_) => MediaViewerPage(heroTag: heroTag, imageFile: imageFile, imageUrl: imageUrl, videoFile: videoFile, videoUrl: videoUrl),
      fullscreenDialog: true,
    );
  }

  @override
  State<MediaViewerPage> createState() => _MediaViewerPageState();
}

class _MediaViewerPageState extends State<MediaViewerPage> {
  VideoPlayerController? _controller;

  @override
  void initState() {
    super.initState();
    final videoFile = widget.videoFile;
    final videoUrl = widget.videoUrl;
    if (kIsWeb && videoUrl != null) {
      _controller = VideoPlayerController.networkUrl(Uri.parse(videoUrl))
        ..initialize().then((_) {
          if (mounted) setState(() {});
        });
    } else if (videoFile != null) {
      _controller = VideoPlayerController.file(videoFile)
        ..initialize().then((_) {
          if (mounted) setState(() {});
        });
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final imageFile = widget.imageFile;
    final imageUrl = widget.imageUrl;
    final hasImage = imageFile != null || imageUrl != null;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      extendBodyBehindAppBar: true,
      body: Center(
        child: Hero(
          tag: widget.heroTag,
          child: hasImage
              ? InteractiveViewer(
                  maxScale: 4,
                  child: imageFile != null
                      ? Image.file(imageFile, fit: BoxFit.contain)
                      : CachedNetworkImage(imageUrl: imageUrl!, fit: BoxFit.contain),
                )
              : (_controller != null && _controller!.value.isInitialized
                    ? AspectRatio(
                        aspectRatio: _controller!.value.aspectRatio,
                        child: _VideoPlayerWithControls(controller: _controller!),
                      )
                    : const SizedBox(width: 40, height: 40, child: CircularProgressIndicator(color: Colors.white))),
        ),
      ),
    );
  }
}

class _VideoPlayerWithControls extends StatefulWidget {
  const _VideoPlayerWithControls({required this.controller});

  final VideoPlayerController controller;

  @override
  State<_VideoPlayerWithControls> createState() => _VideoPlayerWithControlsState();
}

class _VideoPlayerWithControlsState extends State<_VideoPlayerWithControls> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onTick);
    widget.controller.play();
  }

  void _onTick() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTick);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final playing = widget.controller.value.isPlaying;
    return GestureDetector(
      onTap: () => setState(() => playing ? widget.controller.pause() : widget.controller.play()),
      child: Stack(
        alignment: Alignment.center,
        children: [
          VideoPlayer(widget.controller),
          if (!playing) const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 64),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: VideoProgressIndicator(
              widget.controller,
              allowScrubbing: true,
              padding: const EdgeInsets.all(12),
              colors: const VideoProgressColors(playedColor: Colors.white, bufferedColor: Colors.white30, backgroundColor: Colors.white12),
            ),
          ),
        ],
      ),
    );
  }
}
