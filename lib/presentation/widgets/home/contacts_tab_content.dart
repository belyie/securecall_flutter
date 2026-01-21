import 'package:flutter/material.dart';
import '../../../core/localization/app_strings.dart';
import '../common/empty_state.dart';

/// Contacts tab content widget
class ContactsTabContent extends StatelessWidget {
  final VoidCallback? onAddContact;

  const ContactsTabContent({
    super.key,
    this.onAddContact,
  });

  @override
  Widget build(BuildContext context) {
    // TODO: Replace with actual contacts list from BLoC
    return EmptyState(
      icon: Icons.people_outline,
      title: AppStrings.noContactsTitle,
      subtitle: AppStrings.noContactsSubtitle,
      action: onAddContact != null
          ? FilledButton.icon(
              onPressed: onAddContact,
              icon: const Icon(Icons.person_add),
              label: const Text(AppStrings.addContact),
            )
          : null,
    );
  }
}
