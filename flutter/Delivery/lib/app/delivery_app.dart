import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../core/auth/session_expiry_controller.dart';
import '../core/constants/app_constants.dart';
import '../core/network/api_client.dart';
import '../core/preferences/app_preferences.dart';
import '../core/theme/app_theme.dart';
import '../features/auth/screens/delivery_login_screen.dart';
import '../features/auth/screens/delivery_pending_screen.dart';
import '../features/auth/screens/delivery_splash_screen.dart';
import '../models/delivery_ops_models.dart';
import '../services/delivery_service.dart';
import 'delivery_main_shell.dart';

class AurexDeliveryApp extends StatefulWidget {
  const AurexDeliveryApp({super.key, DeliveryService? service})
      : _service = service;

  final DeliveryService? _service;

  @override
  State<AurexDeliveryApp> createState() => _AurexDeliveryAppState();
}

/// Backwards-compatible entry point retained for the original main.dart.
class AurexSafeDeliveryApp extends AurexDeliveryApp {
  const AurexSafeDeliveryApp({super.key, super.service});
}

class _AurexDeliveryAppState extends State<AurexDeliveryApp> {
  late final DeliveryService _service;
  bool _checking = true;
  bool _signedIn = false;
  String? _accountStatus;
  DeliveryAccountApprovalStatus? _approvalStatus;
  String? _statusReason;
  String? _sessionError;

  @override
  void initState() {
    super.initState();
    _service = widget._service ?? DeliveryService();
    AppPreferences.instance.load();
    AppPreferences.instance.addListener(_onPrefsChanged);
    SessionExpiryController.instance.addListener(_onSessionExpired);
    _checkSession();
  }

  @override
  void dispose() {
    AppPreferences.instance.removeListener(_onPrefsChanged);
    SessionExpiryController.instance.removeListener(_onSessionExpired);
    super.dispose();
  }

  void _onPrefsChanged() {
    if (mounted) setState(() {});
  }

  void _onSessionExpired() {
    if (!SessionExpiryController.instance.isExpired || !mounted) return;
    SessionExpiryController.instance.reset();
    setState(() {
      _signedIn = false;
      _accountStatus = null;
      _approvalStatus = null;
      _statusReason = null;
      _sessionError = null;
      _checking = false;
    });
  }

  Future<void> _checkSession() async {
    setState(() {
      _checking = true;
      _sessionError = null;
    });
    final hasToken = await _service.hasSession();
    if (!hasToken) {
      if (mounted) {
        setState(() {
          _signedIn = false;
          _accountStatus = null;
          _approvalStatus = null;
          _checking = false;
        });
      }
      return;
    }

    try {
      final me = await _service.me();
      final effective = me.effectiveStatus;
      if (effective == 'active') {
        if (mounted) {
          setState(() {
            _signedIn = true;
            _accountStatus = 'active';
            _statusReason = null;
            _checking = false;
          });
        }
      } else {
        DeliveryAccountApprovalStatus? statusDetail;
        try {
          statusDetail = await _service.accountStatus();
        } catch (_) {}
        if (mounted) {
          setState(() {
            _signedIn = false;
            _accountStatus = effective;
            _approvalStatus = statusDetail;
            _statusReason = me.statusReason;
            _checking = false;
          });
        }
      }
    } on ApiException catch (e) {
      // Do not clear a token in response to a possibly stale request: another
      // session may have replaced it while the request was in flight.
      _showSessionCheckError(
          authorizationFailure: e.isUnauthorized || e.isForbidden);
    } catch (_) {
      _showSessionCheckError();
    }
  }

  void _showSessionCheckError({bool authorizationFailure = false}) {
    if (!mounted) return;
    setState(() {
      _signedIn = false;
      _accountStatus = null;
      _approvalStatus = null;
      _statusReason = null;
      _checking = false;
      _sessionError = authorizationFailure
          ? 'تعذر التحقق من صلاحية الجلسة. أعد المحاولة أو سجّل الخروج. لم تُحذف الجلسة أو نقاط الموقع المحفوظة تلقائياً.'
          : 'تعذر التحقق من الجلسة الآن. لم تُحذف الجلسة أو نقاط الموقع المحفوظة؛ أعد المحاولة عند توفر الاتصال.';
    });
  }

  Future<void> _signOutAfterCheck() async {
    // logout clears the local token even if the network request fails.
    try {
      await _service.logout();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _signedIn = false;
      _accountStatus = null;
      _approvalStatus = null;
      _statusReason = null;
      _sessionError = null;
      _checking = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final prefs = AppPreferences.instance;
    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AurexDeliveryTheme.light(),
      darkTheme: AurexDeliveryTheme.dark(),
      themeMode: prefs.themeMode,
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: prefs.applyTextScale(context, child),
      ),
      home: _checking
          ? const DeliverySplashScreen()
          : _sessionError != null
              ? Scaffold(
                  body: SafeArea(
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_sessionError!, textAlign: TextAlign.center),
                            const SizedBox(height: 16),
                            FilledButton(
                                onPressed: _checkSession,
                                child: const Text('إعادة المحاولة')),
                            TextButton(
                                onPressed: _signOutAfterCheck,
                                child: const Text('تسجيل الخروج')),
                          ],
                        ),
                      ),
                    ),
                  ),
                )
              : _signedIn
                  ? DeliveryMainShell(
                      service: _service,
                      onLoggedOut: () => setState(() {
                        _signedIn = false;
                        _accountStatus = null;
                        _approvalStatus = null;
                        _statusReason = null;
                      }),
                    )
                  : _accountStatus != null && _accountStatus != 'active'
                      ? DeliveryAccountGateScreen(
                          status: _accountStatus!,
                          approvalStatus: _approvalStatus,
                          reason: _statusReason,
                          onRefresh: _checkSession,
                          onLogout: () async {
                            await _service.logout();
                            if (mounted) {
                              setState(() {
                                _accountStatus = null;
                                _approvalStatus = null;
                                _statusReason = null;
                              });
                            }
                          },
                        )
                      : DeliveryLoginScreen(
                          service: _service,
                          onSignedIn: _checkSession,
                        ),
    );
  }
}
