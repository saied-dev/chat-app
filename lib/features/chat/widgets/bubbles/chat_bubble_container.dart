import 'package:chat_app/core/theme/app_colors.dart';
import 'package:flutter/material.dart';


class ChatBubbleContainer extends StatelessWidget {
  const ChatBubbleContainer({required this.isMine, required this.child, super.key, this.padding, this.color});

  final bool isMine;
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final background =
        color ??
        (isMine
            ? (isDark ? AppColors.darkBubbleOutgoing : AppColors.lightBubbleOutgoing)
            : (isDark ? AppColors.darkBubbleIncoming : AppColors.lightBubbleIncoming));

    return ClipRRect(
      borderRadius: BorderRadius.only(
        topLeft: const Radius.circular(16),
        topRight: const Radius.circular(16),
        bottomLeft: Radius.circular(isMine ? 16 : 4),
        bottomRight: Radius.circular(isMine ? 4 : 16),
      ),
      child: Container(
        padding: padding ?? const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        color: background,
        child: child,
      ),
    );
  }
}
