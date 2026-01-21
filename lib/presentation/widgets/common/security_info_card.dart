import 'package:flutter/material.dart';
import '../../../core/localization/app_strings.dart';

/// Security information card widget
class SecurityInfoCard extends StatelessWidget {
  final String? text;

  const SecurityInfoCard({
    super.key,
    this.text,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: primaryColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(
            Icons.shield_outlined,
            color: primaryColor,
            size: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text ?? AppStrings.securityInfo,
              style: theme.textTheme.bodySmall?.copyWith(
                color: primaryColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
