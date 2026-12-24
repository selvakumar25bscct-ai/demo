import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:bcrypt/bcrypt.dart';
import 'package:crypto/crypto.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:sqlite3/sqlite3.dart';

abstract interface class PasswordResetMailer {
  Future<void> sendCode(String email, String code);
}

final class MailDeliveryException implements Exception {
  const MailDeliveryException();
}

final class AuthServer {
  AuthServer({
    required this.database,
    this.passwordResetMailer,
    this.sessionLifetime = const Duration(days: 7),
    this.resetCodeLifetime = const Duration(minutes: 30),
    DateTime Function()? clock,
    Random? random,
  }) : _clock = clock ?? DateTime.now,
       _random = random ?? Random.secure() {
    _createSchema();
  }

  static const Set<String> publicRoles = {'volunteer', 'community_member'};
  static const Set<String> roles = {
    'administrator',
    'volunteer',
    'community_member',
  };
  static const int _maximumRequestBytes = 16 * 1024;
  static const int _maximumProfilePhotoBytes = 4 * 1024 * 1024;
  static const int _bcryptRounds = 12;

  final Database database;
  final PasswordResetMailer? passwordResetMailer;
  final Duration sessionLifetime;
  final Duration resetCodeLifetime;
  final DateTime Function() _clock;
  final Random _random;

  late final Handler handler = _createHandler();

  Future<String> provisionAdministrator({
    required String fullName,
    required String email,
    required String phoneNumber,
    required String password,
  }) async {
    _validateAccount(fullName, email, phoneNumber, password);
    final normalizedEmail = email.trim().toLowerCase();
    if (_accountExists(normalizedEmail, phoneNumber.trim())) {
      throw const AuthServerException(
        409,
        'account_exists',
        'An account with this email or phone number already exists.',
      );
    }

    final id = _newToken().substring(0, 32);
    final passwordHash = await _hashPassword(password);
    database.execute(
      '''
      INSERT INTO auth_users
        (id, full_name, email, phone_number, password_hash, role)
      VALUES (?, ?, ?, ?, ?, 'administrator')
      ''',
      [id, fullName.trim(), normalizedEmail, phoneNumber.trim(), passwordHash],
    );
    return id;
  }

  Handler _createHandler() {
    final router = Router()
      ..get(
        '/health',
        (Request request) => _jsonResponse(200, {'status': 'ok'}),
      )
      ..get('/v1/auth/profile', (Request request) {
        return _handle(request, (_) async {
          final account = _requireAccount(request);
          return {'user': account.toJson()};
        });
      })
      ..patch('/v1/auth/profile', (Request request) {
        return _handle(request, (body) => _updateProfile(request, body));
      })
      ..get('/v1/auth/profile/photo', _downloadProfilePhoto)
      ..put('/v1/auth/profile/photo', _uploadProfilePhoto)
      ..post('/v1/auth/register', (Request request) {
        return _handle(request, (body) => _register(body));
      })
      ..post('/v1/auth/login', (Request request) {
        return _handle(request, (body) => _login(body));
      })
      ..post('/v1/auth/logout', (Request request) {
        return _handle(request, (_) => _logout(request));
      })
      ..get('/v1/auth/session', (Request request) {
        return _handle(request, (_) async {
          final account = _requireAccount(request);
          return {
            'user': account.toJson(),
            'expiresAt': account.expiresAt!.toIso8601String(),
          };
        });
      })
      ..post('/v1/auth/password/recovery', (Request request) {
        return _handle(request, (body) => _requestRecovery(body));
      })
      ..post('/v1/auth/password/reset', (Request request) {
        return _handle(request, (body) => _resetPassword(body));
      })
      ..patch('/v1/admin/users/<id>/role', (Request request) {
        return _handle(request, (body) => _changeRole(request, body));
      });

    return Pipeline().addHandler(router.call);
  }

  Future<Response> _handle(
    Request request,
    Future<Map<String, Object?>> Function(Map<String, Object?> body) action,
  ) async {
    try {
      final body = request.method == 'GET'
          ? <String, Object?>{}
          : await _body(request);
      return _jsonResponse(200, await action(body));
    } on AuthServerException catch (error) {
      return _authErrorResponse(error);
    } on FormatException {
      return _jsonResponse(400, {
        'error': 'invalid_request',
        'message': 'The request body is invalid.',
      });
    } on SqliteException catch (error) {
      if (error.resultCode == SqlError.SQLITE_CONSTRAINT) {
        return _jsonResponse(409, {
          'error': 'conflict',
          'message': 'The requested change conflicts with an existing record.',
        });
      }
      return _databaseErrorResponse();
    }
  }

  Future<Map<String, Object?>> _register(Map<String, Object?> body) async {
    final fullName = _string(body, 'fullName');
    final email = _string(body, 'email').trim().toLowerCase();
    final phoneNumber = _string(body, 'phoneNumber').trim();
    final password = _string(body, 'password');
    final role = _string(body, 'role');
    _validateAccount(fullName, email, phoneNumber, password);
    if (!publicRoles.contains(role)) {
      throw const AuthServerException(
        403,
        'role_not_assignable',
        'This role can only be assigned by an administrator.',
      );
    }
    if (_accountExists(email, phoneNumber)) {
      throw const AuthServerException(
        409,
        'account_exists',
        'An account with this email or phone number already exists.',
      );
    }

    final userId = _newToken().substring(0, 32);
    final passwordHash = await _hashPassword(password);
    database.execute(
      '''
      INSERT INTO auth_users
        (id, full_name, email, phone_number, password_hash, role)
      VALUES (?, ?, ?, ?, ?, ?)
      ''',
      [userId, fullName.trim(), email, phoneNumber, passwordHash, role],
    );
    return _newSession(userId);
  }

  Future<Map<String, Object?>> _login(Map<String, Object?> body) async {
    final email = _string(body, 'email').trim().toLowerCase();
    final password = _string(body, 'password');
    if (!_isEmail(email) ||
        password.isEmpty ||
        utf8.encode(password).length > 72) {
      throw const AuthServerException(
        401,
        'invalid_credentials',
        'Email or password is incorrect.',
      );
    }

    final rows = database.select(
      '''
      SELECT id, password_hash
      FROM auth_users
      WHERE email = ? COLLATE NOCASE AND status = 'active'
      ''',
      [email],
    );
    if (rows.isEmpty) {
      throw const AuthServerException(
        401,
        'invalid_credentials',
        'Email or password is incorrect.',
      );
    }

    final user = rows.first;
    if (!await _verifyPassword(password, user['password_hash'] as String)) {
      throw const AuthServerException(
        401,
        'invalid_credentials',
        'Email or password is incorrect.',
      );
    }
    return _newSession(user['id'] as String);
  }

  Future<Map<String, Object?>> _logout(Request request) async {
    final token = _bearerToken(request);
    if (token != null) {
      database.execute('DELETE FROM auth_sessions WHERE token_hash = ?', [
        _tokenHash(token),
      ]);
    }
    return {'signedOut': true};
  }

  Future<Map<String, Object?>> _requestRecovery(
    Map<String, Object?> body,
  ) async {
    final email = _string(body, 'email').trim().toLowerCase();
    if (!_isEmail(email)) {
      throw const AuthServerException(
        400,
        'invalid_email',
        'Enter a valid email address.',
      );
    }
    final resetMailer = passwordResetMailer;
    if (resetMailer == null) {
      throw const AuthServerException(
        503,
        'recovery_unavailable',
        'Password recovery is not configured on this server.',
      );
    }

    final users = database.select(
      "SELECT id FROM auth_users WHERE email = ? COLLATE NOCASE AND status = 'active'",
      [email],
    );
    if (users.isNotEmpty) {
      final userId = users.first['id'] as String;
      final code = _newToken();
      final expiresAt = _clock().toUtc().add(resetCodeLifetime);
      database.execute('DELETE FROM auth_password_resets WHERE user_id = ?', [
        userId,
      ]);
      database.execute(
        '''
        INSERT INTO auth_password_resets (token_hash, user_id, expires_at)
        VALUES (?, ?, ?)
        ''',
        [_tokenHash(code), userId, expiresAt.millisecondsSinceEpoch],
      );
      try {
        await resetMailer.sendCode(email, code);
      } on MailDeliveryException {
        database.execute(
          'DELETE FROM auth_password_resets WHERE token_hash = ?',
          [_tokenHash(code)],
        );
        stderr.writeln('Unable to deliver a password recovery email.');
      }
    }

    return {
      'message': 'If an active account matches that email, a recovery code has been sent.',
    };
  }

  Future<Map<String, Object?>> _resetPassword(Map<String, Object?> body) async {
    final code = _string(body, 'code').trim();
    final newPassword = _string(body, 'newPassword');
    _validatePassword(newPassword);
    if (code.length != 64 || !RegExp(r'^[a-f0-9]+$').hasMatch(code)) {
      throw const AuthServerException(
        400,
        'invalid_reset_code',
        'The recovery code is invalid or expired.',
      );
    }
    final codeHash = _tokenHash(code);
    final rows = database.select(
      '''
      SELECT user_id
      FROM auth_password_resets
      WHERE token_hash = ? AND expires_at > ?
      ''',
      [codeHash, _clock().toUtc().millisecondsSinceEpoch],
    );
    if (rows.isEmpty) {
      throw const AuthServerException(
        400,
        'invalid_reset_code',
        'The recovery code is invalid or expired.',
      );
    }

    final passwordHash = await _hashPassword(newPassword);
    final userId = rows.first['user_id'] as String;
    database.execute('BEGIN IMMEDIATE');
    try {
      final stillValid = database.select(
        '''
        SELECT 1 FROM auth_password_resets
        WHERE token_hash = ? AND expires_at > ?
        ''',
        [codeHash, _clock().toUtc().millisecondsSinceEpoch],
      );
      if (stillValid.isEmpty) {
        database.execute('ROLLBACK');
        throw const AuthServerException(
          400,
          'invalid_reset_code',
          'The recovery code is invalid or expired.',
        );
      }
      database.execute(
        '''
        UPDATE auth_users SET password_hash = ?, updated_at = ?
        WHERE id = ?
        ''',
        [passwordHash, _clock().toUtc().toIso8601String(), userId],
      );
      database.execute('DELETE FROM auth_password_resets WHERE user_id = ?', [
        userId,
      ]);
      database.execute('DELETE FROM auth_sessions WHERE user_id = ?', [userId]);
      database.execute('COMMIT');
    } on AuthServerException {
      rethrow;
    } on SqliteException {
      database.execute('ROLLBACK');
      rethrow;
    }
    return {
      'message': 'Password reset complete. Sign in with your new password.',
    };
  }

  Future<Map<String, Object?>> _updateProfile(
    Request request,
    Map<String, Object?> body,
  ) async {
    final account = _requireAccount(request);
    if (body.length != 3 ||
        !body.containsKey('fullName') ||
        !body.containsKey('phoneNumber') ||
        !body.containsKey('address')) {
      throw const AuthServerException(
        400,
        'invalid_profile',
        'Only name, phone number, and address can be updated here.',
      );
    }

    final fullName = _string(body, 'fullName').trim();
    final phoneNumber = _string(body, 'phoneNumber').trim();
    final address = _string(body, 'address').trim();
    if (fullName.isEmpty || fullName.length > 120) {
      throw const AuthServerException(
        400,
        'invalid_name',
        'Enter a name of no more than 120 characters.',
      );
    }
    _validatePhoneNumber(phoneNumber);
    if (address.length > 500) {
      throw const AuthServerException(
        400,
        'invalid_address',
        'Address must be no more than 500 characters.',
      );
    }

    database.execute(
      'UPDATE auth_users SET full_name = ?, phone_number = ?, address = ?, '
      'updated_at = ? '
      'WHERE id = ?',
      [
        fullName,
        phoneNumber,
        address,
        _clock().toUtc().toIso8601String(),
        account.id,
      ],
    );
    return {'user': _findAccount(account.id)!.toJson()};
  }

  Future<Response> _downloadProfilePhoto(Request request) async {
    try {
      final account = _requireAccount(request);
      final rows = database.select(
        '''
        SELECT profile_photo_data, profile_photo_mime_type
        FROM auth_users WHERE id = ?
        ''',
        [account.id],
      );
      final photo = rows.single;
      final data = photo['profile_photo_data'];
      final mimeType = photo['profile_photo_mime_type'];
      if (data is! Uint8List || mimeType is! String) {
        throw const AuthServerException(
          404,
          'profile_photo_not_found',
          'No profile photo has been uploaded.',
        );
      }
      return Response.ok(
        data,
        headers: {
          'cache-control': 'no-store',
          'content-type': mimeType,
          'x-content-type-options': 'nosniff',
        },
      );
    } on AuthServerException catch (error) {
      return _authErrorResponse(error);
    } on SqliteException {
      return _databaseErrorResponse();
    }
  }

  Future<Response> _uploadProfilePhoto(Request request) async {
    try {
      final account = _requireAccount(request);
      final mimeType = request.headers['content-type']
          ?.split(';')
          .first
          .trim()
          .toLowerCase();
      if (mimeType != 'image/jpeg' &&
          mimeType != 'image/png' &&
          mimeType != 'image/webp') {
        throw const AuthServerException(
          415,
          'unsupported_photo_type',
          'Upload a JPEG, PNG, or WebP image.',
        );
      }
      final photo = await _readProfilePhoto(request);
      if (!_matchesImageType(photo, mimeType!)) {
        throw const AuthServerException(
          400,
          'invalid_photo',
          'The uploaded file is not a valid image of the declared type.',
        );
      }
      database.execute(
        '''
        UPDATE auth_users
        SET profile_photo_data = ?, profile_photo_mime_type = ?, updated_at = ?
        WHERE id = ?
        ''',
        [photo, mimeType, _clock().toUtc().toIso8601String(), account.id],
      );
      return _jsonResponse(200, {'user': _findAccount(account.id)!.toJson()});
    } on AuthServerException catch (error) {
      return _authErrorResponse(error);
    } on SqliteException {
      return _databaseErrorResponse();
    }
  }

  Future<Map<String, Object?>> _changeRole(
    Request request,
    Map<String, Object?> body,
  ) async {
    final actor = _requireAccount(request);
    if (actor.role != 'administrator') {
      throw const AuthServerException(
        403,
        'forbidden',
        'Administrator access is required.',
      );
    }

    final targetUserId = request.params['id'];
    if (targetUserId == null || targetUserId.isEmpty) {
      throw const AuthServerException(
        400,
        'invalid_id',
        'A user ID is required.',
      );
    }
    final role = _string(body, 'role');
    if (!roles.contains(role)) {
      throw const AuthServerException(
        400,
        'invalid_role',
        'Choose a supported role.',
      );
    }
    final target = database.select(
      'SELECT id, role FROM auth_users WHERE id = ?',
      [targetUserId],
    );
    if (target.isEmpty) {
      throw const AuthServerException(404, 'not_found', 'User not found.');
    }
    if (target.first['role'] == 'administrator' && role != 'administrator') {
      final activeAdmins =
          database
                  .select(
                    "SELECT COUNT(*) AS count FROM auth_users WHERE role = 'administrator' AND status = 'active'",
                  )
                  .first['count']
              as int;
      if (activeAdmins <= 1) {
        throw const AuthServerException(
          409,
          'last_administrator',
          'The last active administrator cannot be demoted.',
        );
      }
    }
    database.execute(
      'UPDATE auth_users SET role = ?, updated_at = ? WHERE id = ?',
      [role, _clock().toUtc().toIso8601String(), targetUserId],
    );
    return {'user': _findAccount(targetUserId)!.toJson()};
  }

  Map<String, Object?> _newSession(String userId) {
    final token = _newToken();
    final expiryMilliseconds = _clock()
        .toUtc()
        .add(sessionLifetime)
        .millisecondsSinceEpoch;
    final expiresAt = DateTime.fromMillisecondsSinceEpoch(
      expiryMilliseconds,
      isUtc: true,
    );
    database.execute(
      '''
      INSERT INTO auth_sessions (token_hash, user_id, expires_at)
      VALUES (?, ?, ?)
      ''',
      [_tokenHash(token), userId, expiryMilliseconds],
    );
    return {
      'accessToken': token,
      'expiresAt': expiresAt.toIso8601String(),
      'user': _findAccount(userId)!.toJson(),
    };
  }

  AuthAccount _requireAccount(Request request) {
    final token = _bearerToken(request);
    if (token == null) {
      throw const AuthServerException(
        401,
        'unauthenticated',
        'Sign in is required.',
      );
    }
    final rows = database.select(
      '''
      SELECT users.id, users.full_name, users.email, users.phone_number,
             users.role, users.status, users.address,
             users.profile_photo_data IS NOT NULL AS has_profile_photo,
             sessions.expires_at
      FROM auth_sessions AS sessions
      JOIN auth_users AS users ON users.id = sessions.user_id
      WHERE sessions.token_hash = ? AND sessions.expires_at > ?
            AND users.status = 'active'
      ''',
      [_tokenHash(token), _clock().toUtc().millisecondsSinceEpoch],
    );
    if (rows.isEmpty) {
      throw const AuthServerException(
        401,
        'unauthenticated',
        'Your session is invalid or expired. Sign in again.',
      );
    }
    return AuthAccount.fromRow(rows.first);
  }

  AuthAccount? _findAccount(String id) {
    final rows = database.select(
      '''
      SELECT id, full_name, email, phone_number, role, status, address,
             profile_photo_data IS NOT NULL AS has_profile_photo
      FROM auth_users WHERE id = ?
      ''',
      [id],
    );
    return rows.isEmpty ? null : AuthAccount.fromRow(rows.first);
  }

  bool _accountExists(String email, String phoneNumber) => database
      .select(
        '''
        SELECT 1 FROM auth_users
        WHERE email = ? COLLATE NOCASE OR phone_number = ?
        LIMIT 1
        ''',
        [email, phoneNumber],
      )
      .isNotEmpty;

  void _createSchema() {
    database.execute('PRAGMA foreign_keys = ON');
    database.execute('PRAGMA busy_timeout = 5000');
    database.execute('''
      CREATE TABLE IF NOT EXISTS auth_users (
        id TEXT PRIMARY KEY NOT NULL,
        full_name TEXT NOT NULL CHECK (length(trim(full_name)) > 0),
        email TEXT NOT NULL COLLATE NOCASE UNIQUE,
        phone_number TEXT NOT NULL UNIQUE,
        address TEXT NOT NULL DEFAULT '',
        profile_photo_data BLOB,
        profile_photo_mime_type TEXT,
        password_hash TEXT NOT NULL,
        role TEXT NOT NULL CHECK (role IN (
          'administrator', 'volunteer', 'community_member'
        )),
        status TEXT NOT NULL DEFAULT 'active'
          CHECK (status IN ('active', 'suspended')),
        created_at TEXT NOT NULL DEFAULT
          (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
        updated_at TEXT NOT NULL DEFAULT
          (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
      )
    ''');
    _ensureColumn('address', "TEXT NOT NULL DEFAULT ''");
    _ensureColumn('profile_photo_data', 'BLOB');
    _ensureColumn('profile_photo_mime_type', 'TEXT');
    database.execute('''
      CREATE TABLE IF NOT EXISTS auth_sessions (
        token_hash TEXT PRIMARY KEY NOT NULL,
        user_id TEXT NOT NULL REFERENCES auth_users(id) ON DELETE CASCADE,
        expires_at INTEGER NOT NULL,
        created_at TEXT NOT NULL DEFAULT
          (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
      )
    ''');
    database.execute('''
      CREATE TABLE IF NOT EXISTS auth_password_resets (
        token_hash TEXT PRIMARY KEY NOT NULL,
        user_id TEXT NOT NULL REFERENCES auth_users(id) ON DELETE CASCADE,
        expires_at INTEGER NOT NULL,
        created_at TEXT NOT NULL DEFAULT
          (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
      )
    ''');
    database.execute(
      'CREATE INDEX IF NOT EXISTS idx_auth_sessions_expiry ON auth_sessions(expires_at)',
    );
    database.execute(
      'CREATE INDEX IF NOT EXISTS idx_auth_resets_expiry ON auth_password_resets(expires_at)',
    );
  }

  void _ensureColumn(String name, String declaration) {
    final columns = database.select('PRAGMA table_info(auth_users)');
    if (columns.any((column) => column['name'] == name)) return;
    database.execute('ALTER TABLE auth_users ADD COLUMN $name $declaration');
  }

  Future<Map<String, Object?>> _body(Request request) async {
    final chunks = <List<int>>[];
    var length = 0;
    await for (final chunk in request.read()) {
      length += chunk.length;
      if (length > _maximumRequestBytes) {
        throw const AuthServerException(
          413,
          'request_too_large',
          'The request is too large.',
        );
      }

      chunks.add(chunk);
    }
    if (length == 0) return {};
    final decoded = jsonDecode(
      utf8.decode(chunks.expand((chunk) => chunk).toList()),
    );
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Expected a JSON object.');
    }
    return decoded;
  }

  Future<Uint8List> _readProfilePhoto(Request request) async {
    final bytes = BytesBuilder(copy: false);
    var length = 0;
    await for (final chunk in request.read()) {
      length += chunk.length;
      if (length > _maximumProfilePhotoBytes) {
        throw const AuthServerException(
          413,
          'profile_photo_too_large',
          'Profile photos must be 4 MB or smaller.',
        );
      }
      bytes.add(chunk);
    }
    if (length == 0) {
      throw const AuthServerException(
        400,
        'empty_profile_photo',
        'Choose an image to upload.',
      );
    }
    return bytes.takeBytes();
  }

  bool _matchesImageType(Uint8List bytes, String mimeType) {
    if (mimeType == 'image/jpeg') {
      return bytes.length >= 3 &&
          bytes[0] == 0xff &&
          bytes[1] == 0xd8 &&
          bytes[2] == 0xff;
    }
    if (mimeType == 'image/png') {
      return bytes.length >= 8 &&
          bytes[0] == 0x89 &&
          bytes[1] == 0x50 &&
          bytes[2] == 0x4e &&
          bytes[3] == 0x47 &&
          bytes[4] == 0x0d &&
          bytes[5] == 0x0a &&
          bytes[6] == 0x1a &&
          bytes[7] == 0x0a;
    }
    return bytes.length >= 12 &&
        String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
        String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP';
  }

  String _string(Map<String, Object?> body, String key) {
    final value = body[key];
    if (value is String) return value;
    throw AuthServerException(
      400,
      'invalid_request',
      'The $key field is required.',
    );
  }

  void _validateAccount(
    String fullName,
    String email,
    String phoneNumber,
    String password,
  ) {
    if (fullName.trim().isEmpty || fullName.trim().length > 120) {
      throw const AuthServerException(
        400,
        'invalid_name',
        'Enter a valid name.',
      );
    }
    if (!_isEmail(email)) {
      throw const AuthServerException(
        400,
        'invalid_email',
        'Enter a valid email address.',
      );
    }
    _validatePhoneNumber(phoneNumber);
    _validatePassword(password);
  }

  void _validatePhoneNumber(String phoneNumber) {
    final digits = phoneNumber.replaceAll(RegExp(r'\D'), '');
    if (!RegExp(r'^\+?[0-9()\s.-]+$').hasMatch(phoneNumber.trim()) ||
        digits.length < 7 ||
        digits.length > 15) {
      throw const AuthServerException(
        400,
        'invalid_phone',
        'Enter a valid phone number.',
      );
    }
  }

  void _validatePassword(String password) {
    final bytes = utf8.encode(password).length;
    if (password.length < 8 || bytes > 72) {
      throw const AuthServerException(
        400,
        'invalid_password',
        'Use a password of at least 8 characters and no more than 72 bytes.',
      );
    }
  }

  bool _isEmail(String email) =>
      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email);

  Future<String> _hashPassword(String password) => Isolate.run(() {
    final salt = BCrypt.gensalt(logRounds: _bcryptRounds);
    return BCrypt.hashpw(password, salt);
  });

  Future<bool> _verifyPassword(String password, String hash) =>
      Isolate.run(() => BCrypt.checkpw(password, hash));

  String _newToken() => List<int>.generate(
    32,
    (_) => _random.nextInt(256),
  ).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();

  String _tokenHash(String token) =>
      sha256.convert(utf8.encode(token)).toString();

  String? _bearerToken(Request request) {
    final header = request.headers['authorization'];
    if (header == null || !header.startsWith('Bearer ')) return null;
    final token = header.substring(7).trim();
    return token.isEmpty ? null : token;
  }
}

final class AuthAccount {
  const AuthAccount({
    required this.id,
    required this.fullName,
    required this.email,
    required this.phoneNumber,
    required this.role,
    required this.status,
    required this.address,
    required this.hasProfilePhoto,
    this.expiresAt,
  });

  final String id;
  final String fullName;
  final String email;
  final String phoneNumber;
  final String role;
  final String status;
  final String address;
  final bool hasProfilePhoto;
  final DateTime? expiresAt;

  factory AuthAccount.fromRow(Row row) => AuthAccount(
    id: row['id'] as String,
    fullName: row['full_name'] as String,
    email: row['email'] as String,
    phoneNumber: row['phone_number'] as String,
    role: row['role'] as String,
    status: row['status'] as String,
    address: row['address'] as String,
    hasProfilePhoto: row['has_profile_photo'] == 1,
    expiresAt: row['expires_at'] is int
        ? DateTime.fromMillisecondsSinceEpoch(
            row['expires_at'] as int,
            isUtc: true,
          )
        : null,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'fullName': fullName,
    'email': email,
    'phoneNumber': phoneNumber,
    'role': role,
    'status': status,
    'address': address,
    'hasProfilePhoto': hasProfilePhoto,
    if (expiresAt != null) 'expiresAt': expiresAt!.toIso8601String(),
  };
}

final class AuthServerException implements Exception {
  const AuthServerException(this.statusCode, this.code, this.message);

  final int statusCode;
  final String code;
  final String message;
}

Response _jsonResponse(int statusCode, Map<String, Object?> body) => Response(
  statusCode,
  body: jsonEncode(body),
  headers: const {
    'cache-control': 'no-store',
    'content-type': 'application/json; charset=utf-8',
    'x-content-type-options': 'nosniff',
  },
);

Response _authErrorResponse(AuthServerException error) => _jsonResponse(
  error.statusCode,
  {'error': error.code, 'message': error.message},
);

Response _databaseErrorResponse() {
  stderr.writeln('Authentication database operation failed.');
  return _jsonResponse(500, {
    'error': 'server_error',
    'message': 'The request could not be completed.',
  });
}
