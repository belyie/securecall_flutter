import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'core/di/injection_container.dart' as di;
import 'core/localization/app_strings.dart';
import 'core/theme/app_theme.dart';
import 'presentation/blocs/auth/auth_bloc.dart';
import 'presentation/blocs/auth/auth_event.dart';
import 'presentation/blocs/auth/auth_state.dart';
import 'presentation/screens/auth/login_screen.dart';
import 'presentation/screens/auth/register_screen.dart';
import 'presentation/screens/home/home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Load .env file
  try {
    await dotenv.load(fileName: '.env');
  } catch (e) {
    // .env file is optional, use defaults or build-time variables
    print('Warning: .env file not found, using defaults or build-time variables');
  }
  
  // Initialize dependencies
  await di.initDependencies();
  
  runApp(const SecureCallApp());
}

/// Root application widget
class SecureCallApp extends StatelessWidget {
  const SecureCallApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>(
          create: (_) {
            final authBloc = di.sl<AuthBloc>();
            // Set reference for force logout from TokenManager
            di.setAuthBlocReference(authBloc);
            // Check auth status on start
            authBloc.add(const AuthCheckRequested());
            return authBloc;
          },
        ),
        // CallBloc is provided per screen as it needs to be recreated
        // ChatBloc is provided per screen as it needs to be recreated
        // UserBloc is provided per dialog as it needs to be recreated
      ],
      child: MaterialApp(
        title: AppStrings.appName,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: ThemeMode.dark,
        debugShowCheckedModeBanner: false,
        home: const AppNavigator(),
      ),
    );
  }
}

/// Main app navigator that handles auth state
/// Uses minimal StatefulWidget only for auth screen toggle
class AppNavigator extends StatefulWidget {
  const AppNavigator({super.key});

  @override
  State<AppNavigator> createState() => _AppNavigatorState();
}

class _AppNavigatorState extends State<AppNavigator> {
  bool _showRegister = false;

  void _toggleAuthScreen() {
    setState(() {
      _showRegister = !_showRegister;
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthBloc, AuthState>(
      buildWhen: (previous, current) => 
          previous.status != current.status ||
          previous.user != current.user,
      builder: (context, state) {
        return _buildContent(state);
      },
    );
  }

  Widget _buildContent(AuthState state) {
    // Show loading while checking auth
    if (_shouldShowLoading(state)) {
      return const _LoadingScreen();
    }

    // Show home if authenticated
    if (state.isAuthenticated) {
      return const HomeScreen();
    }
    
    // Handle session expired - show login with message
    if (state.isSessionExpired) {
      // Show snackbar after build
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Session expired: ${state.errorMessage ?? "Please login again"}'),
              backgroundColor: Colors.orange,
              duration: const Duration(seconds: 4),
            ),
          );
        }
      });
    }

    // Show register or login
    if (_showRegister) {
      return RegisterScreen(onLoginTap: _toggleAuthScreen);
    }

    return LoginScreen(onRegisterTap: _toggleAuthScreen);
  }

  bool _shouldShowLoading(AuthState state) {
    return state.status == AuthStatus.initial ||
        (state.status == AuthStatus.loading && state.user == null);
  }
}

/// Loading screen widget
class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.videocam_rounded,
              size: 64,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 24),
            const CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}
