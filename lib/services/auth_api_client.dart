import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:strayspark/core/errors/app_exception.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/models/user_role.dart';

abstract interface class AuthGateway {
  Future<AuthSession> register({
    required String fullName,
    required String email,
    required String phoneNumber,
    required String password,
    required UserRole role,
  });

  Future<AuthSession> login({required String email, required String password});

  Future<AuthSession> restoreSession(String token);

  Future<void> logout(String token);

  Future<void> requestPasswordRecovery(String email);

  Future<void> resetPassword({
    required String code,
    required String newPassword,
  });

  Future<AuthUser> assignRole({
    required String token,
    required String userId,
    required DashboardRole role,
  });

  Future<AuthUser> getProfile(String token);

  Future<AuthUser> updateProfile({
    required String token,
    required String fullName,
    required String phoneNumber,
    required String address,
  });

  Future<AuthUser> uploadProfilePhoto({
    required String token,
    required Uint8List bytes,
    required String contentType,
  });

  Future<Uint8List?> getProfilePhoto(String token);
}

final class AuthApiClient implements AuthGateway {
  AuthApiClient({
    required String baseUrl,
    required this.requireHttps,
    http.Client? client,
  }) : _baseUri = Uri.tryParse(baseUrl.trim()),
       _client = client ?? http.Client();

  final Uri? _baseUri;
  final bool requireHttps;
  final http.Client _client;

  void close() => _client.close();

  @override
  Future<AuthSession> register({
    required String fullName,
    required String email,
    required String phoneNumber,
    required String password,
    required UserRole role,
  }) async {
    final response = await _request(
      'POST',
      '/v1/auth/register',
      body: {
        'fullName': fullName,
        'email': email,
        'phoneNumber': phoneNumber,
        'password': password,
        'role': role.apiValue,
      },
    );
    return AuthSession.fromJson(response);
  }

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    final response = await _request(
      'POST',
      '/v1/auth/login',
      body: {'email': email, 'password': password},
    );
    return AuthSession.fromJson(response);
  }

  @override
  Future<AuthSession> restoreSession(String token) async {
    final response = await _request('GET', '/v1/auth/session', token: token);
    final expiresAt = response['expiresAt'];
    if (expiresAt is! String) {
      throw const UnexpectedException(
        'Authentication server returned an invalid session.',
      );
    }
    return AuthSession(
      accessToken: token,
      expiresAt: DateTime.parse(expiresAt).toUtc(),
      user: AuthUser.fromJson(_requiredObject(response, 'user')),
    );
  }

  @override
  Future<void> logout(String token) async {
    await _request('POST', '/v1/auth/logout', token: token);
  }

  @override
  Future<void> requestPasswordRecovery(String email) async {
    await _request(
      'POST',
      '/v1/auth/password/recovery',
      body: {'email': email},
    );
  }

  @override
  Future<void> resetPassword({
    required String code,
    required String newPassword,
  }) async {
    await _request(
      'POST',
      '/v1/auth/password/reset',
      body: {'code': code, 'newPassword': newPassword},
    );
  }

  @override
  Future<AuthUser> assignRole({
    required String token,
    required String userId,
    required DashboardRole role,
  }) async {
    final response = await _request(
      'PATCH',
      '/v1/admin/users/${Uri.encodeComponent(userId)}/role',
      token: token,
      body: {'role': _roleName(role)},
    );
    return AuthUser.fromJson(_requiredObject(response, 'user'));
  }

  @override
  Future<AuthUser> getProfile(String token) async {
    final response = await _request('GET', '/v1/auth/profile', token: token);
    return AuthUser.fromJson(_requiredObject(response, 'user'));
  }

  @override
  Future<AuthUser> updateProfile({
    required String token,
    required String fullName,
    required String phoneNumber,
    required String address,
  }) async {
    final response = await _request(
      'PATCH',
      '/v1/auth/profile',
      token: token,
      body: {
        'fullName': fullName,
        'phoneNumber': phoneNumber,
        'address': address,
      },
    );
    return AuthUser.fromJson(_requiredObject(response, 'user'));
  }

  @override
  Future<AuthUser> uploadProfilePhoto({
    required String token,
    required Uint8List bytes,
    required String contentType,
  }) async {
    final response = await _requestRaw(
      'PUT',
      '/v1/auth/profile/photo',
      token: token,
      bytes: bytes,
      contentType: contentType,
    );
    final decoded = _decode(response.body);
    return AuthUser.fromJson(_requiredObject(decoded, 'user'));
  }

  @override
  Future<Uint8List?> getProfilePhoto(String token) async {
    try {
      final response = await _requestRaw(
        'GET',
        '/v1/auth/profile/photo',
        token: token,
      );
      return Uint8List.fromList(response.bodyBytes);
    } on NotFoundException {
      return null;
    }
  }

  Future<Map<String, Object?>> _request(
    String method,
    String path, {
    String? token,
    Map<String, Object?>? body,
  }) async {
    final response = await _requestRaw(method, path, token: token, body: body);
    final decoded = response.body.isEmpty
        ? <String, Object?>{}
        : _decode(response.body);
    return decoded;
  }

  Future<http.Response> _requestRaw(
    String method,
    String path, {
    String? token,
    Map<String, Object?>? body,
    Uint8List? bytes,
    String? contentType,
  }) async {
    final request = http.Request(method, _validatedBaseUri().resolve(path))
      ..headers['accept'] = 'application/json';
    if (body != null) {
      request.headers['content-type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    if (bytes != null) {
      request.headers['content-type'] = contentType!;
      request.bodyBytes = bytes;
    }
    if (token != null) {
      request.headers['authorization'] = 'Bearer $token';
    }

    late final http.Response response;
    try {
      response = await http.Response.fromStream(await _client.send(request));
    } on http.ClientException catch (error, stackTrace) {
      throw NetworkException(
        'Unable to reach the authentication server.',
        cause: error,
        stackTrace: stackTrace,
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _throwHttpError(response);
    }
    return response;
  }

  Uri _validatedBaseUri() {
    final baseUri = _baseUri;
    if (baseUri == null ||
        !baseUri.hasAuthority ||
        (baseUri.scheme != 'https' && baseUri.scheme != 'http') ||
        baseUri.host.isEmpty ||
        (requireHttps && baseUri.scheme != 'https')) {
      throw const NetworkException(
        'Authentication server URL is missing or is not secure.',
      );
    }
    return baseUri;
  }

  Never _throwHttpError(http.Response response) {
    final decoded = response.body.isEmpty
        ? <String, Object?>{}
        : _decode(response.body);
    final message = decoded['message'] is String
        ? decoded['message']! as String
        : 'The authentication request could not be completed.';
    switch (response.statusCode) {
      case 400:
      case 409:
      case 413:
      case 415:
        throw ValidationException(message);
      case 401:
        throw AuthenticationException(message);
      case 403:
        throw AuthorizationException(message);
      case 404:
        throw NotFoundException(message);
      case 429:
      case 500:
      case 503:
        throw NetworkException(message);
      default:
        throw UnexpectedException(
          'Authentication server returned status ${response.statusCode}.',
        );
    }
  }

  Map<String, Object?> _decode(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, Object?>) return decoded;
    } on FormatException catch (error, stackTrace) {
      throw UnexpectedException(
        'Authentication server returned invalid JSON.',
        cause: error,
        stackTrace: stackTrace,
      );
    }
    throw const UnexpectedException(
      'Authentication server returned an invalid response.',
    );
  }

  Map<String, Object?> _requiredObject(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value is Map<String, Object?>) return value;
    throw const UnexpectedException(
      'Authentication server returned an invalid account.',
    );
  }

  String _roleName(DashboardRole role) => switch (role) {
    DashboardRole.administrator => 'administrator',
    DashboardRole.volunteer => 'volunteer',
    DashboardRole.communityMember => 'community_member',
  };
}
