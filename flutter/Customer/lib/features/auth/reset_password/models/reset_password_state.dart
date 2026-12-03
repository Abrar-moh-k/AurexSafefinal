enum ResetPasswordStatus {
  initial,
  loading,
  success,
  error,
}

class ResetPasswordState {
  const ResetPasswordState({
    this.status = ResetPasswordStatus.initial,
    this.message,
  });

  final ResetPasswordStatus status;
  final String? message;

  bool get isLoading => status == ResetPasswordStatus.loading;
}
