import '../../models/auth_user.dart';

class RegisterResult {
  const RegisterResult({
    required this.user,
    required this.requiresLogin,
  });

  final AuthUser user;
  final bool requiresLogin;
}
