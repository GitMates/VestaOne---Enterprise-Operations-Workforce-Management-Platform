import 'package:flutter/material.dart';

import 'controllers/auth_controller.dart';
import 'theme/app_theme.dart';
import 'views/auth/login_screen.dart';
import 'views/home/app_shell.dart';
import 'views/tasks/shared_task_page.dart';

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

  Widget? _resolveSharedRoute([String? routeName]) {
    Uri? target;
    final raw = (routeName != null && routeName.isNotEmpty && routeName != '/')
        ? routeName
        : Uri.base.fragment;
    if (raw.isNotEmpty) {
      target = Uri.tryParse(raw.startsWith('/') ? raw : '/$raw');
    } else if (Uri.base.queryParameters.containsKey('ids')) {
      target = Uri.base;
    }
    if (target == null) return null;

    final segs = target.pathSegments;
    final idsRaw = target.queryParameters['ids'] ?? '';
    if (idsRaw.isEmpty) return null;
    final ids = idsRaw.split(',').where((s) => s.trim().isNotEmpty).toList();

    if (segs.length >= 3 && segs[0] == 'share') {
      return SharedTaskPage(
        departmentSlug: segs[1],
        recipientName: segs[2],
        taskIds: ids,
      );
    }
    if (segs.length >= 2) {
      return SharedTaskPage(
        departmentSlug: segs[0],
        recipientName: segs[1],
        taskIds: ids,
      );
    }
    return null;
  }

  Widget _buildAuthHome() {
    return ListenableBuilder(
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final frag = Uri.base.fragment;
    final initialShared = _resolveSharedRoute();

    if (initialShared != null) {
      final initialRoute = frag.isNotEmpty
          ? (frag.startsWith('/') ? frag : '/$frag')
          : '/';
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'VestaOne',
        theme: AppTheme.light,
        initialRoute: initialRoute,
        onGenerateRoute: (settings) {
          final page = _resolveSharedRoute(settings.name) ?? initialShared;
          return MaterialPageRoute(settings: settings, builder: (_) => page);
        },
      );
    }

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'VestaOne',
      theme: AppTheme.light,
      home: _buildAuthHome(),
    );
  }
}
