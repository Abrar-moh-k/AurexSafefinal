import 'package:flutter/foundation.dart';

class SessionExpiryController extends ChangeNotifier {
  SessionExpiryController._();

  static final SessionExpiryController instance = SessionExpiryController._();

  bool _expired = false;

  bool get isExpired => _expired;

  void markExpired() {
    if (_expired) return;
    _expired = true;
    notifyListeners();
  }

  void reset() {
    if (!_expired) return;
    _expired = false;
    notifyListeners();
  }
}
