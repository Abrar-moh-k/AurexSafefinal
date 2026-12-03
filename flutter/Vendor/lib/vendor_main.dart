import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/auth/session_expiry_controller.dart';
import 'core/theme/app_theme.dart';
import 'features/vendor_auth/controllers/vendor_auth_controller.dart';
import 'features/vendor_auth/models/vendor_auth_models.dart';
import 'features/vendor_auth/screens/vendor_auth_screens.dart';
import 'features/vendor_catalog/controllers/vendor_catalog_controller.dart';
import 'features/vendor_catalog/screens/vendor_catalog_screens.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AurexSafeVendorApp());
}

class AurexSafeVendorApp extends StatefulWidget {
  const AurexSafeVendorApp({super.key, this.authController, this.catalogController});

  final VendorAuthController? authController;
  final VendorCatalogController? catalogController;

  @override
  State<AurexSafeVendorApp> createState() => _AurexSafeVendorAppState();
}

class _AurexSafeVendorAppState extends State<AurexSafeVendorApp> {
  late final VendorAuthController _controller;
  late VendorCatalogController _catalogController;
  bool _ownsAuth = false;
  bool _ownsCatalog = false;
  bool _sessionRecoveryScheduled = false;

  @override
  void initState() {
    super.initState();
    _ownsAuth = widget.authController == null;
    _ownsCatalog = widget.catalogController == null;
    _controller = widget.authController ?? VendorAuthController();
    _catalogController = widget.catalogController ?? VendorCatalogController();
    if (_controller.status == VendorAuthStatus.idle) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _controller.checkSession());
    }
  }

  Future<void> _handleLogout() async {
    await _controller.logout();
    if (_ownsCatalog) {
      final previous = _catalogController;
      if (mounted) {
        setState(() {
          _catalogController = VendorCatalogController();
        });
      }
      previous.dispose();
    }
  }

  @override
  void dispose() {
    if (_ownsAuth) _controller.dispose();
    if (_ownsCatalog) _catalogController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_controller, SessionExpiryController.instance]),
      builder: (context, _) {
        if (SessionExpiryController.instance.isExpired && !_sessionRecoveryScheduled) {
          _sessionRecoveryScheduled = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            SessionExpiryController.instance.reset();
            _controller.checkSession().whenComplete(() => _sessionRecoveryScheduled = false);
          });
        }
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'AurexSafe Vendor',
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: AppTheme.light(),
          builder: (_, child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
          home: AnimatedBuilder(
            animation: _controller,
            builder: (_, __) => _VendorBootstrap(
              controller: _controller,
              catalogController: _catalogController,
              onLogout: _handleLogout,
            ),
          ),
        );
      },
    );
  }
}

class _VendorBootstrap extends StatelessWidget {
  const _VendorBootstrap({
    required this.controller,
    required this.catalogController,
    required this.onLogout,
  });

  final VendorAuthController controller;
  final VendorCatalogController catalogController;
  final Future<void> Function() onLogout;

  @override
  Widget build(BuildContext context) {
    if (controller.status == VendorAuthStatus.idle || controller.status == VendorAuthStatus.checking) {
      return const VendorSplashScreen();
    }
    if (controller.status == VendorAuthStatus.authenticated) {
      return VendorDashboardScreen(
        key: ValueKey('vendor-${controller.session?.user.id ?? 0}'),
        controller: catalogController,
        onLogout: onLogout,
      );
    }
    if (controller.status == VendorAuthStatus.pendingApproval ||
        controller.status == VendorAuthStatus.rejected ||
        controller.status == VendorAuthStatus.suspended) {
      return VendorAccountStatusScreen(
        vendor: controller.vendor ??
            const VendorAccount(
              id: null,
              storeName: '',
              storeDescription: '',
              businessType: 'company',
              status: 'pending',
              statusReason: null,
              logoUrl: null,
              approvedAt: null,
            ),
        controller: controller,
      );
    }
    return VendorLoginScreen(controller: controller);
  }
}
