import 'package:chat_app/core/theme/app_colors.dart';
import 'package:flutter/material.dart';


class ChatWallpaper extends StatelessWidget {
  const ChatWallpaper({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ColoredBox(
      color: isDark ? AppColors.darkWallpaper : AppColors.lightWallpaper,
      child: CustomPaint(
        painter: _DotGridPainter(dotColor: (isDark ? Colors.white : Colors.black).withValues(alpha: isDark ? 0.035 : 0.05)),
        child: child,
      ),
    );
  }
}

class _DotGridPainter extends CustomPainter {
  _DotGridPainter({required this.dotColor});
  final Color dotColor;

  static const _spacing = 24.0;
  static const _radius = 1.4;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = dotColor;
    for (double y = 12; y < size.height; y += _spacing) {
      for (double x = 12; x < size.width; x += _spacing) {
        canvas.drawCircle(Offset(x, y), _radius, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DotGridPainter oldDelegate) => oldDelegate.dotColor != dotColor;
}
