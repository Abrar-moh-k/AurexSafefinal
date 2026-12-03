import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../../features/notifications/services/notification_service.dart';

/// Background handler. Must be a top-level function so it can run in its own
/// isolate when a data message arrives while the app is terminated.
@pragma('vm:entry-point')
Future<void> firebaseBackgroundHandler(RemoteMessage message) async {
  // No UI work here: the OS displays the notification payload, and the inbox
  // screen reads the persisted copy from the backend.
}

/// Wires the real FCM lifecycle to the backend contract:
///  * asks for permission (Android 13+ / iOS),
///  * sends the token after login and on every refresh,
///  * revokes the device on logout,
///  * routes a tapped notification to its destination.
///
/// Firebase must be configured for the target platform (google-services.json /
/// GoogleService-Info.plist). When it is not, this class degrades silently —
/// the in-app inbox still works because it is plain HTTP.
class PushNotificationService {
  PushNotificationService({NotificationService? notifications})
      : _notifications = notifications ?? NotificationService();

  /// Shared instance: login, logout, session screens and the app shell must all
  /// talk to the same object, otherwise the cached FCM token is lost and the
  /// device is never registered/revoked on the server.
  static final PushNotificationService instance = PushNotificationService();

  final NotificationService _notifications;

  /// Messages received while the app is in the foreground. The inbox screen
  /// listens to this to refresh without polling, because Flutter does not show
  /// an OS banner for foreground FCM messages by default.
  final StreamController<RemoteMessage> _foregroundController =
      StreamController<RemoteMessage>.broadcast();

  Stream<RemoteMessage> get onForegroundMessage => _foregroundController.stream;

  bool _initialised = false;
  StreamSubscription<String>? _tokenSubscription;
  StreamSubscription<RemoteMessage>? _tapSubscription;
  String? _currentToken;

  String? get currentToken => _currentToken;

  /// Call once after `Firebase.initializeApp`. Returns false when Firebase is
  /// not available for this build so callers can skip token registration.
  Future<bool> init({void Function(RemoteMessage message)? onTap}) async {
    if (_initialised) return true;
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(firebaseBackgroundHandler);
      _initialised = true;
    } catch (_) {
      return false;
    }

    try {
      final settings = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        return false;
      }

      await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      _currentToken = await FirebaseMessaging.instance.getToken();
      _tokenSubscription = FirebaseMessaging.instance.onTokenRefresh.listen((token) {
        // A rotated token must replace the old one on the server, otherwise the
        // backend keeps pushing to a dead token.
        _currentToken = token;
        _notifications.registerDevice(platform: _platformName, pushToken: token).catchError((_) {});
      });

      _tapSubscription = FirebaseMessaging.onMessageOpenedApp.listen((message) {
        onTap?.call(message);
      });

      FirebaseMessaging.onMessage.listen((message) {
        if (!_foregroundController.isClosed) _foregroundController.add(message);
      });

      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null) onTap?.call(initial);
    } catch (_) {
      // Permission/platform issues must not crash the app.
    }

    return true;
  }

  /// Binds the current device to the signed-in account.
  Future<void> registerForCurrentUser() async {
    final token = _currentToken ?? (await _safeGetToken());
    if (token == null || token.isEmpty) return;
    _currentToken = token;
    try {
      await _notifications.registerDevice(platform: _platformName, pushToken: token);
    } catch (_) {
      // Registration is retried on the next refresh event.
    }
  }

  /// Called on logout: revokes the device row on the server (so the backend
  /// stops pushing to this token), then stops local delivery and drops the FCM
  /// token so the next account on this device is not silently subscribed to the
  /// previous user's notifications.
  ///
  /// The device id is read from `GET customer/devices` right before the token is
  /// destroyed, because the revoke endpoint is keyed by id rather than token.
  Future<void> revokeCurrentDevice() async {
    final token = _currentToken;
    if (token != null && token.isNotEmpty) {
      try {
        await _notifications.revokeDeviceForToken(token);
      } catch (_) {
        // Best effort: the token is deleted locally regardless, and the server
        // row becomes unusable once FCM rejects the dead token.
      }
    }
    await _tokenSubscription?.cancel();
    await _tapSubscription?.cancel();
    _tokenSubscription = null;
    _tapSubscription = null;
    try {
      await FirebaseMessaging.instance.deleteToken();
    } catch (_) {}
    _currentToken = null;
  }

  Future<String?> _safeGetToken() async {
    try {
      return await FirebaseMessaging.instance.getToken();
    } catch (_) {
      return null;
    }
  }

  /// Uses `defaultTargetPlatform` rather than `dart:io` so the file also
  /// compiles for a Flutter web build.
  String get _platformName {
    if (kIsWeb) return 'web';
    return switch (defaultTargetPlatform) {
      TargetPlatform.iOS => 'ios',
      TargetPlatform.android => 'android',
      _ => 'web',
    };
  }
}
