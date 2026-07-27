import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../services/media_cache_manager.dart';
import '../services/storage_service.dart';
import '../theme/app_colors.dart';

const _avatarPalette = [
  Color(0xFFE17076),
  Color(0xFF7BC862),
  Color(0xFFE5CA77),
  Color(0xFF65AADD),
  Color(0xFFA695E7),
  Color(0xFFEE7AAE),
  Color(0xFF6EC9CB),
];

class UserAvatar extends StatelessWidget {
  const UserAvatar({
    required this.avatarPath,
    required this.initials,
    super.key,
    this.radius = 22,
    this.showOnlineDot = false,
    this.isOnline = false,
  });

  final String? avatarPath;
  final String initials;
  final double radius;
  final bool showOnlineDot;
  final bool isOnline;

  @override
  Widget build(BuildContext context) {
    final diameter = radius * 2;
    final avatar = (avatarPath != null && avatarPath!.isNotEmpty)
        ? ClipOval(
            child: CachedNetworkImage(
              imageUrl: StorageService.instance.getAvatarPublicUrl(avatarPath!),
              cacheManager: ChatImageCacheManager(),
              width: diameter,
              height: diameter,
              fit: BoxFit.cover,
              memCacheWidth: (diameter * MediaQuery.of(context).devicePixelRatio).round(),
              fadeInDuration: const Duration(milliseconds: 150),
              placeholder: (context, url) => _fallback(diameter),
              errorWidget: (context, url, error) => _fallback(diameter),
            ),
          )
        : _fallback(diameter);

    if (!showOnlineDot) {
      return SizedBox(width: diameter, height: diameter, child: avatar);
    }

    return SizedBox(
      width: diameter,
      height: diameter,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          avatar,
          if (isOnline)
            Positioned(
              right: -1,
              bottom: -1,
              child: Container(
                width: diameter * 0.32,
                height: diameter * 0.32,
                decoration: BoxDecoration(
                  color: AppColors.online,
                  shape: BoxShape.circle,
                  border: Border.all(color: Theme.of(context).scaffoldBackgroundColor, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _fallback(double diameter) {
    final safeInitials = initials.isEmpty ? '?' : initials;
    final color = _avatarPalette[safeInitials.hashCode.abs() % _avatarPalette.length];
    return Container(
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Text(
        safeInitials,
        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: diameter * 0.38),
      ),
    );
  }
}
