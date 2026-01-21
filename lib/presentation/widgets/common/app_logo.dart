import 'package:flutter/material.dart';
import '../../../core/localization/app_strings.dart';

/// App logo with title widget
class AppLogo extends StatelessWidget {
  final double iconSize;
  final bool showTitle;
  final bool showTagline;

  const AppLogo({
    super.key,
    this.iconSize = 80,
    this.showTitle = true,
    this.showTagline = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.videocam_rounded,
          size: iconSize,
          color: theme.colorScheme.primary,
        ),
        if (showTitle) ...[
          const SizedBox(height: 24),
          Text(
            AppStrings.appName,
            style: theme.textTheme.headlineLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
        ],
        if (showTagline) ...[
          const SizedBox(height: 8),
          Text(
            AppStrings.appTagline,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }
}
