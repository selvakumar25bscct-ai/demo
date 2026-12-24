/// Base sealed exception hierarchy for consistent error handling across layers.
sealed class AppException implements Exception {
  const AppException(this.message, {this.cause, this.stackTrace});

  final String message;
  final Object? cause;
  final StackTrace? stackTrace;

  @override
  String toString() => '$runtimeType: $message';
}

final class ValidationException extends AppException {
  const ValidationException(super.message, {super.cause, super.stackTrace});
}

final class StorageException extends AppException {
  const StorageException(super.message, {super.cause, super.stackTrace});
}

final class NetworkException extends AppException {
  const NetworkException(super.message, {super.cause, super.stackTrace});
}

final class AuthenticationException extends AppException {
  const AuthenticationException(super.message, {super.cause, super.stackTrace});
}

final class AuthorizationException extends AppException {
  const AuthorizationException(super.message, {super.cause, super.stackTrace});
}

final class NotFoundException extends AppException {
  const NotFoundException(super.message, {super.cause, super.stackTrace});
}

final class UnexpectedException extends AppException {
  const UnexpectedException(super.message, {super.cause, super.stackTrace});
}
