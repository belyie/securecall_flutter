import 'package:flutter/material.dart';
import '../../../core/localization/app_strings.dart';

/// Navigation tab data
class HomeTabData {
  final IconData icon;
  final IconData selectedIcon;
  final String label;

  const HomeTabData({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  static const List<HomeTabData> tabs = [
    HomeTabData(
      icon: Icons.chat_bubble_outline,
      selectedIcon: Icons.chat_bubble,
      label: AppStrings.chats,
    ),
    HomeTabData(
      icon: Icons.phone_outlined,
      selectedIcon: Icons.phone,
      label: AppStrings.calls,
    ),
    HomeTabData(
      icon: Icons.people_outline,
      selectedIcon: Icons.people,
      label: AppStrings.contacts,
    ),
  ];
}

/// Home bottom navigation widget
class HomeBottomNavigation extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onDestinationSelected;

  const HomeBottomNavigation({
    super.key,
    required this.currentIndex,
    required this.onDestinationSelected,
  });

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: currentIndex,
      onDestinationSelected: onDestinationSelected,
      destinations: HomeTabData.tabs
          .map((tab) => NavigationDestination(
                icon: Icon(tab.icon),
                selectedIcon: Icon(tab.selectedIcon),
                label: tab.label,
              ))
          .toList(),
    );
  }
}
