import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strayspark/core/errors/app_exception.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/services/schedule_service.dart';
import 'package:strayspark/services/sqlite_database_service.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('creates weekly schedules and assigns active volunteers', () async {
    final directory = await Directory.systemTemp.createTemp(
      'strayspark-schedules-',
    );
    final databaseService = _databaseAt(directory);
    addTearDown(() async {
      await databaseService.close();
      await directory.delete(recursive: true);
    });
    final service = ScheduleService(databaseService: databaseService);
    final database = await databaseService.database;

    final adminId = await database.insert('users', {
      'full_name': 'Schedule Admin',
      'email': 'schedule-admin@example.org',
      'phone_number': '+15550000101',
      'password_hash': 'test',
      'role': 'administrator',
      'status': 'active',
    });
    final volunteerId = await database.insert('users', {
      'full_name': 'Weekly Volunteer',
      'email': 'weekly@example.org',
      'phone_number': '+15550000102',
      'password_hash': 'test',
      'role': 'volunteer',
      'status': 'active',
    });
    await database.insert('users', {
      'full_name': 'Inactive Volunteer',
      'email': 'inactive@example.org',
      'phone_number': '+15550000103',
      'password_hash': 'test',
      'role': 'volunteer',
      'status': 'deactivated',
    });
    final pointId = await database.insert('feeding_points', {
      'created_by_user_id': adminId,
      'name': 'Calendar Point',
      'address': '25 Schedule Lane',
      'animal_type': 'Cats',
      'animal_count': 5,
      'feeding_requirements': 'Wet food',
      'registration_status': 'approved',
      'status': 'active',
    });
    final admin = AuthUser(
      id: 'schedule-admin-auth',
      fullName: 'Schedule Admin',
      email: 'schedule-admin@example.org',
      phoneNumber: '+15550000101',
      role: DashboardRole.administrator,
      status: 'active',
    );

    final created = await service.createSchedule(
      admin: admin,
      feedingPointId: pointId.toString(),
      start: DateTime.now().toUtc().add(const Duration(days: 10)),
      end: DateTime.now().toUtc().add(const Duration(days: 10, hours: 1)),
      frequency: 'weekly',
      volunteerIds: [volunteerId.toString()],
      notes: 'Prepare fresh water',
    );
    expect(created, hasLength(12));
    expect(created.first.frequency, 'weekly');
    expect(created.first.assignedVolunteerNames, ['Weekly Volunteer']);

    await expectLater(
      service.createSchedule(
        admin: admin,
        feedingPointId: pointId.toString(),
        start: created.first.scheduledStart,
        end: created.first.scheduledEnd,
        frequency: 'once',
        volunteerIds: [volunteerId.toString()],
      ),
      throwsA(isA<ValidationException>()),
    );

    final cancelled = await service.cancelSchedule(
      admin: admin,
      scheduleId: created.first.id,
    );
    expect(cancelled.status, 'cancelled');
  });
}

SqliteDatabaseService _databaseAt(Directory directory) => SqliteDatabaseService(
  factory: databaseFactoryFfi,
  databasePath: path.join(directory.path, 'schedule-test.db'),
);
