import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../domain/entities/user_entity.dart';
import '../../blocs/auth/auth_bloc.dart';
import '../../blocs/auth/auth_event.dart';
import '../../blocs/auth/auth_state.dart';
import '../common/user_avatar.dart';

/// Profile dialog showing user information
class ProfileDialog extends StatelessWidget {
  final UserEntity initialUser;

  const ProfileDialog({
    super.key,
    required this.initialUser,
  });

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) {
        // Close dialog if user becomes unauthenticated
        if (!state.isAuthenticated) {
          Navigator.of(context).pop();
        }
      },
      child: BlocBuilder<AuthBloc, AuthState>(
        builder: (context, state) {
          // Use updated user from state if available, otherwise use initial
          final user = state.user ?? initialUser;

          return Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.9,
                maxHeight: MediaQuery.of(context).size.height * 0.7,
              ),
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Header with avatar and name
                  _ProfileHeader(user: user),
                  const SizedBox(height: 24),
                  
                  // User information
                  _ProfileInfo(user: user),
                  const SizedBox(height: 24),
                  
                  // Action buttons
                  _ProfileActions(
                    onRefresh: () {
                      context.read<AuthBloc>().add(const AuthRefreshRequested());
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// Show profile dialog
  static void show(BuildContext context, UserEntity user) {
    showDialog(
      context: context,
      builder: (dialogContext) => ProfileDialog(initialUser: user),
    );
  }
}

/// Profile header with avatar and name
class _ProfileHeader extends StatelessWidget {
  final UserEntity user;

  const _ProfileHeader({
    required this.user,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      children: [
        UserAvatar(
          user: user,
          radius: 50,
        ),
        const SizedBox(height: 16),
        Text(
          user.name,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        Text(
          '@${user.username}',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

/// Profile information section
class _ProfileInfo extends StatelessWidget {
  final UserEntity user;

  const _ProfileInfo({
    required this.user,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withOpacity(0.3),
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _InfoRow(
            icon: Icons.person_outline,
            label: 'ID пользователя',
            value: user.id,
          ),
          const SizedBox(height: 12),
          _InfoRow(
            icon: Icons.calendar_today_outlined,
            label: 'Дата регистрации',
            value: _formatDate(user.createdAt),
          ),
          if (user.photoUrl != null && user.photoUrl!.isNotEmpty) ...[
            const SizedBox(height: 12),
            const _InfoRow(
              icon: Icons.image_outlined,
              label: 'Фото профиля',
              value: 'Загружено',
              showValue: false,
            ),
          ],
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    final months = [
      'января',
      'февраля',
      'марта',
      'апреля',
      'мая',
      'июня',
      'июля',
      'августа',
      'сентября',
      'октября',
      'ноября',
      'декабря',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }
}

/// Information row widget
class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool showValue;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.showValue = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        Icon(
          icon,
          size: 20,
          color: theme.colorScheme.primary,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (showValue) ...[
                const SizedBox(height: 2),
                Text(
                  value,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Profile action buttons
class _ProfileActions extends StatelessWidget {
  final VoidCallback onRefresh;

  const _ProfileActions({
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, state) {
        final isLoading = state.status == AuthStatus.loading;

        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            TextButton.icon(
              onPressed: isLoading ? null : onRefresh,
              icon: isLoading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh),
              label: const Text('Обновить'),
            ),
            TextButton.icon(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close),
              label: const Text('Закрыть'),
            ),
          ],
        );
      },
    );
  }
}
