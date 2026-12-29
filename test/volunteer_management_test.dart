import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strayspark/core/errors/app_exception.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/services/sqlite_database_service.dart';
import 'package:strayspark/services/volunteer_management_service.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test(
    'admin lists, deactivates, and views actual volunteer database data',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'strayspark-volunteers-',
      );
      final databaseService = _databaseAt(directory);
      addTearDown(() async {
        await databaseService.close();
        await directory.delete(recursive: true);
      });
      final service = VolunteerManagementService(
        databaseService: databaseService,
      );
      final database = await databaseService.database;

      final volunteerId = await database.insert('users', {
        'full_name': 'Taylor Volunteer',
        'email': 'taylor@example.org',
        'phone_number': '+15550000021',
        'password_hash': 'test',
        'role': 'volunteer',
        'status': 'active',
      });
      await database.insert('users', {
        'full_name': 'Other Member',
        'email': 'member@example.org',
        'phone_number': '+15550000022',
        'password_hash': 'test',
        'role': 'community_member',
        'status': 'active',
      });
      await database.insert('users', {
        'full_name': 'Admin User',
        'email': 'admin@example.org',
        'phone_number': '+15550000023',
        'password_hash': 'test',
        'role': 'administrator',
        'status': 'active',
      });
      final pointId = await database.insert('feeding_points', {
        'created_by_user_id': 1,
        'name': 'Park Point',
        'address': '100 Park Road',
        'latitude': 40.1,
        'longitude': -73.9,
        'animal_type': 'Cats',
        'animal_count': 4,
        'feeding_requirements': 'Water',
        'registration_status': 'approved',
        'status': 'active',
      });
      final scheduleId = await database.insert('feeding_schedules', {
        'feeding_point_id': pointId,
        'created_by_user_id': 3,
        'scheduled_start': DateTime.utc(2030, 1, 2, 10).toIso8601String(),
        'scheduled_end': DateTime.utc(2030, 1, 2, 11).toIso8601String(),
        'status': 'scheduled',
      });
      await database.insert('volunteer_assignments', {
        'schedule_id': scheduleId,
        'volunteer_user_id': volunteerId,
        'assigned_by_user_id': 3,
        'status': 'assigned',
      });

      final admin = _user(
        'admin-auth',
        'admin@example.org',
        'Admin User',
        DashboardRole.administrator,
      );
      final volunteers = await service.getAllVolunteers(admin);
      expect(volunteers, hasLength(1));
      expect(volunteers.single.fullName, 'Taylor Volunteer');

      final assignments = await service.getAllAssignments(admin);
      expect(assignments, hasLength(1));
      expect(assignments.single.feedingPointName, 'Park Point');

      final updated = await service.setVolunteerStatus(
        admin: admin,
        volunteerId: volunteerId.toString(),
        active: false,
      );
      expect(updated.status, 'deactivated');

      final activity = await service.getVolunteerActivity(
        requester: admin,
        volunteerId: volunteerId.toString(),
      );
      expect(activity, isNotEmpty);
    },
  );

  test('volunteer can only update their own assignments', () async {
    final directory = await Directory.systemTemp.createTemp(
      'strayspark-my-tasks-',
    );
    final databaseService = _databaseAt(directory);
    addTearDown(() async {
      await databaseService.close();
      await directory.delete(recursive: true);
    });
    final service = VolunteerManagementService(
      databaseService: databaseService,
    );
    final database = await databaseService.database;

    final volunteerId = await database.insert('users', {
      'full_name': 'Taylor Volunteer',
      'email': 'taylor@example.org',
      'phone_number': '+15550000021',
      'password_hash': 'test',
      'role': 'volunteer',
      'status': 'active',
    });
    await database.insert('users', {
      'full_name': 'Admin User',
      'email': 'admin@example.org',
      'phone_number': '+15550000023',
      'password_hash': 'test',
      'role': 'administrator',
      'status': 'active',
    });
    final pointId = await database.insert('feeding_points', {
      'created_by_user_id': 2,
      'name': 'Garden Point',
      'address': '8 Garden Lane',
      'animal_type': 'Dogs',
      'animal_count': 2,
      'feeding_requirements': 'Dry food',
      'registration_status': 'approved',
      'status': 'active',
    });
    final scheduleId = await database.insert('feeding_schedules', {
      'feeding_point_id': pointId,
      'created_by_user_id': 2,
      'scheduled_start': DateTime.utc(2030, 2, 1, 9).toIso8601String(),
      'scheduled_end': DateTime.utc(2030, 2, 1, 10).toIso8601String(),
      'status': 'scheduled',
    });
    final assignmentId = await database.insert('volunteer_assignments', {
      'schedule_id': scheduleId,
      'volunteer_user_id': volunteerId,
      'assigned_by_user_id': 2,
      'status': 'assigned',
    });
    final volunteer = _user(
      'volunteer-auth',
      'taylor@example.org',
      'Taylor Volunteer',
      DashboardRole.volunteer,
    );

    await service.getMyAssignments(volunteer);
    final updated = await service.updateAssignmentStatus(
      volunteer: volunteer,
      assignmentId: assignmentId.toString(),
      status: 'accepted',
    );
    expect(updated.assignmentStatus, 'accepted');

    final member = _user(
      'member-auth',
      'member@example.org',
      'Community Member',
      DashboardRole.communityMember,
    );
    await expectLater(
      service.getMyAssignments(member),
      throwsA(isA<AuthorizationException>()),
    );
  });

  test(
    'volunteers accept available duties without duplicate or conflict',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'strayspark-duty-browse-',
      );
      final databaseService = _databaseAt(directory);
      addTearDown(() async {
        await databaseService.close();
        await directory.delete(recursive: true);
      });
      final service = VolunteerManagementService(
        databaseService: databaseService,
      );
      final database = await databaseService.database;
      await database.insert('users', {
        'full_name': 'Available Volunteer',
        'email': 'available@example.org',
        'phone_number': '+15550000031',
        'password_hash': 'test',
        'role': 'volunteer',
        'status': 'active',
      });
      final adminId = await database.insert('users', {
        'full_name': 'Duty Admin',
        'email': 'duty-admin@example.org',
        'phone_number': '+15550000032',
        'password_hash': 'test',
        'role': 'administrator',
        'status': 'active',
      });
      final pointId = await database.insert('feeding_points', {
        'created_by_user_id': adminId,
        'name': 'Duty Point',
        'address': '42 Duty Road',
        'animal_type': 'Cats',
        'animal_count': 3,
        'feeding_requirements': 'Water',
        'registration_status': 'approved',
        'status': 'active',
      });
      final start = DateTime.now().toUtc().add(const Duration(days: 3));
      final scheduleId = await database.insert('feeding_schedules', {
        'feeding_point_id': pointId,
        'created_by_user_id': adminId,
        'scheduled_start': start.toIso8601String(),
        'scheduled_end': start.add(const Duration(hours: 1)).toIso8601String(),
        'status': 'scheduled',
      });
      final conflictStart = start.add(const Duration(minutes: 30));
      final conflictingScheduleId = await database.insert('feeding_schedules', {
        'feeding_point_id': pointId,
        'created_by_user_id': adminId,
        'scheduled_start': conflictStart.toIso8601String(),
        'scheduled_end': conflictStart
            .add(const Duration(hours: 1))
            .toIso8601String(),
        'status': 'scheduled',
      });
      final volunteer = _user(
        'available-auth',
        'available@example.org',
        'Available Volunteer',
        DashboardRole.volunteer,
      );

      final available = await service.getAvailableDuties(volunteer);
      expect(available, hasLength(2));
      final accepted = await service.acceptAvailableDuty(
        volunteer: volunteer,
        scheduleId: scheduleId.toString(),
      );
      expect(accepted.assignmentStatus, 'accepted');
      expect(accepted.isAvailable, isFalse);
      await expectLater(
        service.acceptAvailableDuty(
          volunteer: volunteer,
          scheduleId: conflictingScheduleId.toString(),
        ),
        throwsA(isA<ValidationException>()),
      );
      await expectLater(
        service.acceptAvailableDuty(
          volunteer: volunteer,
          scheduleId: scheduleId.toString(),
        ),
        throwsA(isA<ValidationException>()),
      );

      final canceled = await service.cancelAssignment(
        requester: volunteer,
        assignmentId: accepted.assignmentId,
      );
      expect(canceled.assignmentStatus, 'cancelled');
    },
  );
}

AuthUser _user(String id, String email, String fullName, DashboardRole role) =>
    AuthUser(
      id: id,
      fullName: fullName,
      email: email,
      phoneNumber: '+15550000000',
      role: role,
      status: 'active',
    );

SqliteDatabaseService _databaseAt(Directory directory) => SqliteDatabaseService(
  factory: databaseFactoryFfi,
  databasePath: path.join(directory.path, 'volunteer-test.db'),
);
