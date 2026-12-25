import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:sqflite/sqflite.dart';
import 'package:strayspark/core/errors/app_exception.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/models/user_role.dart';
import 'package:strayspark/services/auth_api_client.dart';
import 'package:strayspark/services/database_service.dart';
import 'package:strayspark/utils/validators.dart';

/// On-device SQLite implementation of [AuthGateway] used when no external
/// HTTPS auth server (`API_BASE_URL`) is configured.
///
/// Persists accounts in `users`, salted password hashes (`sha256$<salt>$<hash>`),
/// contact/photo data in `local_auth_profiles`, and expiring sessions in
/// `local_auth_sessions`.
final class LocalAuthGateway implements AuthGateway {
  LocalAuthGateway({
    required this.databaseService,
    this.sessionDuration = const Duration(days: 30),
  });

  final DatabaseService databaseService;
  final Duration sessionDuration;

  static final Random _random = Random.secure();

  @override
  Future<AuthSession> register({
    required String fullName,
    required String email,
    required String phoneNumber,
    required String password,
    required UserRole role,
  }) async {
    final trimmedName = fullName.trim();
    final trimmedEmail = email.trim();
    final trimmedPhone = phoneNumber.trim();
    if (!Validators.isNotBlank(trimmedName)) {
      throw const ValidationException('Enter your full name.');
    }
    if (!Validators.isValidEmail(trimmedEmail)) {
      throw const ValidationException('Enter a valid email address.');
    }
    if (!Validators.isValidPhoneNumber(trimmedPhone)) {
      throw const ValidationException('Enter a valid phone number.');
    }
    if (password.length < 8) {
      throw const ValidationException(
        'Password must be at least 8 characters long.',
      );
    }

    final db = await databaseService.database;
    final existingEmail = await db.query(
      'users',
      columns: ['id'],
      where: 'email = ? COLLATE NOCASE',
      whereArgs: [trimmedEmail],
      limit: 1,
    );
    if (existingEmail.isNotEmpty) {
      throw const ValidationException(
        'An account with this email address already exists.',
      );
    }
    final existingPhone = await db.query(
      'users',
      columns: ['id'],
      where: 'phone_number = ?',
      whereArgs: [trimmedPhone],
      limit: 1,
    );
    if (existingPhone.isNotEmpty) {
      throw const ValidationException(
        'An account with this phone number already exists.',
      );
    }

    final passwordHash = _hashPassword(password);
    return db.transaction((tx) async {
      final userId = await tx.insert('users', {
        'full_name': trimmedName,
        'email': trimmedEmail,
        'phone_number': trimmedPhone,
        'password_hash': passwordHash,
        'role': role.apiValue,
        'status': 'active',
      });
      await tx.insert('local_auth_profiles', {'user_id': userId});
      final authUserId = 'local-$userId';
      await tx.rawInsert(
        '''
        INSERT INTO auth_user_links (auth_user_id, local_user_id, normalized_email)
        VALUES (?, ?, ?)
        ON CONFLICT(auth_user_id) DO UPDATE SET
          local_user_id = excluded.local_user_id,
          normalized_email = excluded.normalized_email
        ''',
        [authUserId, userId, trimmedEmail.toLowerCase()],
      );
      return _createSession(tx, userId);
    });
  }

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    final trimmedEmail = email.trim();
    if (!Validators.isValidEmail(trimmedEmail) || password.isEmpty) {
      throw const AuthenticationException('Enter a valid email and password.');
    }
    final db = await databaseService.database;
    final rows = await db.query(
      'users',
      where: 'email = ? COLLATE NOCASE',
      whereArgs: [trimmedEmail],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const AuthenticationException('Incorrect email or password.');
    }
    final row = rows.single;
    final storedHash = row['password_hash']! as String;
    if (!_verifyPassword(password, storedHash)) {
      throw const AuthenticationException('Incorrect email or password.');
    }
    final status = row['status']! as String;
    if (status != 'active') {
      throw const AuthorizationException(
        'This account is not active. Contact an administrator.',
      );
    }
    final userId = row['id']! as int;
    return db.transaction((tx) async {
      await tx.rawInsert(
        '''
        INSERT INTO auth_user_links (auth_user_id, local_user_id, normalized_email)
        VALUES (?, ?, ?)
        ON CONFLICT(auth_user_id) DO UPDATE SET
          local_user_id = excluded.local_user_id,
          normalized_email = excluded.normalized_email
        ''',
        ['local-$userId', userId, trimmedEmail.toLowerCase()],
      );
      return _createSession(tx, userId);
    });
  }

  @override
  Future<AuthSession> restoreSession(String token) async {
    final db = await databaseService.database;
    final sessionRow = await _requireActiveSession(db, token);
    final userId = sessionRow['user_id']! as int;
    final expiresAt = DateTime.parse(sessionRow['expires_at']! as String).toUtc();
    final user = await _loadAuthUser(db, userId);
    return AuthSession(accessToken: token, expiresAt: expiresAt, user: user);
  }

  @override
  Future<void> logout(String token) async {
    final db = await databaseService.database;
    await db.delete(
      'local_auth_sessions',
      where: 'token = ?',
      whereArgs: [token],
    );
  }

  @override
  Future<void> requestPasswordRecovery(String email) async {
    if (!Validators.isValidEmail(email)) {
      throw const ValidationException('Enter a valid email address.');
    }
    throw const NetworkException(
      'Password recovery emails require a configured StraySpark auth server.',
    );
  }

  @override
  Future<void> resetPassword({
    required String code,
    required String newPassword,
  }) async {
    throw const NetworkException(
      'Password reset codes require a configured StraySpark auth server.',
    );
  }

  @override
  Future<AuthUser> assignRole({
    required String token,
    required String userId,
    required DashboardRole role,
  }) async {
    final db = await databaseService.database;
    final session = await _requireActiveSession(db, token);
    final actingUser = await _loadAuthUser(db, session['user_id']! as int);
    if (actingUser.role != DashboardRole.administrator) {
      throw const AuthorizationException(
        'Only administrators can change account roles.',
      );
    }
    final targetId = int.tryParse(userId.replaceFirst('local-', ''));
    if (targetId == null || targetId <= 0) {
      throw const ValidationException('Invalid user ID.');
    }
    final updated = await db.update(
      'users',
      {'role': _dbRole(role)},
      where: 'id = ?',
      whereArgs: [targetId],
    );
    if (updated == 0) {
      throw NotFoundException('Account not found.');
    }
    return _loadAuthUser(db, targetId);
  }

  @override
  Future<AuthUser> getProfile(String token) async {
    final db = await databaseService.database;
    final session = await _requireActiveSession(db, token);
    return _loadAuthUser(db, session['user_id']! as int);
  }

  @override
  Future<AuthUser> updateProfile({
    required String token,
    required String fullName,
    required String phoneNumber,
    required String address,
  }) async {
    final trimmedName = fullName.trim();
    final trimmedPhone = phoneNumber.trim();
    final trimmedAddress = address.trim();
    if (!Validators.isNotBlank(trimmedName)) {
      throw const ValidationException('Enter your full name.');
    }
    if (!Validators.isValidPhoneNumber(trimmedPhone)) {
      throw const ValidationException('Enter a valid phone number.');
    }

    final db = await databaseService.database;
    final session = await _requireActiveSession(db, token);
    final userId = session['user_id']! as int;
    final duplicatePhone = await db.query(
      'users',
      columns: ['id'],
      where: 'phone_number = ? AND id != ?',
      whereArgs: [trimmedPhone, userId],
      limit: 1,
    );
    if (duplicatePhone.isNotEmpty) {
      throw const ValidationException(
        'Another account is already using this phone number.',
      );
    }

    await db.transaction((tx) async {
      await tx.update(
        'users',
        {'full_name': trimmedName, 'phone_number': trimmedPhone},
        where: 'id = ?',
        whereArgs: [userId],
      );
      await tx.rawInsert(
        '''
        INSERT INTO local_auth_profiles (user_id, address)
        VALUES (?, ?)
        ON CONFLICT(user_id) DO UPDATE SET
          address = excluded.address,
          updated_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
        ''',
        [userId, trimmedAddress],
      );
    });
    return _loadAuthUser(db, userId);
  }

  @override
  Future<AuthUser> uploadProfilePhoto({
    required String token,
    required Uint8List bytes,
    required String contentType,
  }) async {
    if (bytes.isEmpty || bytes.length > 4 * 1024 * 1024) {
      throw const ValidationException('Profile photo must be 4 MB or smaller.');
    }
    final db = await databaseService.database;
    final session = await _requireActiveSession(db, token);
    final userId = session['user_id']! as int;
    await db.rawInsert(
      '''
      INSERT INTO local_auth_profiles (user_id, profile_photo, profile_photo_mime)
      VALUES (?, ?, ?)
      ON CONFLICT(user_id) DO UPDATE SET
        profile_photo = excluded.profile_photo,
        profile_photo_mime = excluded.profile_photo_mime,
        updated_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
      ''',
      [userId, bytes, contentType],
    );
    return _loadAuthUser(db, userId);
  }

  @override
  Future<Uint8List?> getProfilePhoto(String token) async {
    final db = await databaseService.database;
    final session = await _requireActiveSession(db, token);
    final userId = session['user_id']! as int;
    final rows = await db.query(
      'local_auth_profiles',
      columns: ['profile_photo'],
      where: 'user_id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final value = rows.single['profile_photo'];
    if (value == null) return null;
    if (value is Uint8List) return value;
    if (value is List<int>) return Uint8List.fromList(value);
    return null;
  }

  Future<AuthSession> _createSession(DatabaseExecutor db, int userId) async {
    final tokenBytes = List<int>.generate(32, (_) => _random.nextInt(256));
    final token = base64UrlEncode(tokenBytes);
    final expiresAt = DateTime.now().toUtc().add(sessionDuration);
    await db.insert('local_auth_sessions', {
      'token': token,
      'user_id': userId,
      'expires_at': expiresAt.toIso8601String(),
    });
    final user = await _loadAuthUser(db, userId);
    return AuthSession(accessToken: token, expiresAt: expiresAt, user: user);
  }

  Future<Map<String, Object?>> _requireActiveSession(
    DatabaseExecutor db,
    String token,
  ) async {
    final rows = await db.query(
      'local_auth_sessions',
      where: 'token = ?',
      whereArgs: [token],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const AuthenticationException('Your session has expired.');
    }
    final row = rows.single;
    final expiresAt = DateTime.parse(row['expires_at']! as String).toUtc();
    if (!expiresAt.isAfter(DateTime.now().toUtc())) {
      await db.delete(
        'local_auth_sessions',
        where: 'token = ?',
        whereArgs: [token],
      );
      throw const AuthenticationException('Your session has expired.');
    }
    return row;
  }

  Future<AuthUser> _loadAuthUser(DatabaseExecutor db, int userId) async {
    final rows = await db.rawQuery(
      '''
      SELECT users.*,
             COALESCE(profiles.address, '') AS address,
             CASE WHEN profiles.profile_photo IS NOT NULL THEN 1 ELSE 0 END AS has_photo
      FROM users
      LEFT JOIN local_auth_profiles AS profiles ON profiles.user_id = users.id
      WHERE users.id = ?
      LIMIT 1
      ''',
      [userId],
    );
    if (rows.isEmpty) {
      throw const AuthenticationException('Account not found.');
    }
    final row = rows.single;
    final rawRole = row['role']! as String;
    return AuthUser(
      id: 'local-$userId',
      fullName: row['full_name']! as String,
      email: row['email']! as String,
      phoneNumber: row['phone_number']! as String,
      role: switch (rawRole) {
        'administrator' => DashboardRole.administrator,
        'volunteer' || 'feeding_point_coordinator' => DashboardRole.volunteer,
        _ => DashboardRole.communityMember,
      },
      status: row['status']! as String,
      address: row['address'] as String? ?? '',
      hasProfilePhoto: (row['has_photo'] as int? ?? 0) == 1,
    );
  }

  String _dbRole(DashboardRole role) => switch (role) {
    DashboardRole.administrator => 'administrator',
    DashboardRole.volunteer => 'volunteer',
    DashboardRole.communityMember => 'community_member',
  };

  static String _hashPassword(String password) {
    final saltBytes = List<int>.generate(16, (_) => _random.nextInt(256));
    final salt = base64UrlEncode(saltBytes);
    final digest = _sha256Hex('$salt:$password');
    return 'sha256\$$salt\$$digest';
  }

  static bool _verifyPassword(String password, String storedHash) {
    final parts = storedHash.split('\$');
    if (parts.length != 3 || parts[0] != 'sha256') return false;
    final expected = parts[2];
    final actual = _sha256Hex('${parts[1]}:$password');
    if (actual.length != expected.length) return false;
    var diff = 0;
    for (var i = 0; i < actual.length; i++) {
      diff |= actual.codeUnitAt(i) ^ expected.codeUnitAt(i);
    }
    return diff == 0;
  }

  /// Pure-Dart FIPS 180-4 SHA-256 implementation (zero external packages).
  static String _sha256Hex(String input) {
    const k = <int>[
      0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1,
      0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
      0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786,
      0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
      0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147,
      0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
      0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b,
      0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
      0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a,
      0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
      0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
    ];
    final bytes = utf8.encode(input);
    final bitLen = bytes.length * 8;
    final paddedLen = ((bytes.length + 9 + 63) ~/ 64) * 64;
    final padded = Uint8List(paddedLen)..setAll(0, bytes);
    padded[bytes.length] = 0x80;
    final view = ByteData.sublistView(padded);
    view.setUint64(paddedLen - 8, bitLen, Endian.big);

    var h0 = 0x6a09e667;
    var h1 = 0xbb67ae85;
    var h2 = 0x3c6ef372;
    var h3 = 0xa54ff53a;
    var h4 = 0x510e527f;
    var h5 = 0x9b05688c;
    var h6 = 0x1f83d9ab;
    var h7 = 0x5be0cd19;

    final w = List<int>.filled(64, 0);
    int rotr(int x, int n) => ((x >> n) | (x << (32 - n))) & 0xffffffff;

    for (var offset = 0; offset < paddedLen; offset += 64) {
      for (var i = 0; i < 16; i++) {
        w[i] = view.getUint32(offset + i * 4, Endian.big);
      }
      for (var i = 16; i < 64; i++) {
        final s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >> 3);
        final s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >> 10);
        w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xffffffff;
      }

      var a = h0, b = h1, c = h2, d = h3;
      var e = h4, f = h5, g = h6, h = h7;

      for (var i = 0; i < 64; i++) {
        final s1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25);
        final ch = (e & f) ^ ((~e & 0xffffffff) & g);
        final temp1 = (h + s1 + ch + k[i] + w[i]) & 0xffffffff;
        final s0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22);
        final maj = (a & b) ^ (a & c) ^ (b & c);
        final temp2 = (s0 + maj) & 0xffffffff;
        h = g;
        g = f;
        f = e;
        e = (d + temp1) & 0xffffffff;
        d = c;
        c = b;
        b = a;
        a = (temp1 + temp2) & 0xffffffff;
      }

      h0 = (h0 + a) & 0xffffffff;
      h1 = (h1 + b) & 0xffffffff;
      h2 = (h2 + c) & 0xffffffff;
      h3 = (h3 + d) & 0xffffffff;
      h4 = (h4 + e) & 0xffffffff;
      h5 = (h5 + f) & 0xffffffff;
      h6 = (h6 + g) & 0xffffffff;
      h7 = (h7 + h) & 0xffffffff;
    }

    final out = StringBuffer();
    for (final v in [h0, h1, h2, h3, h4, h5, h6, h7]) {
      out.write(v.toRadixString(16).padLeft(8, '0'));
    }
    return out.toString();
  }
}
