import 'package:flutter/material.dart';
import '../../../core/localization/app_strings.dart';
import '../../../domain/entities/user_entity.dart';
import '../common/user_avatar.dart';

/// Home screen app bar widget
class HomeAppBar extends StatelessWidget implements PreferredSizeWidget {
  final UserEntity? user;
  final VoidCallback onProfileTap;
  final VoidCallback onSettingsTap;
  final VoidCallback onLogoutTap;

  const HomeAppBar({
    super.key,
    required this.user,
    required this.onProfileTap,
    required this.onSettingsTap,
    required this.onLogoutTap,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AppBar(
      title: Text(
        AppStrings.appName,
        style: theme.appBarTheme.titleTextStyle,
      ),
      actions: [
        _UserMenuButton(
          user: user,
          onProfileTap: onProfileTap,
          onSettingsTap: onSettingsTap,
          onLogoutTap: onLogoutTap,
        ),
        const SizedBox(width: 8),
      ],
    );
  }
}

class _UserMenuButton extends StatelessWidget {
  final UserEntity? user;
  final VoidCallback onProfileTap;
  final VoidCallback onSettingsTap;
  final VoidCallback onLogoutTap;

  const _UserMenuButton({
    required this.user,
    required this.onProfileTap,
    required this.onSettingsTap,
    required this.onLogoutTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return PopupMenuButton<String>(
      offset: const Offset(0, 45),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: user != null
            ? UserAvatar(user: user!, radius: 18)
            : CircleAvatar(
                radius: 18,
                backgroundColor: theme.colorScheme.primary,
                child: Icon(
                  Icons.person,
                  color: theme.colorScheme.onPrimary,
                  size: 20,
                ),
              ),
      ),
      itemBuilder: (context) => [
        _buildMenuItem(
          value: 'profile',
          icon: Icons.person_outline,
          label: AppStrings.profile,
          context: context,
        ),
        _buildMenuItem(
          value: 'settings',
          icon: Icons.settings_outlined,
          label: AppStrings.settings,
          context: context,
        ),
        const PopupMenuDivider(),
        _buildMenuItem(
          value: 'logout',
          icon: Icons.logout,
          label: AppStrings.logout,
          context: context,
          isDestructive: true,
        ),
      ],
      onSelected: (value) {
        switch (value) {
          case 'profile':
            onProfileTap();
            break;
          case 'settings':
            onSettingsTap();
            break;
          case 'logout':
            onLogoutTap();
            break;
        }
      },
    );
  }

  PopupMenuItem<String> _buildMenuItem({
    required String value,
    required IconData icon,
    required String label,
    required BuildContext context,
    bool isDestructive = false,
  }) {
    final theme = Theme.of(context);
    final color = isDestructive ? Colors.red : null;

    return PopupMenuItem(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 12),
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}
