import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:firebase_core/firebase_core.dart';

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
    // Ignore error silently
  }
  
  // Initialize Firebase
  await Firebase.initializeApp();
  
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
        return _AppContent(
          state: state,
          showRegister: _showRegister,
          onToggleAuthScreen: _toggleAuthScreen,
          shouldShowLoading: _shouldShowLoading(state),
        );
      },
    );
  }

  bool _shouldShowLoading(AuthState state) {
    return state.status == AuthStatus.initial ||
        (state.status == AuthStatus.loading && state.user == null);
  }
}

/// App content widget that handles auth state
class _AppContent extends StatelessWidget {
  final AuthState state;
  final bool showRegister;
  final VoidCallback onToggleAuthScreen;
  final bool shouldShowLoading;

  const _AppContent({
    required this.state,
    required this.showRegister,
    required this.onToggleAuthScreen,
    required this.shouldShowLoading,
  });

  @override
  Widget build(BuildContext context) {
    // Show loading while checking auth
    if (shouldShowLoading) {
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
        if (context.mounted) {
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
    // Use keys to preserve form state when switching between screens or on errors
    if (showRegister) {
      return RegisterScreen(
        key: const ValueKey('register_screen'),
        onLoginTap: onToggleAuthScreen,
      );
    }

    return LoginScreen(
      key: const ValueKey('login_screen'),
      onRegisterTap: onToggleAuthScreen,
    );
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
