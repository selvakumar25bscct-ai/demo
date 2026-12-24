import 'dart:convert';

import 'package:shelf/shelf.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:strayspark_auth_server/auth_server.dart';
import 'package:test/test.dart';

void main() {
  group('AuthServer', () {
    late Database database;
    late _RecordingMailer mailer;
    late AuthServer server;

    setUp(() {
      database = sqlite3.openInMemory();
      mailer = _RecordingMailer();
      server = AuthServer(database: database, passwordResetMailer: mailer);
    });

    tearDown(() => database.close());

    test('registers, logs in, restores, and revokes a session', () async {
      final registered = await _call(
        server,
        'POST',
        '/v1/auth/register',
        body: _registration(),
      );
      expect(registered.statusCode, 200);
      final session = await _json(registered);
      final token = session['accessToken']! as String;
      final user = session['user']! as Map<String, dynamic>;
      expect(user['role'], 'volunteer');
      expect(session['expiresAt'], isA<String>());
      expect(session, isNot(contains('password')));

      final stored =
          database.select('SELECT password_hash FROM auth_users WHERE id = ?', [
                user['id'],
              ]).first['password_hash']
              as String;
      expect(stored, startsWith(r'$2'));
      expect(stored, isNot('safePass8'));

      final restored = await _call(
        server,
        'GET',
        '/v1/auth/session',
        token: token,
      );
      expect(restored.statusCode, 200);
      final restoredJson = await _json(restored);
      expect((restoredJson['user'] as Map<String, dynamic>)['id'], user['id']);
      expect(restoredJson['expiresAt'], session['expiresAt']);

      final login = await _call(
        server,
        'POST',
        '/v1/auth/login',
        body: {'email': 'CARE@example.org', 'password': 'safePass8'},
      );
      expect(login.statusCode, 200);
      final loggedInToken = (await _json(login))['accessToken']! as String;

      final invalidLogin = await _call(
        server,
        'POST',
        '/v1/auth/login',
        body: {'email': 'care@example.org', 'password': 'wrongPass8'},
      );
      expect(invalidLogin.statusCode, 401);
      expect(
        await _json(invalidLogin),
        await _json(
          await _call(
            server,
            'POST',
            '/v1/auth/login',
            body: {'email': 'missing@example.org', 'password': 'wrongPass8'},
          ),
        ),
      );

      final logout = await _call(
        server,
        'POST',
        '/v1/auth/logout',
        token: loggedInToken,
      );
      expect(logout.statusCode, 200);
      final afterLogout = await _call(
        server,
        'GET',
        '/v1/auth/session',
        token: loggedInToken,
      );
      expect(afterLogout.statusCode, 401);
    });

    test(
      'password recovery is private, expires, and revokes old sessions',
      () async {
        final registration = await _call(
          server,
          'POST',
          '/v1/auth/register',
          body: _registration(),
        );
        final session = await _json(registration);
        final oldToken = session['accessToken']! as String;

        final unknownEmail = await _call(
          server,
          'POST',
          '/v1/auth/password/recovery',
          body: {'email': 'unknown@example.org'},
        );
        final knownEmail = await _call(
          server,
          'POST',
          '/v1/auth/password/recovery',
          body: {'email': 'care@example.org'},
        );
        expect(unknownEmail.statusCode, 200);
        expect(knownEmail.statusCode, 200);
        final unknownBody = await unknownEmail.readAsString();
        final knownBody = await knownEmail.readAsString();
        expect(jsonDecode(unknownBody), jsonDecode(knownBody));
        expect(mailer.codes, hasLength(1));
        final code = mailer.codes.single;
        expect(knownBody.contains(code), isFalse);

        final reset = await _call(
          server,
          'POST',
          '/v1/auth/password/reset',
          body: {'code': code, 'newPassword': 'newSafePass9'},
        );
        expect(reset.statusCode, 200);
        expect(
          (await _call(
            server,
            'GET',
            '/v1/auth/session',
            token: oldToken,
          )).statusCode,
          401,
        );
        expect(
          (await _call(
            server,
            'POST',
            '/v1/auth/login',
            body: {'email': 'care@example.org', 'password': 'safePass8'},
          )).statusCode,
          401,
        );
        expect(
          (await _call(
            server,
            'POST',
            '/v1/auth/login',
            body: {'email': 'care@example.org', 'password': 'newSafePass9'},
          )).statusCode,
          200,
        );
        expect(
          (await _call(
            server,
            'POST',
            '/v1/auth/password/reset',
            body: {'code': code, 'newPassword': 'thirdSafePass9'},
          )).statusCode,
          400,
        );
      },
    );

    test('only administrators can assign roles and public signup cannot create one', () async {
      final volunteerResponse = await _call(
        server,
        'POST',
        '/v1/auth/register',
        body: _registration(),
      );
      final volunteerSession = await _json(volunteerResponse);
      final volunteer = volunteerSession['user'] as Map<String, dynamic>;
      final volunteerToken = volunteerSession['accessToken']! as String;
      final forbidden = await _call(
        server,
        'PATCH',
        '/v1/admin/users/${volunteer['id']}/role',
        token: volunteerToken,
        body: {'role': 'administrator'},
      );
      expect(forbidden.statusCode, 403);

      final selfPromotion = await _call(
        server,
        'POST',
        '/v1/auth/register',
        body: {
          ..._registration(),
          'email': 'admin@example.org',
          'role': 'administrator',
        },
      );
      expect(selfPromotion.statusCode, 403);

      final adminId = await server.provisionAdministrator(
        fullName: 'Trusted Admin',
        email: 'admin@example.org',
        phoneNumber: '+15550000002',
        password: 'secureAdmin9',
      );
      final adminLogin = await _call(
        server,
        'POST',
        '/v1/auth/login',
        body: {'email': 'admin@example.org', 'password': 'secureAdmin9'},
      );
      final adminToken = (await _json(adminLogin))['accessToken']! as String;
      final assigned = await _call(
        server,
        'PATCH',
        '/v1/admin/users/${volunteer['id']}/role',
        token: adminToken,
        body: {'role': 'community_member'},
      );
      expect(assigned.statusCode, 200);
      expect(
        ((await _json(assigned))['user'] as Map<String, dynamic>)['role'],
        'community_member',
      );

      final lastAdminDemotion = await _call(
        server,
        'PATCH',
        '/v1/admin/users/$adminId/role',
        token: adminToken,
        body: {'role': 'volunteer'},
      );
      expect(lastAdminDemotion.statusCode, 409);
    });

    test('expired sessions cannot restore access', () async {
      database.close();
      database = sqlite3.openInMemory();
      var now = DateTime.utc(2026, 12, 24);
      server = AuthServer(
        database: database,
        passwordResetMailer: mailer,
        sessionLifetime: const Duration(minutes: 1),
        clock: () => now,
      );
      final response = await _call(
        server,
        'POST',
        '/v1/auth/register',
        body: _registration(),
      );
      final token = (await _json(response))['accessToken']! as String;
      now = now.add(const Duration(minutes: 2));
      expect(
        (await _call(
          server,
          'GET',
          '/v1/auth/session',
          token: token,
        )).statusCode,
        401,
      );
    });

    test(
      'recovery is explicitly unavailable without an email provider',
      () async {
        final databaseWithoutMailer = sqlite3.openInMemory();
        try {
          final serverWithoutMailer = AuthServer(
            database: databaseWithoutMailer,
          );
          final unknown = await _call(
            serverWithoutMailer,
            'POST',
            '/v1/auth/password/recovery',
            body: {'email': 'unknown@example.org'},
          );
          final known = await _call(
            serverWithoutMailer,
            'POST',
            '/v1/auth/register',
            body: _registration(),
          );
          final knownRecovery = await _call(
            serverWithoutMailer,
            'POST',
            '/v1/auth/password/recovery',
            body: {'email': 'care@example.org'},
          );
          expect(known.statusCode, 200);
          expect(unknown.statusCode, 503);
          expect(knownRecovery.statusCode, 503);
          expect(
            await unknown.readAsString(),
            await knownRecovery.readAsString(),
          );
        } finally {
          databaseWithoutMailer.close();
        }
      },
    );

    test(
      'existing account databases gain profile fields without data loss',
      () {
        final legacyDatabase = sqlite3.openInMemory();
        try {
          legacyDatabase.execute('''
          CREATE TABLE auth_users (
            id TEXT PRIMARY KEY NOT NULL,
            full_name TEXT NOT NULL,
            email TEXT NOT NULL UNIQUE,
            phone_number TEXT NOT NULL UNIQUE,
            password_hash TEXT NOT NULL,
            role TEXT NOT NULL,
            status TEXT NOT NULL DEFAULT 'active',
            created_at TEXT NOT NULL DEFAULT 'legacy-created',
            updated_at TEXT NOT NULL DEFAULT 'legacy-updated'
          )
        ''');
          legacyDatabase.execute('''
          INSERT INTO auth_users
            (id, full_name, email, phone_number, password_hash, role)
          VALUES ('legacy-id', 'Legacy Volunteer', 'legacy@example.org',
            '+15550000008', 'legacy-hash', 'volunteer')
        ''');
          final upgradedServer = AuthServer(database: legacyDatabase);
          final profile = legacyDatabase.select(
            'SELECT address, profile_photo_data, profile_photo_mime_type '
            'FROM auth_users WHERE id = ?',
            ['legacy-id'],
          ).single;
          expect(profile['address'], '');
          expect(profile['profile_photo_data'], isNull);
          expect(profile['profile_photo_mime_type'], isNull);
          expect(upgradedServer.handler, isNotNull);
        } finally {
          legacyDatabase.close();
        }
      },
    );

    test(
      'profile edits and photos are limited to the authenticated account',
      () async {
        final registered = await _call(
          server,
          'POST',
          '/v1/auth/register',
          body: _registration(),
        );
        final session = await _json(registered);
        final token = session['accessToken']! as String;

        expect(
          (await _call(server, 'GET', '/v1/auth/profile')).statusCode,
          401,
        );
        final initialProfile = await _call(
          server,
          'GET',
          '/v1/auth/profile',
          token: token,
        );
        expect(initialProfile.statusCode, 200);
        final initialUser =
            (await _json(initialProfile))['user'] as Map<String, dynamic>;
        expect(initialUser['address'], '');
        expect(initialUser['hasProfilePhoto'], isFalse);

        final edited = await _call(
          server,
          'PATCH',
          '/v1/auth/profile',
          token: token,
          body: {
            'fullName': 'Updated Volunteer',
            'phoneNumber': '+15550000009',
            'address': '42 Maple Street',
          },
        );
        expect(edited.statusCode, 200);
        final editedUser =
            (await _json(edited))['user'] as Map<String, dynamic>;
        expect(editedUser['phoneNumber'], '+15550000009');
        expect(editedUser['fullName'], 'Updated Volunteer');
        expect(editedUser['address'], '42 Maple Street');
        expect(editedUser['role'], 'volunteer');

        final roleEdit = await _call(
          server,
          'PATCH',
          '/v1/auth/profile',
          token: token,
          body: {
            'fullName': 'Updated Volunteer',
            'phoneNumber': '+15550000009',
            'address': '42 Maple Street',
            'role': 'administrator',
          },
        );
        expect(roleEdit.statusCode, 400);

        expect(
          (await _call(
            server,
            'PUT',
            '/v1/auth/profile/photo',
            token: token,
            bytes: [0xff, 0xd8, 0xff, 0x00],
            contentType: 'image/jpeg',
          )).statusCode,
          200,
        );
        expect(
          (await _call(server, 'GET', '/v1/auth/profile/photo')).statusCode,
          401,
        );
        final photo = await _call(
          server,
          'GET',
          '/v1/auth/profile/photo',
          token: token,
        );
        expect(photo.statusCode, 200);
        expect(photo.headers['content-type'], 'image/jpeg');
        expect(await photo.read().expand((chunk) => chunk).toList(), [
          0xff,
          0xd8,
          0xff,
          0x00,
        ]);

        final invalidImage = await _call(
          server,
          'PUT',
          '/v1/auth/profile/photo',
          token: token,
          bytes: [0x00, 0x01],
          contentType: 'image/jpeg',
        );
        expect(invalidImage.statusCode, 400);
      },
    );
  });
}

Map<String, Object?> _registration() => {
  'fullName': 'Test Volunteer',
  'email': 'care@example.org',
  'phoneNumber': '+15550000001',
  'password': 'safePass8',
  'role': 'volunteer',
};

Future<Response> _call(
  AuthServer server,
  String method,
  String path, {
  Map<String, Object?>? body,
  String? token,
  List<int>? bytes,
  String? contentType,
}) async {
  final headers = <String, String>{};
  if (body != null) headers['content-type'] = 'application/json';
  if (bytes != null) headers['content-type'] = contentType!;
  if (token != null) headers['authorization'] = 'Bearer $token';
  return await server.handler(
    Request(
      method,
      Uri.parse('http://localhost$path'),
      headers: headers,
      body: bytes ?? (body == null ? null : jsonEncode(body)),
    ),
  );
}

Future<Map<String, dynamic>> _json(Response response) async =>
    jsonDecode(await response.readAsString()) as Map<String, dynamic>;

final class _RecordingMailer implements PasswordResetMailer {
  final List<String> codes = [];

  @override
  Future<void> sendCode(String email, String code) async {
    codes.add(code);
  }
}
