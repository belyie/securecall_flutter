import 'package:flutter/material.dart';
import '../../../core/localization/app_strings.dart';
import '../common/empty_state.dart';

/// Calls tab content widget
class CallsTabContent extends StatelessWidget {
  const CallsTabContent({super.key});

  @override
  Widget build(BuildContext context) {
    // TODO: Replace with actual calls list from BLoC
    return const EmptyState(
      icon: Icons.phone_outlined,
      title: AppStrings.noCallsTitle,
      subtitle: AppStrings.noCallsSubtitle,
    );
  }
}
