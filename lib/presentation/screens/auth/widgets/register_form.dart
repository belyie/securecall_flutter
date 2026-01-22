import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../blocs/auth/auth_bloc.dart';
import '../../../blocs/auth/auth_event.dart';
import '../../../blocs/auth/auth_state.dart';
import '../../../widgets/common/app_text_field.dart';
import '../../../widgets/common/loading_button.dart';

/// Register form widget with controllers and validation
class RegisterFormWidget extends StatefulWidget {
  const RegisterFormWidget({super.key});

  @override
  State<RegisterFormWidget> createState() => _RegisterFormWidgetState();
}

class _RegisterFormWidgetState extends State<RegisterFormWidget> {
  final _formKey = GlobalKey<FormState>();
  final _displayNameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  @override
  void dispose() {
    _displayNameController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _onSubmit() {
    if (_formKey.currentState?.validate() ?? false) {
      context.read<AuthBloc>().add(
            AuthRegisterRequested(
              displayName: _displayNameController.text.trim(),
              username: _usernameController.text.trim(),
              password: _passwordController.text,
            ),
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            controller: _displayNameController,
            labelText: AppStrings.displayName,
            hintText: AppStrings.displayNameHint,
            prefixIcon: const Icon(Icons.badge_outlined),
            textInputAction: TextInputAction.next,
            validator: _validateDisplayName,
          ),
          const SizedBox(height: 16),
          AppTextField(
            controller: _usernameController,
            labelText: AppStrings.username,
            hintText: AppStrings.usernameHint,
            prefixIcon: const Icon(Icons.person_outline),
            textInputAction: TextInputAction.next,
            validator: _validateUsername,
          ),
          const SizedBox(height: 16),
          AppTextField(
            controller: _passwordController,
            labelText: AppStrings.password,
            hintText: AppStrings.createPasswordHint,
            helperText: 'Password must be at least 8 characters',
            prefixIcon: const Icon(Icons.lock_outline),
            obscureText: true,
            textInputAction: TextInputAction.next,
            validator: _validatePassword,
          ),
          const SizedBox(height: 16),
          AppTextField(
            controller: _confirmPasswordController,
            labelText: AppStrings.confirmPassword,
            hintText: AppStrings.confirmPasswordHint,
            prefixIcon: const Icon(Icons.lock_outline),
            obscureText: true,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _onSubmit(),
            validator: _validateConfirmPassword,
          ),
          const SizedBox(height: 24),
          _RegisterButton(onPressed: _onSubmit),
        ],
      ),
    );
  }

  String? _validateDisplayName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return AppStrings.displayNameRequired;
    }
    if (value.trim().length < 2) {
      return AppStrings.displayNameTooShort;
    }
    return null;
  }

  String? _validateUsername(String? value) {
    if (value == null || value.trim().isEmpty) {
      return AppStrings.usernameRequired;
    }
    if (value.trim().length < 3) {
      return AppStrings.usernameTooShort;
    }
    if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(value.trim())) {
      return AppStrings.usernameInvalid;
    }
    return null;
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return AppStrings.passwordRequired;
    }
    if (value.length < 8) {
      return AppStrings.passwordTooShort;
    }
    return null;
  }

  String? _validateConfirmPassword(String? value) {
    if (value == null || value.isEmpty) {
      return AppStrings.confirmPasswordRequired;
    }
    if (value != _passwordController.text) {
      return AppStrings.passwordsDoNotMatch;
    }
    return null;
  }
}

/// Register button with loading state from BLoC
class _RegisterButton extends StatelessWidget {
  final VoidCallback onPressed;

  const _RegisterButton({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return BlocSelector<AuthBloc, AuthState, bool>(
      selector: (state) => state.status == AuthStatus.loading,
      builder: (context, isLoading) {
        return LoadingButton(
          onPressed: onPressed,
          isLoading: isLoading,
          text: AppStrings.register,
        );
      },
    );
  }
}
