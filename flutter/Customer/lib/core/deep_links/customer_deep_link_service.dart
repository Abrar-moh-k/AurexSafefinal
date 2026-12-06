import 'dart:async';

import 'package:app_links/app_links.dart';

/// Handles only the password-reset deep link contract.
///
/// Tokens are passed directly to the reset route and are never logged or
/// persisted by this service. Invalid links are ignored instead of opening a
/// reset form with attacker-controlled navigation data.
class CustomerDeepLinkService {
  CustomerDeepLinkService({AppLinks? appLinks}) : _appLinks = appLinks ?? AppLinks();

  final AppLinks _appLinks;
  StreamSubscription<Uri>? _subscription;

  static ResetPasswordLink? parseResetPassword(Uri uri) {
    if (uri.scheme.toLowerCase() != 'aurexsafe') return null;

    final target = uri.host.isNotEmpty
        ? uri.host
        : (uri.pathSegments.isNotEmpty ? uri.pathSegments.first : null);
    if (target?.toLowerCase() != 'reset-password') return null;

    final token = uri.queryParameters['token']?.trim() ?? '';
    final email = uri.queryParameters['email']?.trim() ?? '';
    if (token.isEmpty || email.isEmpty || !email.contains('@')) return null;

    return ResetPasswordLink(email: email, token: token);
  }

  Future<void> start({required void Function(ResetPasswordLink link) onLink}) async {
    await _subscription?.cancel();
    _subscription = _appLinks.uriLinkStream.listen((uri) {
      final link = parseResetPassword(uri);
      if (link != null) onLink(link);
    });

    try {
      final initialUri = await _appLinks.getInitialLink();
      if (initialUri != null) {
        final link = parseResetPassword(initialUri);
        if (link != null) onLink(link);
      }
    } on Object {
      // A missing or malformed initial intent must not prevent app startup.
    }
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
    _subscription = null;
  }
}

class ResetPasswordLink {
  const ResetPasswordLink({required this.email, required this.token});

  final String email;
  final String token;
}
