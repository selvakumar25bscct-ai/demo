import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strayspark/config/app_theme.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/models/profile_activity.dart';
import 'package:strayspark/providers/auth_provider.dart';
import 'package:strayspark/screens/profile_screen.dart';

import 'support/auth_test_doubles.dart';

void main() {
  testWidgets('profile edits, role, activity, and sign-out use shared state', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final gateway = FakeAuthGateway()
      ..addAccount(
        email: 'volunteer@example.org',
        password: 'safePass8',
        role: DashboardRole.volunteer,
        fullName: 'Sam Volunteer',
      );
    final authProvider = AuthProvider(
      repository: createFakeAuthRepository(gateway: gateway),
    );
    addTearDown(authProvider.dispose);
    final loggedIn = await authProvider.login(
      email: 'volunteer@example.org',
      password: 'safePass8',
    );
    expect(loggedIn.isSuccess, isTrue);
    final profileProvider = createFakeProfileProvider(
      gateway: gateway,
      activitySource: MemoryProfileActivitySource(
        summary: VolunteerActivitySummary(
          isLinkedToLocalData: true,
          totalAssignments: 5,
          completedDuties: 3,
          recentActivity: [
            VolunteerActivityEntry(
              feedingPointName: 'Maple Street',
              activityAt: DateTime.utc(2026, 12, 24),
              status: 'completed',
              isCompleted: true,
            ),
          ],
        ),
      ),
    );
    addTearDown(profileProvider.dispose);
    var didLogout = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: ProfileScreen(
            authProvider: authProvider,
            profileProvider: profileProvider,
            onLogout: () async => didLogout = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sam Volunteer'), findsOneWidget);
    expect(find.text('Volunteer'), findsWidgets);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('Maple Street'), findsOneWidget);

    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    final nameField = find.byType(TextFormField).at(0);
    final phoneField = find.byType(TextFormField).at(1);
    final addressField = find.byType(TextFormField).at(2);
    await tester.enterText(nameField, 'Sam Caregiver');
    await tester.enterText(phoneField, '+15550000009');
    await tester.enterText(addressField, '12 Cedar Avenue');
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(authProvider.currentUser?.phoneNumber, '+15550000009');
    expect(authProvider.currentUser?.address, '12 Cedar Avenue');
    expect(authProvider.currentUser?.fullName, 'Sam Caregiver');
    expect(find.text('Sam Caregiver'), findsOneWidget);
    expect(find.text('12 Cedar Avenue'), findsOneWidget);
    expect(find.text('Profile updated.'), findsOneWidget);

    await tester.ensureVisible(find.text('Sign out'));
    await tester.tap(find.text('Sign out'));
    await tester.pump();
    expect(didLogout, isTrue);
    expect(tester.takeException(), isNull);
  });

  test('profile provider persists profile edits and selected photo', () async {
    final gateway = FakeAuthGateway()
      ..addAccount(
        email: 'photo@example.org',
        password: 'safePass8',
        role: DashboardRole.communityMember,
      );
    final authProvider = AuthProvider(
      repository: createFakeAuthRepository(gateway: gateway),
    );
    addTearDown(authProvider.dispose);
    final session = (await authProvider.login(
      email: 'photo@example.org',
      password: 'safePass8',
    )).valueOrNull!;
    final profileProvider = createFakeProfileProvider(gateway: gateway);
    addTearDown(profileProvider.dispose);

    final loaded = await profileProvider.loadProfile(session);
    expect(loaded.isSuccess, isTrue);
    final updated = await profileProvider.updateProfile(
      token: session.accessToken,
      fullName: 'Photo Member',
      phoneNumber: '+15550000007',
      address: '8 Oak Road',
    );
    expect(updated.valueOrNull?.phoneNumber, '+15550000007');
    expect(profileProvider.overview?.user.address, '8 Oak Road');

    final bytes = Uint8List.fromList([0xff, 0xd8, 0xff, 0x00]);
    final photo = await profileProvider.uploadProfilePhoto(
      token: session.accessToken,
      bytes: bytes,
      contentType: 'image/jpeg',
    );
    expect(photo.valueOrNull?.hasProfilePhoto, isTrue);
    expect(profileProvider.photoBytes, bytes);
    expect(await gateway.getProfilePhoto(session.accessToken), bytes);
  });
}
