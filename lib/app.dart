import 'package:flutter/material.dart';

import 'controllers/auth_controller.dart';
import 'theme/app_theme.dart';
import 'views/auth/login_screen.dart';
import 'views/home/app_shell.dart';

class VestaOneApp extends StatefulWidget {
  const VestaOneApp({super.key});

  @override
  State<VestaOneApp> createState() => _VestaOneAppState();
}

class _VestaOneAppState extends State<VestaOneApp> {
  final _authController = AuthController();

  @override
  void initState() {
    super.initState();
    _authController.initialize();
  }

  @override
  void dispose() {
    _authController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'VestaOne',
      theme: AppTheme.light,
      home: ListenableBuilder(
        listenable: _authController,
        builder: (context, _) {
          if (_authController.state == AuthState.initial) {
            return const Scaffold(
              body: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text(
                      'Loading VestaOne workspace...',
                      style: TextStyle(
                        fontSize: 14,
                        color: AppColors.slate600,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          if (_authController.isAuthenticated) {
            return AppShell(authController: _authController);
          }

          return LoginScreen(authController: _authController);
        },
      ),
    );
  }
}
