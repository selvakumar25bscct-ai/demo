import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strayspark/core/errors/app_exception.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/models/feeding_completion_model.dart';
import 'package:strayspark/services/sqlite_database_service.dart';
import 'package:strayspark/services/volunteer_management_service.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('feeding completion records report, photos, status, point activity, and stats', () async {
    final directory = await Directory.systemTemp.createTemp(
      'strayspark-feeding-completion-',
    );
    final databaseService = SqliteDatabaseService(
      factory: databaseFactoryFfi,
      databasePath: path.join(directory.path, 'completion.db'),
    );
    addTearDown(() async {
      await databaseService.close();
      await directory.delete(recursive: true);
    });

    final service = VolunteerManagementService(
      databaseService: databaseService,
    );
    final database = await databaseService.database;
    final adminId = await database.insert('users', {
      'full_name': 'Feed Admin',
      'email': 'feed-admin@example.org',
      'phone_number': '+15551110001',
      'password_hash': 'test',
      'role': 'administrator',
      'status': 'active',
    });
    final volunteerId = await database.insert('users', {
      'full_name': 'Feed Volunteer',
      'email': 'feed-volunteer@example.org',
      'phone_number': '+15551110002',
      'password_hash': 'test',
      'role': 'volunteer',
      'status': 'active',
    });
    await database.insert('users', {
      'full_name': 'Other Volunteer',
      'email': 'other-volunteer@example.org',
      'phone_number': '+15551110003',
      'password_hash': 'test',
      'role': 'volunteer',
      'status': 'active',
    });
    await database.insert('users', {
      'full_name': 'Local Community Member',
      'email': 'not-admin@example.org',
      'phone_number': '+15551110004',
      'password_hash': 'test',
      'role': 'community_member',
      'status': 'active',
    });
    final pointId = await database.insert('feeding_points', {
      'created_by_user_id': adminId,
      'name': 'Oak Street Feeding Point',
      'address': '10 Oak Street',
      'animal_type': 'Cats',
      'animal_count': 3,
      'feeding_requirements': 'Dry food and water',
      'registration_status': 'approved',
      'status': 'active',
    });
    final now = DateTime.now().toUtc();
    final scheduleId = await database.insert('feeding_schedules', {
      'feeding_point_id': pointId,
      'created_by_user_id': adminId,
      'scheduled_start': now.add(const Duration(hours: 1)).toIso8601String(),
      'scheduled_end': now.add(const Duration(hours: 2)).toIso8601String(),
      'status': 'scheduled',
    });
    final assignmentId = await database.insert('volunteer_assignments', {
      'schedule_id': scheduleId,
      'volunteer_user_id': volunteerId,
      'assigned_by_user_id': adminId,
      'status': 'accepted',
      'task_status': 'accepted',
    });
    final volunteer = _user(
      'feed-volunteer-auth',
      'feed-volunteer@example.org',
      'Feed Volunteer',
      DashboardRole.volunteer,
    );
    final admin = _user(
      'feed-admin-auth',
      'feed-admin@example.org',
      'Feed Admin',
      DashboardRole.administrator,
    );
    final otherVolunteer = _user(
      'other-volunteer-auth',
      'other-volunteer@example.org',
      'Other Volunteer',
      DashboardRole.volunteer,
    );

    final started = await service.startFeedingActivity(
      volunteer: volunteer,
      assignmentId: assignmentId.toString(),
    );
    expect(started.assignmentStatus, 'in_progress');
    expect(
      (await database.query(
        'volunteer_assignments',
        columns: ['started_at'],
        where: 'id = ?',
        whereArgs: [assignmentId],
      )).single['started_at'],
      isNotNull,
    );
    expect(
      (await database.query(
        'feeding_schedules',
        columns: ['status'],
        where: 'id = ?',
        whereArgs: [scheduleId],
      )).single['status'],
      'in_progress',
    );
    await expectLater(
      service.startFeedingActivity(
        volunteer: volunteer,
        assignmentId: assignmentId.toString(),
      ),
      throwsA(isA<ValidationException>()),
    );
    await expectLater(
      service.completeFeedingActivity(
        volunteer: otherVolunteer,
        assignmentId: assignmentId.toString(),
        notes: 'Not my duty',
        photos: const [],
      ),
      throwsA(isA<AuthorizationException>()),
    );

    final completion = await service.completeFeedingActivity(
      volunteer: volunteer,
      assignmentId: assignmentId.toString(),
      notes: 'Food and clean water provided.',
      photos: [
        FeedingCompletionPhoto(
          fileName: 'feeding-proof.jpg',
          mimeType: 'image/jpeg',
          bytes: Uint8List.fromList([0xff, 0xd8, 0xff, 0xd9]),
        ),
      ],
    );
    expect(completion.assignmentId, assignmentId.toString());
    expect(completion.feedingPointName, 'Oak Street Feeding Point');
    expect(completion.startedAt.isBefore(completion.completedAt), isTrue);
    expect(completion.notes, 'Food and clean water provided.');
    expect(completion.photoCount, 1);
    expect(completion.photos, isEmpty);
    final uploadedPhotos = await service.getCompletionPhotos(
      requester: volunteer,
      reportId: completion.reportId,
    );
    expect(uploadedPhotos, hasLength(1));
    expect(uploadedPhotos.single.fileName, 'feeding-proof.jpg');
    expect(uploadedPhotos.single.bytes, [0xff, 0xd8, 0xff, 0xd9]);
    await expectLater(
      service.getCompletionPhotos(
        requester: otherVolunteer,
        reportId: completion.reportId,
      ),
      throwsA(isA<AuthorizationException>()),
    );

    final assignment = (await database.query(
      'volunteer_assignments',
      where: 'id = ?',
      whereArgs: [assignmentId],
    )).single;
    expect(assignment['status'], 'completed');
    expect(assignment['task_status'], 'completed');
    final report = (await database.query(
      'feeding_reports',
      where: 'assignment_id = ?',
      whereArgs: [assignmentId],
    )).single;
    expect(report['outcome'], 'completed');
    expect(report['verification_status'], 'pending');
    expect(report['notes'], 'Food and clean water provided.');
    expect(report['started_at'], isNotNull);
    expect(report['completed_at'], report['reported_at']);
    expect(
      (await database.query(
        'feeding_points',
        columns: ['last_fed_at'],
        where: 'id = ?',
        whereArgs: [pointId],
      )).single['last_fed_at'],
      report['completed_at'],
    );
    expect(
      (await database.query(
        'feeding_schedules',
        columns: ['status'],
        where: 'id = ?',
        whereArgs: [scheduleId],
      )).single['status'],
      'completed',
    );
    expect(
      await database.query(
        'activity_logs',
        where: 'entity_type = ? AND action = ?',
        whereArgs: ['feeding_report', 'feeding activity completed'],
      ),
      hasLength(1),
    );
    final volunteerActivity = await service.getVolunteerActivity(
      requester: volunteer,
      volunteerId: volunteerId.toString(),
    );
    expect(
      volunteerActivity.any(
        (entry) => entry.title == 'feeding activity completed',
      ),
      isTrue,
    );
    await expectLater(
      service.completeFeedingActivity(
        volunteer: volunteer,
        assignmentId: assignmentId.toString(),
        notes: 'Duplicate',
        photos: const [],
      ),
      throwsA(isA<ValidationException>()),
    );

    await expectLater(
      service.reviewFeedingReport(
        admin: admin,
        reportId: report['id'].toString(),
        verificationStatus: 'flagged',
      ),
      throwsA(isA<ValidationException>()),
    );
    final forgedAdmin = _user(
      'forged-admin-auth',
      'not-admin@example.org',
      'Local Community Member',
      DashboardRole.administrator,
    );
    await expectLater(
      service.reviewFeedingReport(
        admin: forgedAdmin,
        reportId: report['id'].toString(),
        verificationStatus: 'approved',
      ),
      throwsA(isA<AuthorizationException>()),
    );
    final approved = await service.reviewFeedingReport(
      admin: admin,
      reportId: report['id'].toString(),
      verificationStatus: 'approved',
    );
    expect(approved.verificationStatus, 'approved');
    expect(approved.reviewedAt, isNotNull);
    expect(approved.reviewerName, 'Feed Admin');
    expect(
      (await service.getCompletionPhotos(
        requester: admin,
        reportId: completion.reportId,
      )).single.fileName,
      'feeding-proof.jpg',
    );
    await expectLater(
      service.reviewFeedingReport(
        admin: admin,
        reportId: report['id'].toString(),
        verificationStatus: 'approved',
      ),
      throwsA(isA<ValidationException>()),
    );
    final flagged = await service.reviewFeedingReport(
      admin: admin,
      reportId: report['id'].toString(),
      verificationStatus: 'flagged',
      note: 'Photo does not show the feeding area.',
    );
    expect(flagged.verificationStatus, 'flagged');
    expect(flagged.verificationNote, 'Photo does not show the feeding area.');
    expect(flagged.reviewerName, 'Feed Admin');
    expect(
      (await database.query(
        'feeding_reports',
        where: 'id = ?',
        whereArgs: [report['id']],
      )).single['reviewed_by_user_id'],
      adminId,
    );
    expect(
      (await service.getCompletionHistory(volunteer)).single.verificationStatus,
      'flagged',
    );
    expect(
      await database.query(
        'activity_logs',
        where:
            "entity_type = 'feeding_report' AND action LIKE 'feeding report %'",
      ),
      hasLength(2),
    );

    final history = await service.getCompletionHistory(volunteer);
    expect(history.map((entry) => entry.reportId), [report['id'].toString()]);
    final statistics = await service.getDashboardStatistics(volunteer);
    expect(statistics.completedFeedings, 1);
    expect(statistics.activeDuties, 0);
    expect(statistics.activeFeedingPoints, 1);
    expect(statistics.activeVolunteers, 2);

    final communityMember = _user(
      'community-auth',
      'community@example.org',
      'Community Member',
      DashboardRole.communityMember,
    );
    await expectLater(
      service.completeFeedingActivity(
        volunteer: communityMember,
        assignmentId: assignmentId.toString(),
        notes: '',
        photos: const [],
      ),
      throwsA(isA<AuthorizationException>()),
    );
  });
}

AuthUser _user(String id, String email, String name, DashboardRole role) =>
    AuthUser(
      id: id,
      fullName: name,
      email: email,
      phoneNumber: '+15550000000',
      role: role,
      status: 'active',
    );
