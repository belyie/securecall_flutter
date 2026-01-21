import 'package:flutter/material.dart';
import '../common/app_logo.dart';

/// Auth screen header widget
class AuthHeader extends StatelessWidget {
  final bool showTagline;

  const AuthHeader({
    super.key,
    this.showTagline = true,
  });

  @override
  Widget build(BuildContext context) {
    return const AppLogo(
      iconSize: 80,
      showTitle: true,
      showTagline: true,
    );
  }
}
