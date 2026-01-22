import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/entities/user_entity.dart';
import '../../blocs/auth/auth_bloc.dart';
import '../../blocs/auth/auth_state.dart';
import '../../widgets/home/home_content_widget.dart';

/// Home screen - main authenticated screen with bottom navigation
/// Optimized with proper widget separation
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocSelector<AuthBloc, AuthState, UserEntity?>(
      selector: (state) => state.user,
      builder: (context, user) {
        return HomeContentWidget(user: user);
      },
    );
  }
}
