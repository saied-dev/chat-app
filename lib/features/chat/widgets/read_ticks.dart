import 'package:chat_app/core/theme/app_colors.dart';
import 'package:flutter/material.dart';


class ReadTicks extends StatelessWidget {
  const ReadTicks({required this.isRead, super.key, this.color});

  final bool isRead;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tickColor = color ?? (isRead ? AppColors.tickRead : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.55));
    return Icon(isRead ? Icons.done_all_rounded : Icons.done_rounded, size: 15, color: tickColor);
  }
}
