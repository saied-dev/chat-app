import 'package:flutter/material.dart';

enum MediaTransferPhase {
  notDownloaded,

  transferring,

  ready,
}

class MediaProgressRing extends StatelessWidget {
  const MediaProgressRing({
    required this.phase, required this.progress, super.key,
    this.onTap,
    this.size = 46,
    this.doneIcon,
    this.dimBackground = true,
  });

  final MediaTransferPhase phase;

  final double progress;

  final VoidCallback? onTap;
  final double size;

  final IconData? doneIcon;

  final bool dimBackground;

  @override
  Widget build(BuildContext context) {
    if (phase == MediaTransferPhase.ready && doneIcon == null) {
      return const SizedBox.shrink();
    }

    IconData icon;
    switch (phase) {
      case MediaTransferPhase.notDownloaded:
        icon = Icons.arrow_downward_rounded;
      case MediaTransferPhase.transferring:
        icon = Icons.close_rounded;
      case MediaTransferPhase.ready:
        icon = doneIcon!;
    }

    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (dimBackground)
              Container(
                decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.38), shape: BoxShape.circle),
              ),
            if (phase == MediaTransferPhase.transferring)
              SizedBox(
                width: size - 6,
                height: size - 6,
                child: CircularProgressIndicator(
                  value: progress > 0 ? progress : null,
                  strokeWidth: 2.4,
                  color: Colors.white,
                  backgroundColor: Colors.white24,
                ),
              ),
            Icon(icon, color: Colors.white, size: size * 0.42),
          ],
        ),
      ),
    );
  }
}
