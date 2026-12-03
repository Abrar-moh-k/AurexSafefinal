enum RegisterStatus {
  initial,
  loading,
  success,
  error,
}

class RegisterState {
  const RegisterState({
    this.status = RegisterStatus.initial,
    this.message,
    this.fieldErrors = const {},
  });

  final RegisterStatus status;
  final String? message;
  final Map<String, String> fieldErrors;

  bool get isLoading => status == RegisterStatus.loading;
}
