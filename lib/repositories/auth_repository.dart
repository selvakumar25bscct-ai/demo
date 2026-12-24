import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:strayspark/core/errors/app_exception.dart';
import 'package:strayspark/core/result/result.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/models/user_role.dart';
import 'package:strayspark/services/auth_api_client.dart';

abstract interface class AuthSessionStore {
  Future<String?> readToken();

  Future<void> writeToken(String token);

  Future<void> clearToken();
}

final class SecureAuthSessionStore implements AuthSessionStore {
  const SecureAuthSessionStore() : _storage = const FlutterSecureStorage();

  static const String _tokenKey = 'strayspark.auth.access_token';

  final FlutterSecureStorage _storage;

  @override
  Future<String?> readToken() async {
    try {
      return await _storage.read(key: _tokenKey);
    } on Exception catch (error, stackTrace) {
      throw StorageException(
        'Unable to read the saved sign-in session.',
        cause: error,
        stackTrace: stackTrace,
      );
    }
  }

  @override
  Future<void> writeToken(String token) async {
    try {
      await _storage.write(key: _tokenKey, value: token);
    } on Exception catch (error, stackTrace) {
      throw StorageException(
        'Unable to store the sign-in session securely.',
        cause: error,
        stackTrace: stackTrace,
      );
    }
  }

  @override
  Future<void> clearToken() async {
    try {
      await _storage.delete(key: _tokenKey);
    } on Exception catch (error, stackTrace) {
      throw StorageException(
        'Unable to clear the saved sign-in session.',
        cause: error,
        stackTrace: stackTrace,
      );
    }
  }
}

final class AuthRepository {
  const AuthRepository({required this.gateway, required this.sessionStore});

  final AuthGateway gateway;
  final AuthSessionStore sessionStore;

  void close() {
    if (gateway case final AuthApiClient client) client.close();
  }

  Future<Result<AuthSession>> register({
    required String fullName,
    required String email,
    required String phoneNumber,
    required String password,
    required UserRole role,
  }) => _execute(() async {
    final session = await gateway.register(
      fullName: fullName,
      email: email,
      phoneNumber: phoneNumber,
      password: password,
      role: role,
    );
    await _saveSession(session);
    return session;
  });

  Future<Result<AuthSession>> login({
    required String email,
    required String password,
  }) => _execute(() async {
    final session = await gateway.login(email: email, password: password);
    await _saveSession(session);
    return session;
  });

  Future<Result<AuthSession?>> restoreSession() => _execute(() async {
    final token = await sessionStore.readToken();
    if (token == null || token.isEmpty) return null;
    try {
      return await gateway.restoreSession(token);
    } on AuthenticationException {
      await sessionStore.clearToken();
      return null;
    }
  });

  Future<Result<void>> logout() => _execute(() async {
    final token = await sessionStore.readToken();
    await sessionStore.clearToken();
    if (token != null && token.isNotEmpty) await gateway.logout(token);
  });

  Future<Result<void>> requestPasswordRecovery(String email) =>
      _execute(() => gateway.requestPasswordRecovery(email));

  Future<Result<void>> resetPassword({
    required String code,
    required String newPassword,
  }) => _execute(() async {
    await gateway.resetPassword(code: code, newPassword: newPassword);
    await sessionStore.clearToken();
  });

  Future<Result<AuthUser>> assignRole({
    required String userId,
    required DashboardRole role,
  }) => _execute(() async {
    final token = await sessionStore.readToken();
    if (token == null || token.isEmpty) {
      throw const AuthenticationException('Sign in is required.');
    }
    return gateway.assignRole(token: token, userId: userId, role: role);
  });

  Future<void> _saveSession(AuthSession session) async {
    try {
      await sessionStore.writeToken(session.accessToken);
    } on Exception catch (error, stackTrace) {
      try {
        await gateway.logout(session.accessToken);
      } on Exception catch (revokeError, revokeStackTrace) {
        throw StorageException(
          'The session could not be saved or revoked.',
          cause: revokeError,
          stackTrace: revokeStackTrace,
        );
      }
      throw StorageException(
        'The session could not be saved securely.',
        cause: error,
        stackTrace: stackTrace,
      );
    }
  }

  Future<Result<T>> _execute<T>(Future<T> Function() operation) async {
    try {
      return Success(await operation());
    } on AppException catch (error) {
      return Failure(error);
    } on Exception catch (error, stackTrace) {
      return Failure(
        UnexpectedException(
          'The authentication operation could not be completed.',
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }
}
