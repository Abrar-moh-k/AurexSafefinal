import 'package:flutter/material.dart';

import 'core/auth/session_expiry_controller.dart';
import 'core/theme/app_theme.dart';
import 'features/admin_auth/controllers/admin_auth_controller.dart';
import 'features/admin_auth/screens/admin_login_screen.dart';
import 'features/admin_shell/screens/admin_shell_screen.dart';

void main() {
  runApp(const AurexSafeAdminApp());
}

class AurexSafeAdminApp extends StatefulWidget {
  const AurexSafeAdminApp({super.key});
  @override
  State<AurexSafeAdminApp> createState() => _AurexSafeAdminAppState();
}

class _AurexSafeAdminAppState extends State<AurexSafeAdminApp> {
  late final AdminAuthController _authController;
  bool _sessionRecoveryScheduled = false;

  @override
  void initState() {
    super.initState();
    _authController = AdminAuthController();
    WidgetsBinding.instance.addPostFrameCallback((_) => _authController.checkSession());
  }

  @override
  void dispose() {
    _authController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        _authController,
        SessionExpiryController.instance,
        AppTheme.themeModeNotifier,
      ]),
      builder: (_, __) {
        if (SessionExpiryController.instance.isExpired && !_sessionRecoveryScheduled) {
          _sessionRecoveryScheduled = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            SessionExpiryController.instance.reset();
            _authController.checkSession().whenComplete(() => _sessionRecoveryScheduled = false);
          });
        }
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'AurexSafe Admin Panel',
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: AppTheme.themeModeNotifier.value,
          builder: (_, child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
          home: _AdminBootstrap(controller: _authController),
        );
      },
    );
  }
}

class _AdminBootstrap extends StatelessWidget {
  const _AdminBootstrap({required this.controller});
  final AdminAuthController controller;
  @override
  Widget build(BuildContext context) {
    if (controller.status == AdminAuthStatus.checking || controller.status == AdminAuthStatus.idle) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (controller.status == AdminAuthStatus.authenticated && controller.user != null) {
      return AdminShellScreen(
        key: ValueKey('admin-${controller.user?.id ?? 0}'),
        controller: controller,
      );
    }
    return AdminLoginScreen(controller: controller);
  }
}
