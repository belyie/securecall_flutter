import 'package:flutter/material.dart';
import '../../../domain/entities/user_entity.dart';

/// User avatar widget
class UserAvatar extends StatelessWidget {
  final UserEntity user;
  final double radius;
  final VoidCallback? onTap;

  const UserAvatar({
    super.key,
    required this.user,
    this.radius = 20,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    Widget avatar;
    
    if (user.avatarUrl != null && user.avatarUrl!.isNotEmpty) {
      avatar = CircleAvatar(
        radius: radius,
        backgroundImage: NetworkImage(user.avatarUrl!),
      );
    } else {
      avatar = CircleAvatar(
        radius: radius,
        backgroundColor: theme.colorScheme.primary,
        child: Text(
          user.initials,
          style: theme.textTheme.titleMedium?.copyWith(
            color: theme.colorScheme.onPrimary,
            fontSize: radius * 0.8,
          ),
        ),
      );
    }

    if (onTap != null) {
      return GestureDetector(
        onTap: onTap,
        child: avatar,
      );
    }

    return avatar;
  }
}

/// User avatar with online status indicator
class UserAvatarWithStatus extends StatelessWidget {
  final UserEntity user;
  final double radius;
  final bool isOnline;
  final VoidCallback? onTap;

  const UserAvatarWithStatus({
    super.key,
    required this.user,
    this.radius = 20,
    this.isOnline = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final indicatorSize = radius * 0.5;

    return Stack(
      children: [
        UserAvatar(
          user: user,
          radius: radius,
          onTap: onTap,
        ),
        if (isOnline)
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: indicatorSize,
              height: indicatorSize,
              decoration: BoxDecoration(
                color: Colors.green,
                shape: BoxShape.circle,
                border: Border.all(
                  color: Theme.of(context).colorScheme.surface,
                  width: 2,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
