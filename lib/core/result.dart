/// Standard result wrapper so every repository/service method returns
/// a consistent shape instead of throwing raw exceptions up to the UI.
/// Matches SDD section 13 (Success / Validation / Auth / Permission /
/// Network / Server error) without leaking internal error details.
sealed class Result<T> {
  const Result();

  const factory Result.success(T data) = Success<T>;
  const factory Result.failure(AppFailure failure) = Failure<T>;

  R when<R>({
    required R Function(T data) success,
    required R Function(AppFailure failure) failure,
  }) {
    final self = this;
    if (self is Success<T>) return success(self.data);
    if (self is Failure<T>) return failure(self.failure);
    throw StateError('Unreachable');
  }
}

class Success<T> extends Result<T> {
  final T data;
  const Success(this.data);
}

class Failure<T> extends Result<T> {
  final AppFailure failure;
  const Failure(this.failure);
}

enum FailureType { validation, authentication, permission, network, server, unknown }

class AppFailure {
  final FailureType type;
  final String message; // safe, user-facing message only
  final String? code;

  const AppFailure({
    required this.type,
    required this.message,
    this.code,
  });

  factory AppFailure.validation(String message) =>
      AppFailure(type: FailureType.validation, message: message);

  factory AppFailure.authentication([String message = 'Please sign in again.']) =>
      AppFailure(type: FailureType.authentication, message: message);

  factory AppFailure.permission([String message = 'You don\'t have permission to do that.']) =>
      AppFailure(type: FailureType.permission, message: message);

  factory AppFailure.network([String message = 'Check your internet connection and try again.']) =>
      AppFailure(type: FailureType.network, message: message);

  factory AppFailure.server([String message = 'Something went wrong. Please try again.']) =>
      AppFailure(type: FailureType.server, message: message);
}
