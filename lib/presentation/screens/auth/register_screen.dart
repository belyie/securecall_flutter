import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/localization/app_strings.dart';
import '../../blocs/auth/auth_bloc.dart';
import '../../blocs/auth/auth_state.dart';
import '../../widgets/auth/auth_header.dart';
import '../../widgets/auth/auth_switch_link.dart';
import '../../widgets/common/error_snackbar.dart';
import '../../widgets/common/security_info_card.dart';
import 'widgets/register_form.dart';

/// Register screen - uses Stateless approach with BLoC
class RegisterScreen extends StatelessWidget {
  final VoidCallback onLoginTap;

  const RegisterScreen({
    super.key,
    required this.onLoginTap,
  });

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listener: _handleAuthStateChange,
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Scaffold(
          body: SafeArea(
            child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 32),
                const AuthHeader(),
                const SizedBox(height: 32),
                const RegisterFormWidget(),
                const SizedBox(height: 24),
                const SecurityInfoCard(),
                const SizedBox(height: 16),
                AuthSwitchLink(
                  text: AppStrings.hasAccount,
                  linkText: AppStrings.login,
                  onTap: onLoginTap,
                ),
                const SizedBox(height: 24),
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
    
    // Show success message on successful registration
    if (state.status == AuthStatus.authenticated) {
      // User is automatically navigated to home, no need for success message
    }
  }
}
