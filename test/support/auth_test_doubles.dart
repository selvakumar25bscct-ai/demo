import 'dart:typed_data';

import 'package:strayspark/core/errors/app_exception.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/models/profile_activity.dart';
import 'package:strayspark/models/user_role.dart';
import 'package:strayspark/providers/profile_provider.dart';
import 'package:strayspark/repositories/auth_repository.dart';
import 'package:strayspark/repositories/profile_repository.dart';
import 'package:strayspark/services/auth_api_client.dart';
import 'package:strayspark/services/profile_activity_service.dart';

final class MemoryAuthSessionStore implements AuthSessionStore {
  String? token;

  @override
  Future<String?> readToken() async => token;

  @override
  Future<void> writeToken(String value) async {
    token = value;
  }

  @override
  Future<void> clearToken() async {
    token = null;
  }
}

final class FakeAuthGateway implements AuthGateway {
  final Map<String, _FakeAccount> _accounts = {};
  final Map<String, AuthUser> _sessions = {};
  var _nextId = 1;
  String? recoveryCode;
  String? recoveredEmail;
  DateTime? sessionExpiresAt;
  Uint8List? profilePhoto;

  void addAccount({
    required String email,
    required String password,
    required DashboardRole role,
    String fullName = 'Test User',
    String phoneNumber = '+15550000001',
  }) {
    _accounts[email.toLowerCase()] = _FakeAccount(
      user: AuthUser(
        id: '${_nextId++}',
        fullName: fullName,
        email: email.toLowerCase(),
        phoneNumber: phoneNumber,
        role: role,
        status: 'active',
      ),
      password: password,
    );
  }

  @override
  Future<AuthSession> register({
    required String fullName,
    required String email,
    required String phoneNumber,
    required String password,
    required UserRole role,
  }) async {
    final normalizedEmail = email.toLowerCase();
    if (_accounts.containsKey(normalizedEmail)) {
      throw const ValidationException('An account already exists.');
    }
    final dashboardRole = switch (role) {
      UserRole.volunteer => DashboardRole.volunteer,
      UserRole.communityMember => DashboardRole.communityMember,
    };
    addAccount(
      email: normalizedEmail,
      password: password,
      role: dashboardRole,
      fullName: fullName,
      phoneNumber: phoneNumber,
    );
    return _newSession(_accounts[normalizedEmail]!.user);
  }

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    final account = _accounts[email.toLowerCase()];
    if (account == null || account.password != password) {
      throw const AuthenticationException('Email or password is incorrect.');
    }
    return _newSession(account.user);
  }

  @override
  Future<AuthSession> restoreSession(String token) async {
    final user = _sessions[token];
    if (user == null) {
      throw const AuthenticationException('Session is invalid.');
    }
    return AuthSession(
      accessToken: token,
      expiresAt: sessionExpiresAt ?? DateTime.utc(2027),
      user: user,
    );
  }

  @override
  Future<void> logout(String token) async {
    _sessions.remove(token);
  }

  @override
  Future<void> requestPasswordRecovery(String email) async {
    recoveredEmail = email;
    recoveryCode = 'fake-reset-code';
  }

  @override
  Future<void> resetPassword({
    required String code,
    required String newPassword,
  }) async {
    if (code != recoveryCode || recoveredEmail == null) {
      throw const ValidationException('Recovery code is invalid.');
    }
    final account = _accounts[recoveredEmail]!;
    _accounts[recoveredEmail!] = _FakeAccount(
      user: account.user,
      password: newPassword,
    );
    _sessions.removeWhere((_, user) => user.id == account.user.id);
    recoveryCode = null;
    recoveredEmail = null;
  }

  @override
  Future<AuthUser> assignRole({
    required String token,
    required String userId,
    required DashboardRole role,
  }) async {
    final actor = _sessions[token];
    if (actor?.role != DashboardRole.administrator) {
      throw const AuthorizationException('Administrator access is required.');
    }
    final entry = _accounts.entries.firstWhere(
      (item) => item.value.user.id == userId,
    );
    final changed = AuthUser(
      id: entry.value.user.id,
      fullName: entry.value.user.fullName,
      email: entry.value.user.email,
      phoneNumber: entry.value.user.phoneNumber,
      role: role,
      status: entry.value.user.status,
    );
    _accounts[entry.key] = _FakeAccount(
      user: changed,
      password: entry.value.password,
    );
    for (final sessionToken in _sessions.keys.toList()) {
      if (_sessions[sessionToken]?.id == userId) {
        _sessions[sessionToken] = changed;
      }
    }
    return changed;
  }

  @override
  Future<AuthUser> getProfile(String token) async {
    final user = _sessions[token];
    if (user == null) {
      throw const AuthenticationException('Session is invalid.');
    }
    return user;
  }

  @override
  Future<AuthUser> updateProfile({
    required String token,
    required String fullName,
    required String phoneNumber,
    required String address,
  }) async {
    final user = await getProfile(token);
    final updated = _copyUser(
      user,
      fullName: fullName,
      phoneNumber: phoneNumber,
      address: address,
    );
    _replaceUser(updated);
    return updated;
  }

  @override
  Future<AuthUser> uploadProfilePhoto({
    required String token,
    required Uint8List bytes,
    required String contentType,
  }) async {
    final user = _copyUser(await getProfile(token), hasProfilePhoto: true);
    profilePhoto = bytes;
    _replaceUser(user);
    return user;
  }

  @override
  Future<Uint8List?> getProfilePhoto(String token) async {
    await getProfile(token);
    return profilePhoto;
  }

  AuthUser _copyUser(
    AuthUser user, {
    String? fullName,
    String? phoneNumber,
    String? address,
    bool? hasProfilePhoto,
  }) => AuthUser(
    id: user.id,
    fullName: fullName ?? user.fullName,
    email: user.email,
    phoneNumber: phoneNumber ?? user.phoneNumber,
    role: user.role,
    status: user.status,
    address: address ?? user.address,
    hasProfilePhoto: hasProfilePhoto ?? user.hasProfilePhoto,
  );

  void _replaceUser(AuthUser user) {
    final email = user.email.toLowerCase();
    final account = _accounts[email]!;
    _accounts[email] = _FakeAccount(user: user, password: account.password);
    for (final token in _sessions.keys.toList()) {
      if (_sessions[token]?.id == user.id) _sessions[token] = user;
    }
  }

  AuthSession _newSession(AuthUser user) {
    final token = 'test-session-${_sessions.length + 1}-${user.id}';
    _sessions[token] = user;
    return AuthSession(
      accessToken: token,
      expiresAt: sessionExpiresAt ?? DateTime.utc(2027),
      user: user,
    );
  }
}

final class MemoryProfileActivitySource implements ProfileActivitySource {
  MemoryProfileActivitySource({
    this.summary = const VolunteerActivitySummary(
      isLinkedToLocalData: false,
      totalAssignments: 0,
      completedDuties: 0,
      recentActivity: [],
    ),
  });

  final VolunteerActivitySummary summary;

  @override
  Future<VolunteerActivitySummary> load({
    required String authUserId,
    required String email,
  }) async => summary;
}

ProfileProvider createFakeProfileProvider({
  required AuthGateway gateway,
  ProfileActivitySource? activitySource,
}) => ProfileProvider(
  repository: ProfileRepository(
    gateway: gateway,
    activitySource: activitySource ?? MemoryProfileActivitySource(),
  ),
);

final class _FakeAccount {
  const _FakeAccount({required this.user, required this.password});

  final AuthUser user;
  final String password;
}

AuthRepository createFakeAuthRepository({
  FakeAuthGateway? gateway,
  MemoryAuthSessionStore? sessionStore,
}) => AuthRepository(
  gateway: gateway ?? FakeAuthGateway(),
  sessionStore: sessionStore ?? MemoryAuthSessionStore(),
);
