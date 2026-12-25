import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strayspark/config/app_theme.dart';
import 'package:strayspark/core/errors/app_exception.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/models/user_role.dart';
import 'package:strayspark/services/local_auth_gateway.dart';
import 'package:strayspark/services/sqlite_database_service.dart';
import 'package:strayspark/widgets/auth/auth_text_field.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  group('Theme text visibility', () {
    test('dark theme uses light text on dark surfaces', () {
      final theme = AppTheme.dark();
      final bodyColor = theme.textTheme.bodyLarge!.color!;
      final surfaceColor = theme.colorScheme.surface;
      expect(bodyColor.computeLuminance(), greaterThan(0.5));
      expect(surfaceColor.computeLuminance(), lessThan(0.2));
      expect(theme.colorScheme.onPrimary.computeLuminance(), lessThan(0.2));
    });

    test('light theme uses dark text on light surfaces', () {
      final theme = AppTheme.light();
      final bodyColor = theme.textTheme.bodyLarge!.color!;
      final surfaceColor = theme.colorScheme.surface;
      expect(bodyColor.computeLuminance(), lessThan(0.2));
      expect(surfaceColor.computeLuminance(), greaterThan(0.8));
    });

    testWidgets('AuthTextField renders visible typed text in dark mode', (
      tester,
    ) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: AuthTextField(
              label: 'Email',
              icon: Icons.mail_outline,
              controller: controller,
              validator: (_) => null,
            ),
          ),
        ),
      );
      await tester.enterText(find.byType(TextFormField), 'user@example.com');
      await tester.pump();
      expect(find.text('user@example.com'), findsOneWidget);
      final editable = tester.widget<EditableText>(find.byType(EditableText));
      expect(editable.style.color!.computeLuminance(), greaterThan(0.5));
    });
  });

  group('LocalAuthGateway', () {
    test(
      'registers, logs in, restores session, updates profile, persists across reopen, and logs out',
      () async {
        final dir = await Directory.systemTemp.createTemp('strayspark-auth-');
        final dbPath = path.join(dir.path, 'auth.db');
        var dbService = SqliteDatabaseService(
          factory: databaseFactoryFfi,
          databasePath: dbPath,
        );
        addTearDown(() async {
          await dbService.close();
          await dir.delete(recursive: true);
        });

        var gateway = LocalAuthGateway(databaseService: dbService);

        final registered = await gateway.register(
          fullName: 'Asha Rao',
          email: 'asha@example.com',
          phoneNumber: '+919876543210',
          password: 'password123',
          role: UserRole.volunteer,
        );
        expect(registered.user.email, 'asha@example.com');
        expect(registered.user.role, DashboardRole.volunteer);
        expect(registered.accessToken, isNotEmpty);

        // Password must never be stored in plaintext.
        final db = await dbService.database;
        final rawUser = (await db.query('users')).single;
        expect(rawUser['password_hash'], isNot('password123'));
        expect((rawUser['password_hash']! as String).startsWith('sha256\$'), isTrue);

        // Duplicate email rejected.
        await expectLater(
          gateway.register(
            fullName: 'Other Name',
            email: 'ASHA@example.com',
            phoneNumber: '+919876543211',
            password: 'password123',
            role: UserRole.communityMember,
          ),
          throwsA(isA<ValidationException>()),
        );

        // Wrong password rejected.
        await expectLater(
          gateway.login(email: 'asha@example.com', password: 'wrongpassword'),
          throwsA(isA<AuthenticationException>()),
        );

        // Login succeeds.
        final session = await gateway.login(
          email: 'asha@example.com',
          password: 'password123',
        );
        expect(session.user.fullName, 'Asha Rao');

        // Profile update & photo upload persist.
        final updated = await gateway.updateProfile(
          token: session.accessToken,
          fullName: 'Asha R.',
          phoneNumber: '+919876543210',
          address: '12 Lake Road',
        );
        expect(updated.fullName, 'Asha R.');
        expect(updated.address, '12 Lake Road');

        final photoBytes = Uint8List.fromList([137, 80, 78, 71]);
        final withPhoto = await gateway.uploadProfilePhoto(
          token: session.accessToken,
          bytes: photoBytes,
          contentType: 'image/png',
        );
        expect(withPhoto.hasProfilePhoto, isTrue);
        expect(await gateway.getProfilePhoto(session.accessToken), photoBytes);

        // Close & reopen DB to verify persistence.
        await dbService.close();
        dbService = SqliteDatabaseService(
          factory: databaseFactoryFfi,
          databasePath: dbPath,
        );
        gateway = LocalAuthGateway(databaseService: dbService);

        final restored = await gateway.restoreSession(session.accessToken);
        expect(restored.user.fullName, 'Asha R.');
        expect(restored.user.address, '12 Lake Road');

        // Logout invalidates session.
        await gateway.logout(session.accessToken);
        await expectLater(
          gateway.restoreSession(session.accessToken),
          throwsA(isA<AuthenticationException>()),
        );
      },
    );
  });
}
