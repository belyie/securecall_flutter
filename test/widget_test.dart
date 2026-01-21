// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:securecall_flutter/main.dart';
import 'package:securecall_flutter/core/di/injection_container.dart' as di;
import 'package:securecall_flutter/presentation/blocs/auth/auth_bloc.dart';
import 'package:securecall_flutter/presentation/blocs/auth/auth_event.dart';

void main() {
  testWidgets('App loads successfully', (WidgetTester tester) async {
    // Initialize dependencies
    await di.initDependencies();
    
    // Build our app and trigger a frame.
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>(
            create: (_) {
              final authBloc = di.sl<AuthBloc>();
              di.setAuthBlocReference(authBloc);
              authBloc.add(const AuthCheckRequested());
              return authBloc;
            },
          ),
        ],
        child: const SecureCallApp(),
      ),
    );

    // Wait for async initialization
    await tester.pumpAndSettle();

    // Verify that app loads (check for login screen or home screen)
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
