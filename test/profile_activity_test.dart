import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strayspark/services/profile_activity_service.dart';
import 'package:strayspark/services/sqlite_database_service.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test(
    'links the authenticated account and reads its real volunteer history',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'strayspark-profile-',
      );
      final databaseService = SqliteDatabaseService(
        factory: databaseFactoryFfi,
        databasePath: path.join(directory.path, 'profile-test.db'),
      );
      addTearDown(() async {
        await databaseService.close();
        await directory.delete(recursive: true);
      });

      final database = await databaseService.database;
      final adminId = await _insertUser(
        database,
        email: 'admin@example.org',
        phoneNumber: '+15550000001',
        role: 'administrator',
      );
      final volunteerId = await _insertUser(
        database,
        email: 'volunteer@example.org',
        phoneNumber: '+15550000002',
        role: 'volunteer',
      );
      final pointId = await database.insert('feeding_points', {
        'created_by_user_id': adminId,
        'name': 'Maple Street',
        'address': '42 Maple Street',
      });

      for (final duty in [
        (status: 'assigned', outcome: 'completed'),
        (status: 'completed', outcome: null),
        (status: 'cancelled', outcome: 'partial'),
      ]) {
        final scheduleId = await database.insert('feeding_schedules', {
          'feeding_point_id': pointId,
          'created_by_user_id': adminId,
          'scheduled_start': '2026-12-24T17:00:00.000Z',
          'scheduled_end': '2026-12-24T18:00:00.000Z',
        });
        final assignmentId = await database.insert('volunteer_assignments', {
          'schedule_id': scheduleId,
          'volunteer_user_id': volunteerId,
          'assigned_by_user_id': adminId,
          'status': duty.status,
        });
        if (duty.outcome case final outcome?) {
          await database.insert('feeding_reports', {
            'assignment_id': assignmentId,
            'reported_by_user_id': volunteerId,
            'outcome': outcome,
          });
        }
      }

      final service = ProfileActivityService(databaseService: databaseService);
      final summary = await service.load(
        authUserId: 'authenticated-account-uuid',
        email: 'VOLUNTEER@example.org',
      );

      expect(summary.isLinkedToLocalData, isTrue);
      expect(summary.totalAssignments, 3);
      expect(summary.completedDuties, 2);
      expect(summary.recentActivity, hasLength(3));
      expect(
        (await database.query(
          'auth_user_links',
          where: 'auth_user_id = ?',
          whereArgs: ['authenticated-account-uuid'],
        )).single['local_user_id'],
        volunteerId,
      );
    },
  );

  test(
    'does not claim local activity when no matching user is present',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'strayspark-profile-',
      );
      final databaseService = SqliteDatabaseService(
        factory: databaseFactoryFfi,
        databasePath: path.join(directory.path, 'profile-test.db'),
      );
      addTearDown(() async {
        await databaseService.close();
        await directory.delete(recursive: true);
      });

      final summary =
          await ProfileActivityService(databaseService: databaseService).load(
            authUserId: 'unlinked-account-uuid',
            email: 'not-on-device@example.org',
          );

      expect(summary.isLinkedToLocalData, isFalse);
      expect(summary.totalAssignments, 0);
      expect(summary.completedDuties, 0);
      expect(summary.recentActivity, isEmpty);
    },
  );
}

Future<int> _insertUser(
  Database database, {
  required String email,
  required String phoneNumber,
  required String role,
}) => database.insert('users', {
  'full_name': 'Profile Test User',
  'email': email,
  'phone_number': phoneNumber,
  'password_hash': 'test-only-hash',
  'role': role,
});
