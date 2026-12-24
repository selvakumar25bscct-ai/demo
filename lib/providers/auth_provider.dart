import 'dart:async';

import 'package:strayspark/core/errors/app_exception.dart';
import 'package:strayspark/core/result/result.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/models/user_role.dart';
import 'package:strayspark/providers/base_provider.dart';
import 'package:strayspark/repositories/auth_repository.dart';

final class AuthProvider extends BaseProvider {
  AuthProvider({required this.repository});

  final AuthRepository repository;
  AuthSession? _session;
  Timer? _sessionExpiryTimer;

  AuthSession? get session {
    final current = _session;
    if (current == null || !current.expiresAt.isAfter(DateTime.now().toUtc())) {
      return null;
    }
    return current;
  }

  AuthUser? get currentUser => session?.user;
  bool get isAuthenticated => currentUser != null;

  Future<Result<AuthSession?>> restoreSession() async {
    final result = await runGuarded(repository.restoreSession);
    if (result case Success<AuthSession?>(:final value)) {
      _setSession(value);
    } else {
      _setSession(null);
    }
    return result;
  }

  Future<Result<AuthSession>> register({
    required String fullName,
    required String email,
    required String phoneNumber,
    required String password,
    required UserRole role,
  }) async {
    final result = await runGuarded(
      () => repository.register(
        fullName: fullName,
        email: email,
        phoneNumber: phoneNumber,
        password: password,
        role: role,
      ),
    );
    if (result case Success<AuthSession>(:final value)) {
      _setSession(value);
    }
    return result;
  }

  Future<Result<AuthSession>> login({
    required String email,
    required String password,
  }) async {
    final result = await runGuarded(
      () => repository.login(email: email, password: password),
    );
    if (result case Success<AuthSession>(:final value)) {
      _setSession(value);
    }
    return result;
  }

  Future<Result<void>> logout() async {
    _setSession(null);
    return runGuarded(repository.logout);
  }

  Future<Result<void>> requestPasswordRecovery(String email) =>
      runGuarded(() => repository.requestPasswordRecovery(email));

  Future<Result<void>> resetPassword({
    required String code,
    required String newPassword,
  }) async {
    final result = await runGuarded(
      () => repository.resetPassword(code: code, newPassword: newPassword),
    );
    if (result case Success<void>()) _setSession(null);
    return result;
  }

  Future<Result<AuthUser>> assignRole({
    required String userId,
    required DashboardRole role,
  }) async {
    if (currentUser?.role != DashboardRole.administrator) {
      return runGuarded(
        () async => const Failure(
          AuthorizationException('Administrator access is required.'),
        ),
      );
    }
    final result = await runGuarded(
      () => repository.assignRole(userId: userId, role: role),
    );
    if (result case Success<AuthUser>(:final value)
        when value.id == currentUser?.id) {
      _setSession(
        AuthSession(
          accessToken: _session!.accessToken,
          expiresAt: _session!.expiresAt,
          user: value,
        ),
      );
      notifyListeners();
    }
    return result;
  }

  void updateCurrentUser(AuthUser user) {
    final current = session;
    if (current == null || current.user.id != user.id) return;
    _setSession(
      AuthSession(
        accessToken: current.accessToken,
        expiresAt: current.expiresAt,
        user: user,
      ),
    );
    notifyListeners();
  }

  void _setSession(AuthSession? value) {
    _sessionExpiryTimer?.cancel();
    _sessionExpiryTimer = null;
    _session = value;
    if (value == null) return;

    final remaining = value.expiresAt.difference(DateTime.now().toUtc());
    if (remaining <= Duration.zero) {
      _session = null;
      return;
    }

    _sessionExpiryTimer = Timer(remaining, () {
      if (_session?.accessToken != value.accessToken) return;
      _session = null;
      _sessionExpiryTimer = null;
      notifyListeners();
      unawaited(repository.logout());
    });
  }

  @override
  void dispose() {
    _sessionExpiryTimer?.cancel();
    super.dispose();
  }
}
