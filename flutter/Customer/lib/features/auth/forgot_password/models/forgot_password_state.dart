enum ForgotPasswordStatus {
  initial,
  loading,
  success,
  error,
}

class ForgotPasswordState {
  const ForgotPasswordState({
    this.status = ForgotPasswordStatus.initial,
    this.message,
  });

  final ForgotPasswordStatus status;
  final String? message;

  bool get isLoading => status == ForgotPasswordStatus.loading;
}
