import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/services/auth_api_client.dart';

void main() {
  test(
    'profile requests use the authenticated API and preserve photo bytes',
    () async {
      final requests = <http.Request>[];
      final client = AuthApiClient(
        baseUrl: 'https://api.example.org',
        requireHttps: true,
        client: MockClient((request) async {
          requests.add(request);
          expect(request.headers['authorization'], 'Bearer secure-token');
          switch (request.url.path) {
            case '/v1/auth/profile':
              if (request.method == 'PATCH') {
                final body = jsonDecode(request.body) as Map<String, dynamic>;
                expect(body, {
                  'fullName': 'New Name',
                  'phoneNumber': '+15550000009',
                  'address': '42 Maple Street',
                });
                return http.Response(
                  jsonEncode({'user': _user(hasPhoto: false)}),
                  200,
                );
              }
              return http.Response(jsonEncode({'user': _user()}), 200);
            case '/v1/auth/profile/photo':
              if (request.method == 'PUT') {
                expect(request.headers['content-type'], 'image/jpeg');
                expect(request.bodyBytes, [0xff, 0xd8, 0xff, 0x00]);
                return http.Response(
                  jsonEncode({'user': _user(hasPhoto: true)}),
                  200,
                );
              }
              return http.Response.bytes(
                [0xff, 0xd8, 0xff, 0x00],
                200,
                headers: const {'content-type': 'image/jpeg'},
              );
            default:
              throw StateError('Unexpected profile API path.');
          }
        }),
      );
      addTearDown(client.close);

      final loaded = await client.getProfile('secure-token');
      expect(loaded.role, DashboardRole.volunteer);
      expect(loaded.address, '1 Maple Street');
      expect(loaded.hasProfilePhoto, isTrue);

      final updated = await client.updateProfile(
        token: 'secure-token',
        fullName: 'New Name',
        phoneNumber: '+15550000009',
        address: '42 Maple Street',
      );
      expect(updated.phoneNumber, '+15550000009');

      final uploaded = await client.uploadProfilePhoto(
        token: 'secure-token',
        bytes: Uint8List.fromList([0xff, 0xd8, 0xff, 0x00]),
        contentType: 'image/jpeg',
      );
      expect(uploaded.hasProfilePhoto, isTrue);
      expect(await client.getProfilePhoto('secure-token'), [
        0xff,
        0xd8,
        0xff,
        0x00,
      ]);
      expect(requests, hasLength(4));
    },
  );
}

Map<String, Object?> _user({bool hasPhoto = true}) => {
  'id': 'server-user-id',
  'fullName': 'New Name',
  'email': 'volunteer@example.org',
  'phoneNumber': '+15550000009',
  'role': 'volunteer',
  'status': 'active',
  'address': '1 Maple Street',
  'hasProfilePhoto': hasPhoto,
};
