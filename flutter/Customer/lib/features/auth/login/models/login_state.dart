enum LoginStatus {
  initial,
  loading,
  success,
  error,
}

class LoginState {
  const LoginState({
    this.status = LoginStatus.initial,
    this.message,
    this.fieldErrors = const {},
  });

  final LoginStatus status;
  final String? message;
  final Map<String, String> fieldErrors;

  bool get isLoading => status == LoginStatus.loading;

  LoginState copyWith({
    LoginStatus? status,
    String? message,
    Map<String, String>? fieldErrors,
    bool clearMessage = false,
  }) {
    return LoginState(
      status: status ?? this.status,
      message: clearMessage ? null : message ?? this.message,
      fieldErrors: fieldErrors ?? this.fieldErrors,
    );
  }
}
