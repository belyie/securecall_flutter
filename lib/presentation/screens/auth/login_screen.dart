import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/localization/app_strings.dart';
import '../../blocs/auth/auth_bloc.dart';
import '../../blocs/auth/auth_state.dart';
import '../../widgets/auth/auth_header.dart';
import '../../widgets/auth/auth_switch_link.dart';
import '../../widgets/common/error_snackbar.dart';
import '../../widgets/common/security_info_card.dart';
import 'widgets/login_form.dart';

/// Login screen - uses Stateless approach with BLoC
class LoginScreen extends StatelessWidget {
  final VoidCallback onRegisterTap;

  const LoginScreen({
    super.key,
    required this.onRegisterTap,
  });

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listener: _handleAuthStateChange,
      child: GestureDetector(
        onTap: () {
          // Unfocus when tapping outside input fields
          FocusScope.of(context).unfocus();
        },
        child: Scaffold(
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 48),
                  const AuthHeader(),
                  const SizedBox(height: 48),
                  const LoginFormWidget(),
                  const SizedBox(height: 24),
                  const SecurityInfoCard(),
                  const SizedBox(height: 16),
                  AuthSwitchLink(
                    text: AppStrings.noAccount,
                    linkText: AppStrings.register,
                    onTap: onRegisterTap,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _handleAuthStateChange(BuildContext context, AuthState state) {
    if (state.status == AuthStatus.error && state.errorMessage != null) {
      // Show formatted error message
      AppSnackBar.showError(context, state.errorMessage!);
    }
  }
}
