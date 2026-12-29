import 'dart:typed_data';

import 'package:sqflite/sqflite.dart';
import 'package:strayspark/core/errors/app_exception.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/models/feeding_completion_model.dart';
import 'package:strayspark/models/model_converters.dart';
import 'package:strayspark/models/volunteer_management_model.dart';
import 'package:strayspark/services/database_service.dart';
import 'package:strayspark/services/notification_service.dart';

final class VolunteerManagementService {
  const VolunteerManagementService({required this.databaseService});

  final DatabaseService databaseService;

  Future<List<VolunteerProfileSummary>> getAllVolunteers(AuthUser admin) async {
    _requireRole(admin, DashboardRole.administrator);
    final database = await databaseService.database;
    final rows = await database.query(
      'users',
      where: "role = 'volunteer'",
      orderBy: 'full_name COLLATE NOCASE ASC',
    );
    return rows
        .map(
          (row) => VolunteerProfileSummary(
            id: row['id'].toString(),
            fullName: row['full_name']! as String,
            email: row['email']! as String,
            phoneNumber: row['phone_number']! as String,
            status: row['status']! as String,
          ),
        )
        .toList(growable: false);
  }

  Future<VolunteerProfileSummary> setVolunteerStatus({
    required AuthUser admin,
    required String volunteerId,
    required bool active,
  }) async {
    _requireRole(admin, DashboardRole.administrator);
    final id = ModelConverters.databaseIdOrNull(volunteerId);
    if (id == null) {
      throw const ValidationException('A valid volunteer ID is required.');
    }
    final database = await databaseService.database;
    final rows = await database.query(
      'users',
      where: 'id = ? AND role = ?',
      whereArgs: [id, 'volunteer'],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw NotFoundException('Volunteer account not found.');
    }

    await database.update(
      'users',
      {'status': active ? 'active' : 'deactivated', 'updated_at': _timestamp()},
      where: 'id = ?',
      whereArgs: [id],
    );
    final updated = await database.query(
      'users',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    final row = updated.single;
    final localAdminId = await _resolveLocalUserId(database, admin);
    if (localAdminId != null) {
      await database.insert('activity_logs', {
        'actor_user_id': localAdminId,
        'action': active
            ? 'activated volunteer account'
            : 'deactivated volunteer account',
        'entity_type': 'user',
        'entity_id': id,
        'details':
            'Volunteer account status changed to ${active ? 'active' : 'deactivated'}.',
      });
    }
    return VolunteerProfileSummary(
      id: row['id'].toString(),
      fullName: row['full_name']! as String,
      email: row['email']! as String,
      phoneNumber: row['phone_number']! as String,
      status: row['status']! as String,
    );
  }

  Future<List<VolunteerTaskView>> getAllAssignments(AuthUser admin) async {
    _requireRole(admin, DashboardRole.administrator);
    final database = await databaseService.database;
    final rows = await database.rawQuery('''
      SELECT assignments.id AS assignment_id,
             assignments.volunteer_user_id AS volunteer_user_id,
             volunteers.full_name AS volunteer_name,
             assignments.schedule_id AS schedule_id,
             points.name AS feeding_point_name,
             points.address AS feeding_point_address,
             schedules.scheduled_start AS scheduled_start,
             schedules.scheduled_end AS scheduled_end,
             assignments.status AS assignment_status,
             assignments.task_status AS task_status,
             schedules.status AS schedule_status,
             schedules.notes AS notes
      FROM volunteer_assignments AS assignments
      JOIN users AS volunteers
        ON volunteers.id = assignments.volunteer_user_id
      JOIN feeding_schedules AS schedules
        ON schedules.id = assignments.schedule_id
      JOIN feeding_points AS points
        ON points.id = schedules.feeding_point_id
      ORDER BY schedules.scheduled_start DESC, assignments.id DESC
    ''');
    return rows.map(_taskFromRow).toList(growable: false);
  }

  Future<List<VolunteerTaskView>> getMyAssignments(AuthUser volunteer) async {
    _requireRole(volunteer, DashboardRole.volunteer);
    final database = await databaseService.database;
    final localUserId = await _resolveLocalUserId(database, volunteer);
    if (localUserId == null) return const [];
    final rows = await database.rawQuery(
      '''
      SELECT assignments.id AS assignment_id,
             assignments.volunteer_user_id AS volunteer_user_id,
             volunteers.full_name AS volunteer_name,
             assignments.schedule_id AS schedule_id,
             points.name AS feeding_point_name,
             points.address AS feeding_point_address,
             schedules.scheduled_start AS scheduled_start,
             schedules.scheduled_end AS scheduled_end,
             assignments.status AS assignment_status,
             assignments.task_status AS task_status,
             schedules.status AS schedule_status,
             schedules.notes AS notes
      FROM volunteer_assignments AS assignments
      JOIN users AS volunteers
        ON volunteers.id = assignments.volunteer_user_id
      JOIN feeding_schedules AS schedules
        ON schedules.id = assignments.schedule_id
      JOIN feeding_points AS points
        ON points.id = schedules.feeding_point_id
      WHERE assignments.volunteer_user_id = ?
      ORDER BY schedules.scheduled_start ASC, assignments.id DESC
      ''',
      [localUserId],
    );
    return rows.map(_taskFromRow).toList(growable: false);
  }

  Future<VolunteerTaskView> updateAssignmentStatus({
    required AuthUser volunteer,
    required String assignmentId,
    required String status,
  }) async {
    _requireRole(volunteer, DashboardRole.volunteer);
    if (!{'accepted', 'missed'}.contains(status)) {
      throw const ValidationException('Unsupported assignment status.');
    }
    final id = ModelConverters.databaseIdOrNull(assignmentId);
    if (id == null) {
      throw const ValidationException('A valid assignment ID is required.');
    }
    final database = await databaseService.database;
    final localUserId = await _resolveLocalUserId(database, volunteer);
    if (localUserId == null) {
      throw AuthorizationException(
        'This account is not linked to a local volunteer profile.',
      );
    }
    await _requireActiveVolunteer(database, localUserId);
    final ownership = await database.query(
      'volunteer_assignments',
      where: 'id = ? AND volunteer_user_id = ?',
      whereArgs: [id, localUserId],
      limit: 1,
    );
    if (ownership.isEmpty) {
      throw AuthorizationException('You can only update your own assignments.');
    }
    final oldStatus =
        ownership.single['task_status'] as String? ??
        ownership.single['status']! as String;
    if (!_canTransition(oldStatus, status)) {
      throw const ValidationException(
        'This task cannot transition to the requested status.',
      );
    }
    final legacyStatus = switch (status) {
      'in_progress' => 'accepted',
      'missed' => 'declined',
      _ => status,
    };
    await database.update(
      'volunteer_assignments',
      {
        'status': legacyStatus,
        'task_status': status,
        'updated_at': _timestamp(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
    await database.insert('activity_logs', {
      'actor_user_id': localUserId,
      'action': 'assignment $status',
      'entity_type': 'volunteer_assignment',
      'entity_id': id,
      'details': 'Volunteer changed assignment status to $status.',
    });
    final rows = await database.rawQuery(
      '''
      SELECT assignments.id AS assignment_id,
             assignments.volunteer_user_id AS volunteer_user_id,
             volunteers.full_name AS volunteer_name,
             assignments.schedule_id AS schedule_id,
             points.name AS feeding_point_name,
             points.address AS feeding_point_address,
             schedules.scheduled_start AS scheduled_start,
             schedules.scheduled_end AS scheduled_end,
             assignments.status AS assignment_status,
             assignments.task_status AS task_status,
             schedules.status AS schedule_status,
             schedules.notes AS notes
      FROM volunteer_assignments AS assignments
      JOIN users AS volunteers
        ON volunteers.id = assignments.volunteer_user_id
      JOIN feeding_schedules AS schedules
        ON schedules.id = assignments.schedule_id
      JOIN feeding_points AS points
        ON points.id = schedules.feeding_point_id
      WHERE assignments.id = ?
      LIMIT 1
      ''',
      [id],
    );
    if (rows.isEmpty) throw NotFoundException('Assignment not found.');
    return _taskFromRow(rows.single);
  }

  Future<VolunteerTaskView> startFeedingActivity({
    required AuthUser volunteer,
    required String assignmentId,
  }) async {
    _requireRole(volunteer, DashboardRole.volunteer);
    final id = ModelConverters.databaseIdOrNull(assignmentId);
    if (id == null) {
      throw const ValidationException('A valid assignment ID is required.');
    }
    final database = await databaseService.database;
    final volunteerId = await _resolveLocalUserId(database, volunteer);
    if (volunteerId == null) {
      throw AuthorizationException(
        'This account is not linked to a local volunteer profile.',
      );
    }
    await _requireActiveVolunteer(database, volunteerId);
    await database.transaction((transaction) async {
      final rows = await transaction.rawQuery(
        '''
        SELECT assignments.id, assignments.volunteer_user_id,
               assignments.task_status, schedules.id AS schedule_id,
               schedules.status AS schedule_status
        FROM volunteer_assignments AS assignments
        JOIN feeding_schedules AS schedules
          ON schedules.id = assignments.schedule_id
        WHERE assignments.id = ?
        LIMIT 1
        ''',
        [id],
      );
      if (rows.isEmpty) throw NotFoundException('Assigned duty not found.');
      final assignment = rows.single;
      if (assignment['volunteer_user_id'] != volunteerId) {
        throw AuthorizationException(
          'You can only start your own assigned feeding duty.',
        );
      }
      if (!{
        'scheduled',
        'in_progress',
      }.contains(assignment['schedule_status'])) {
        throw const ValidationException(
          'This feeding schedule is no longer active.',
        );
      }
      if (!{'assigned', 'accepted'}.contains(assignment['task_status'])) {
        throw const ValidationException(
          'This duty has already been started or completed.',
        );
      }
      final startedAt = _timestamp();
      await transaction.update(
        'volunteer_assignments',
        {
          'status': 'accepted',
          'task_status': 'in_progress',
          'started_at': startedAt,
          'updated_at': startedAt,
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      await transaction.update(
        'feeding_schedules',
        {'status': 'in_progress', 'updated_at': startedAt},
        where: "id = ? AND status = 'scheduled'",
        whereArgs: [assignment['schedule_id']],
      );
      await transaction.insert('activity_logs', {
        'actor_user_id': volunteerId,
        'action': 'feeding activity started',
        'entity_type': 'volunteer_assignment',
        'entity_id': id,
        'details': 'Volunteer started feeding assignment $id.',
        'created_at': startedAt,
      });
    });
    return _getAssignmentDetails(database, id);
  }

  Future<FeedingCompletionView> completeFeedingActivity({
    required AuthUser volunteer,
    required String assignmentId,
    required String notes,
    required List<FeedingCompletionPhoto> photos,
  }) async {
    _requireRole(volunteer, DashboardRole.volunteer);
    final id = ModelConverters.databaseIdOrNull(assignmentId);
    if (id == null) {
      throw const ValidationException('A valid assignment ID is required.');
    }
    final normalizedNotes = notes.trim();
    if (normalizedNotes.length > 2000) {
      throw const ValidationException(
        'Feeding notes must be 2,000 characters or fewer.',
      );
    }
    if (photos.length > 5) {
      throw const ValidationException('You can attach up to five photos.');
    }
    for (final photo in photos) {
      if (photo.fileName.trim().isEmpty ||
          !RegExp(r'^image/[a-zA-Z0-9.+-]+$').hasMatch(photo.mimeType) ||
          photo.bytes.isEmpty ||
          photo.bytes.length > 4 * 1024 * 1024) {
        throw const ValidationException(
          'Each attached photo must be a valid image no larger than 4 MB.',
        );
      }
    }

    final database = await databaseService.database;
    final volunteerId = await _resolveLocalUserId(database, volunteer);
    if (volunteerId == null) {
      throw AuthorizationException(
        'This account is not linked to a local volunteer profile.',
      );
    }
    await _requireActiveVolunteer(database, volunteerId);
    await database.transaction((transaction) async {
      final rows = await transaction.rawQuery(
        '''
        SELECT assignments.id, assignments.volunteer_user_id,
               assignments.task_status, assignments.started_at,
               assignments.schedule_id, schedules.feeding_point_id,
               schedules.status AS schedule_status
        FROM volunteer_assignments AS assignments
        JOIN feeding_schedules AS schedules
          ON schedules.id = assignments.schedule_id
        WHERE assignments.id = ?
        LIMIT 1
        ''',
        [id],
      );
      if (rows.isEmpty) throw NotFoundException('Assigned duty not found.');
      final assignment = rows.single;
      if (assignment['volunteer_user_id'] != volunteerId) {
        throw AuthorizationException(
          'You can only complete your own assigned feeding duty.',
        );
      }
      if (assignment['task_status'] != 'in_progress' ||
          assignment['started_at'] == null) {
        throw const ValidationException(
          'Start this feeding activity before submitting its completion.',
        );
      }
      if (!{
        'scheduled',
        'in_progress',
      }.contains(assignment['schedule_status'])) {
        throw const ValidationException(
          'This feeding schedule is no longer active.',
        );
      }
      final existingReports = await transaction.query(
        'feeding_reports',
        columns: ['id'],
        where: 'assignment_id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (existingReports.isNotEmpty) {
        throw const ValidationException(
          'A completion report has already been submitted for this duty.',
        );
      }

      final completedAt = _timestamp();
      final reportId = await transaction.insert('feeding_reports', {
        'assignment_id': id,
        'reported_by_user_id': volunteerId,
        'outcome': 'completed',
        'verification_status': 'pending',
        'notes': normalizedNotes.isEmpty ? null : normalizedNotes,
        'started_at': assignment['started_at'],
        'completed_at': completedAt,
        'reported_at': completedAt,
      });
      for (final photo in photos) {
        await transaction.insert('feeding_report_photos', {
          'report_id': reportId,
          'file_name': photo.fileName.trim(),
          'mime_type': photo.mimeType,
          'photo_bytes': photo.bytes,
          'created_at': completedAt,
        });
      }
      await transaction.update(
        'volunteer_assignments',
        {
          'status': 'completed',
          'task_status': 'completed',
          'updated_at': completedAt,
        },
        where: 'id = ? AND task_status = ?',
        whereArgs: [id, 'in_progress'],
      );
      await transaction.update(
        'feeding_points',
        {'last_fed_at': completedAt, 'updated_at': completedAt},
        where: 'id = ?',
        whereArgs: [assignment['feeding_point_id']],
      );

      final remainingAssignments = await transaction.query(
        'volunteer_assignments',
        columns: ['id'],
        where: '''
          schedule_id = ? AND id != ?
          AND task_status NOT IN ('completed', 'missed', 'cancelled')
        ''',
        whereArgs: [assignment['schedule_id'], id],
        limit: 1,
      );
      if (remainingAssignments.isEmpty) {
        await transaction.update(
          'feeding_schedules',
          {'status': 'completed', 'updated_at': completedAt},
          where: 'id = ?',
          whereArgs: [assignment['schedule_id']],
        );
      }
      await transaction.insert('activity_logs', {
        'actor_user_id': volunteerId,
        'action': 'feeding activity completed',
        'entity_type': 'feeding_report',
        'entity_id': reportId,
        'details':
            'Completed feeding assignment $id with ${photos.length} photo(s).',
        'created_at': completedAt,
      });
      await NotificationWriter.notifyRole(
        transaction,
        role: 'administrator',
        category: 'feeding_report',
        title: 'Feeding task completed',
        body:
            '${volunteer.fullName} submitted a feeding completion report '
            'with ${photos.length} photo(s).',
        relatedEntityType: 'feeding_report',
        relatedEntityId: reportId,
      );
    });
    final history = await getCompletionHistory(volunteer);
    return history.firstWhere((report) => report.assignmentId == id.toString());
  }

  Future<List<FeedingCompletionView>> getCompletionHistory(
    AuthUser requester,
  ) async {
    if (requester.role != DashboardRole.administrator &&
        requester.role != DashboardRole.volunteer) {
      throw AuthorizationException(
        'Only administrators and volunteers can view feeding completion history.',
      );
    }
    final database = await databaseService.database;
    final localId = await _resolveLocalUserId(database, requester);
    if (localId == null) {
      throw AuthorizationException('Account is not linked to local data.');
    }
    if (requester.role == DashboardRole.administrator) {
      await _requireActiveAdministrator(database, localId);
    }
    final whereVolunteer = requester.role == DashboardRole.volunteer
        ? 'AND assignments.volunteer_user_id = ?'
        : '';
    final args = <Object?>[];
    if (requester.role == DashboardRole.volunteer) args.add(localId);
    final rows = await database.rawQuery('''
      SELECT reports.id AS report_id,
             assignments.id AS assignment_id,
             points.name AS feeding_point_name,
             COALESCE(reports.started_at, assignments.started_at,
                      reports.reported_at) AS started_at,
             COALESCE(reports.completed_at, reports.reported_at) AS completed_at,
             reports.notes AS notes,
             reports.verification_status AS verification_status,
             reports.verification_note AS verification_note,
             reports.reviewed_at AS reviewed_at,
             reporters.full_name AS reported_by_name,
             reviewers.full_name AS reviewer_name,
             (SELECT COUNT(*) FROM feeding_report_photos AS report_photos
              WHERE report_photos.report_id = reports.id) AS photo_count
      FROM feeding_reports AS reports
      JOIN volunteer_assignments AS assignments
        ON assignments.id = reports.assignment_id
      JOIN feeding_schedules AS schedules
        ON schedules.id = assignments.schedule_id
      JOIN feeding_points AS points
        ON points.id = schedules.feeding_point_id
      JOIN users AS reporters
        ON reporters.id = reports.reported_by_user_id
      LEFT JOIN users AS reviewers
        ON reviewers.id = reports.reviewed_by_user_id
      WHERE reports.outcome = 'completed' $whereVolunteer
      ORDER BY CASE reports.verification_status
                 WHEN 'pending' THEN 0 ELSE 1 END,
               COALESCE(reports.completed_at, reports.reported_at) DESC
      LIMIT 100
      ''', args);
    if (rows.isEmpty) return const [];
    return rows
        .map(
          (row) => FeedingCompletionView(
            reportId: row['report_id'].toString(),
            assignmentId: row['assignment_id'].toString(),
            feedingPointName: row['feeding_point_name']! as String,
            startedAt: DateTime.parse(row['started_at']! as String),
            completedAt: DateTime.parse(row['completed_at']! as String),
            notes: row['notes'] as String?,
            photos: const [],
            photoCount: row['photo_count']! as int,
            reportedByName: row['reported_by_name']! as String,
            verificationStatus:
                row['verification_status'] as String? ?? 'pending',
            verificationNote: row['verification_note'] as String?,
            reviewedAt: row['reviewed_at'] == null
                ? null
                : DateTime.parse(row['reviewed_at']! as String),
            reviewerName: row['reviewer_name'] as String?,
          ),
        )
        .toList(growable: false);
  }

  Future<List<FeedingCompletionPhoto>> getCompletionPhotos({
    required AuthUser requester,
    required String reportId,
  }) async {
    if (requester.role != DashboardRole.administrator &&
        requester.role != DashboardRole.volunteer) {
      throw AuthorizationException(
        'Only administrators and volunteers can view feeding report photos.',
      );
    }
    final id = ModelConverters.databaseIdOrNull(reportId);
    if (id == null) {
      throw const ValidationException('A valid feeding report ID is required.');
    }
    final database = await databaseService.database;
    final localId = await _resolveLocalUserId(database, requester);
    if (localId == null) {
      throw AuthorizationException('Account is not linked to local data.');
    }
    if (requester.role == DashboardRole.administrator) {
      await _requireActiveAdministrator(database, localId);
    }
    final reports = await database.query(
      'feeding_reports',
      columns: ['reported_by_user_id'],
      where: "id = ? AND outcome = 'completed'",
      whereArgs: [id],
      limit: 1,
    );
    if (reports.isEmpty) {
      throw NotFoundException('Completed feeding report not found.');
    }
    if (requester.role == DashboardRole.volunteer &&
        reports.single['reported_by_user_id'] != localId) {
      throw AuthorizationException(
        'You can only view photos from your own feeding reports.',
      );
    }
    final rows = await database.query(
      'feeding_report_photos',
      columns: ['file_name', 'mime_type', 'photo_bytes'],
      where: 'report_id = ?',
      whereArgs: [id],
      orderBy: 'id',
      limit: 5,
    );
    return rows
        .map(
          (row) => FeedingCompletionPhoto(
            fileName: row['file_name']! as String,
            mimeType: row['mime_type']! as String,
            bytes: row['photo_bytes']! as Uint8List,
          ),
        )
        .toList(growable: false);
  }

  Future<FeedingCompletionView> reviewFeedingReport({
    required AuthUser admin,
    required String reportId,
    required String verificationStatus,
    String? note,
  }) async {
    _requireRole(admin, DashboardRole.administrator);
    final id = ModelConverters.databaseIdOrNull(reportId);
    if (id == null) {
      throw const ValidationException('A valid feeding report ID is required.');
    }
    if (!{'approved', 'flagged'}.contains(verificationStatus)) {
      throw const ValidationException(
        'Choose either approved or flagged verification status.',
      );
    }
    final normalizedNote = note?.trim() ?? '';
    if (verificationStatus == 'flagged' && normalizedNote.isEmpty) {
      throw const ValidationException(
        'Add a reason when flagging a feeding report.',
      );
    }
    if (normalizedNote.length > 1000) {
      throw const ValidationException(
        'Verification notes must be 1,000 characters or fewer.',
      );
    }

    final database = await databaseService.database;
    final adminId = await _resolveLocalUserId(database, admin);
    if (adminId == null) {
      throw AuthorizationException(
        'This administrator is not linked to a local account.',
      );
    }
    await _requireActiveAdministrator(database, adminId);
    await database.transaction((transaction) async {
      final reports = await transaction.query(
        'feeding_reports',
        columns: ['verification_status', 'reported_by_user_id'],
        where: "id = ? AND outcome = 'completed'",
        whereArgs: [id],
        limit: 1,
      );
      if (reports.isEmpty) {
        throw NotFoundException('Completed feeding report not found.');
      }
      final reporterUserId = reports.single['reported_by_user_id']! as int;
      if (reports.single['verification_status'] == verificationStatus) {
        throw ValidationException(
          'This report is already marked $verificationStatus.',
        );
      }
      final reviewedAt = _timestamp();
      await transaction.update(
        'feeding_reports',
        {
          'verification_status': verificationStatus,
          'verification_note': normalizedNote.isEmpty ? null : normalizedNote,
          'reviewed_by_user_id': adminId,
          'reviewed_at': reviewedAt,
          'updated_at': reviewedAt,
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      await transaction.insert('activity_logs', {
        'actor_user_id': adminId,
        'action': 'feeding report $verificationStatus',
        'entity_type': 'feeding_report',
        'entity_id': id,
        'details': normalizedNote.isEmpty
            ? 'Administrator marked report $id as $verificationStatus.'
            : 'Administrator marked report $id as $verificationStatus: $normalizedNote',
        'created_at': reviewedAt,
      });
      await NotificationWriter.insertUnique(
        transaction,
        userId: reporterUserId,
        category: 'feeding_report',
        title: verificationStatus == 'approved'
            ? 'Feeding report verified'
            : 'Feeding report flagged',
        body: normalizedNote.isEmpty
            ? 'Your feeding report was marked $verificationStatus.'
            : 'Your feeding report was marked $verificationStatus: $normalizedNote',
        relatedEntityType: 'feeding_report',
        relatedEntityId: id,
      );
    });
    final history = await getCompletionHistory(admin);
    return history.firstWhere((report) => report.reportId == id.toString());
  }

  Future<FeedingDashboardStatistics> getDashboardStatistics(
    AuthUser requester,
  ) async {
    if (requester.role != DashboardRole.administrator &&
        requester.role != DashboardRole.volunteer) {
      throw AuthorizationException(
        'Dashboard feeding statistics are available to administrators and volunteers.',
      );
    }
    final database = await databaseService.database;
    final localId = requester.role == DashboardRole.volunteer
        ? await _resolveLocalUserId(database, requester)
        : null;
    if (requester.role == DashboardRole.volunteer && localId == null) {
      throw AuthorizationException('Account is not linked to local data.');
    }
    final assignmentFilter = localId == null
        ? ''
        : 'AND assignments.volunteer_user_id = ?';
    final reportFilter = localId == null
        ? ''
        : 'AND assignments.volunteer_user_id = ?';
    final completed = await database.rawQuery('''
      SELECT COUNT(*) AS count
      FROM feeding_reports AS reports
      JOIN volunteer_assignments AS assignments
        ON assignments.id = reports.assignment_id
      WHERE reports.outcome = 'completed' $reportFilter
      ''', localId == null ? const [] : [localId]);
    final activeDuties = await database.rawQuery('''
      SELECT COUNT(*) AS count
      FROM volunteer_assignments AS assignments
    JOIN feeding_schedules AS schedules
      ON schedules.id = assignments.schedule_id
      WHERE assignments.task_status IN ('assigned', 'accepted', 'in_progress')
      AND schedules.status IN ('scheduled', 'in_progress')
      $assignmentFilter
      ''', localId == null ? const [] : [localId]);
    final points = await database.rawQuery('''
      SELECT COUNT(*) AS count FROM feeding_points
      WHERE status = 'active' AND registration_status = 'approved'
      ''');
    final volunteers = await database.rawQuery(
      "SELECT COUNT(*) AS count FROM users "
      "WHERE role = 'volunteer' AND status = 'active'",
    );
    return FeedingDashboardStatistics(
      completedFeedings: completed.single['count']! as int,
      activeDuties: activeDuties.single['count']! as int,
      activeFeedingPoints: points.single['count']! as int,
      activeVolunteers: volunteers.single['count']! as int,
    );
  }

  Future<List<VolunteerTaskView>> getAvailableDuties(AuthUser volunteer) async {
    _requireRole(volunteer, DashboardRole.volunteer);
    final database = await databaseService.database;
    final localId = await _resolveLocalUserId(database, volunteer);
    if (localId == null) return const [];
    await _requireActiveVolunteer(database, localId);
    final rows = await database.rawQuery(
      '''
      SELECT '' AS assignment_id,
             ? AS volunteer_user_id,
             '' AS volunteer_name,
             schedules.id AS schedule_id,
             points.name AS feeding_point_name,
             points.address AS feeding_point_address,
             schedules.scheduled_start AS scheduled_start,
             schedules.scheduled_end AS scheduled_end,
             'available' AS assignment_status,
             'available' AS task_status,
             schedules.status AS schedule_status,
             schedules.notes AS notes
      FROM feeding_schedules AS schedules
      JOIN feeding_points AS points
        ON points.id = schedules.feeding_point_id
      WHERE schedules.status = 'scheduled'
        AND points.status = 'active'
        AND points.registration_status = 'approved'
        AND schedules.scheduled_start > ?
        AND NOT EXISTS (
          SELECT 1 FROM volunteer_assignments AS assignments
          WHERE assignments.schedule_id = schedules.id
            AND assignments.task_status NOT IN ('cancelled', 'missed')
        )
      ORDER BY schedules.scheduled_start ASC
      ''',
      [localId, _timestamp()],
    );
    return rows.map(_taskFromRow).toList(growable: false);
  }

  Future<VolunteerTaskView> acceptAvailableDuty({
    required AuthUser volunteer,
    required String scheduleId,
  }) async {
    _requireRole(volunteer, DashboardRole.volunteer);
    final scheduleDatabaseId = ModelConverters.databaseIdOrNull(scheduleId);
    if (scheduleDatabaseId == null) {
      throw const ValidationException('A valid schedule ID is required.');
    }
    final database = await databaseService.database;
    final volunteerId = await _resolveLocalUserId(database, volunteer);
    if (volunteerId == null) {
      throw AuthorizationException(
        'This account is not linked to a local volunteer profile.',
      );
    }
    await _requireActiveVolunteer(database, volunteerId);
    await database.transaction((transaction) async {
      final scheduleRows = await transaction.rawQuery(
        '''
        SELECT schedules.id, schedules.created_by_user_id,
               schedules.scheduled_start, schedules.scheduled_end
        FROM feeding_schedules AS schedules
        JOIN feeding_points AS points
          ON points.id = schedules.feeding_point_id
        WHERE schedules.id = ?
          AND schedules.status = 'scheduled'
          AND points.status = 'active'
          AND points.registration_status = 'approved'
          AND schedules.scheduled_start > ?
        LIMIT 1
        ''',
        [scheduleDatabaseId, _timestamp()],
      );
      if (scheduleRows.isEmpty) {
        throw NotFoundException('This duty is no longer available.');
      }
      final taken = await transaction.query(
        'volunteer_assignments',
        columns: ['id'],
        where: "schedule_id = ? AND task_status NOT IN ('cancelled', 'missed')",
        whereArgs: [scheduleDatabaseId],
        limit: 1,
      );
      if (taken.isNotEmpty) {
        throw const ValidationException('This duty has already been assigned.');
      }
      await _checkVolunteerConflict(
        transaction,
        volunteerId,
        scheduleRows.single['scheduled_start']! as String,
        scheduleRows.single['scheduled_end']! as String,
      );
      final existing = await transaction.query(
        'volunteer_assignments',
        where: 'schedule_id = ? AND volunteer_user_id = ?',
        whereArgs: [scheduleDatabaseId, volunteerId],
        limit: 1,
      );
      if (existing.isNotEmpty) {
        final taskStatus =
            existing.single['task_status'] as String? ??
            existing.single['status']! as String;
        if (!{'cancelled', 'missed'}.contains(taskStatus)) {
          throw const ValidationException(
            'You are already assigned to this duty.',
          );
        }
        await transaction.update(
          'volunteer_assignments',
          {
            'status': 'accepted',
            'task_status': 'accepted',
            'assigned_by_user_id': scheduleRows.single['created_by_user_id'],
            'assigned_at': _timestamp(),
            'updated_at': _timestamp(),
          },
          where: 'id = ?',
          whereArgs: [existing.single['id']],
        );
      } else {
        await transaction.insert('volunteer_assignments', {
          'schedule_id': scheduleDatabaseId,
          'volunteer_user_id': volunteerId,
          'assigned_by_user_id': scheduleRows.single['created_by_user_id'],
          'status': 'accepted',
          'task_status': 'accepted',
        });
      }
      await _logTaskAction(
        transaction,
        volunteerId,
        scheduleDatabaseId,
        'volunteer accepted duty',
        'Volunteer accepted schedule $scheduleDatabaseId.',
      );
    });
    final rows = await database.rawQuery(
      '''
      SELECT assignments.id AS assignment_id,
             assignments.volunteer_user_id AS volunteer_user_id,
             volunteers.full_name AS volunteer_name,
             assignments.schedule_id AS schedule_id,
             points.name AS feeding_point_name,
             points.address AS feeding_point_address,
             schedules.scheduled_start AS scheduled_start,
             schedules.scheduled_end AS scheduled_end,
             assignments.status AS assignment_status,
             assignments.task_status AS task_status,
             schedules.status AS schedule_status,
             schedules.notes AS notes
      FROM volunteer_assignments AS assignments
      JOIN users AS volunteers ON volunteers.id = assignments.volunteer_user_id
      JOIN feeding_schedules AS schedules ON schedules.id = assignments.schedule_id
      JOIN feeding_points AS points ON points.id = schedules.feeding_point_id
      WHERE assignments.schedule_id = ? AND assignments.volunteer_user_id = ?
      LIMIT 1
      ''',
      [scheduleDatabaseId, volunteerId],
    );
    return _taskFromRow(rows.single);
  }

  Future<VolunteerTaskView> assignVolunteer({
    required AuthUser admin,
    required String scheduleId,
    required String volunteerId,
  }) async {
    _requireRole(admin, DashboardRole.administrator);
    final scheduleDbId = ModelConverters.databaseIdOrNull(scheduleId);
    final volunteerDbId = ModelConverters.databaseIdOrNull(volunteerId);
    if (scheduleDbId == null || volunteerDbId == null) {
      throw const ValidationException(
        'Valid schedule and volunteer IDs are required.',
      );
    }
    final database = await databaseService.database;
    final adminId = await _resolveLocalUserId(database, admin);
    if (adminId == null) {
      throw AuthorizationException(
        'This administrator is not linked to a local account.',
      );
    }
    await database.transaction((transaction) async {
      final volunteers = await transaction.query(
        'users',
        columns: ['id'],
        where: "id = ? AND role = 'volunteer' AND status = 'active'",
        whereArgs: [volunteerDbId],
        limit: 1,
      );
      if (volunteers.isEmpty) {
        throw const ValidationException(
          'Only active volunteers can be assigned.',
        );
      }
      final schedules = await transaction.query(
        'feeding_schedules',
        columns: ['id', 'scheduled_start', 'scheduled_end'],
        where: "id = ? AND status = 'scheduled'",
        whereArgs: [scheduleDbId],
        limit: 1,
      );
      if (schedules.isEmpty) {
        throw NotFoundException('This schedule cannot be assigned.');
      }
      final schedule = schedules.single;
      if ((schedule['scheduled_start']! as String).compareTo(_timestamp()) <=
          0) {
        throw const ValidationException('A past schedule cannot be assigned.');
      }
      await _checkVolunteerConflict(
        transaction,
        volunteerDbId,
        schedule['scheduled_start']! as String,
        schedule['scheduled_end']! as String,
        excludingScheduleId: scheduleDbId,
      );
      final existing = await transaction.query(
        'volunteer_assignments',
        where: 'schedule_id = ? AND volunteer_user_id = ?',
        whereArgs: [scheduleDbId, volunteerDbId],
        limit: 1,
      );
      if (existing.isNotEmpty) {
        final status =
            existing.single['task_status'] as String? ??
            existing.single['status']! as String;
        if (!{'cancelled', 'missed'}.contains(status)) {
          throw const ValidationException(
            'This volunteer is already assigned to the schedule.',
          );
        }
        await transaction.update(
          'volunteer_assignments',
          {
            'status': 'assigned',
            'task_status': 'assigned',
            'assigned_by_user_id': adminId,
            'assigned_at': _timestamp(),
            'updated_at': _timestamp(),
          },
          where: 'id = ?',
          whereArgs: [existing.single['id']],
        );
      } else {
        await transaction.insert('volunteer_assignments', {
          'schedule_id': scheduleDbId,
          'volunteer_user_id': volunteerDbId,
          'assigned_by_user_id': adminId,
          'status': 'assigned',
          'task_status': 'assigned',
        });
      }
      await _logTaskAction(
        transaction,
        adminId,
        scheduleDbId,
        'administrator assigned volunteer',
        'Volunteer $volunteerDbId assigned to schedule $scheduleDbId.',
      );
      await NotificationWriter.insertUnique(
        transaction,
        userId: volunteerDbId,
        category: 'assignment',
        title: 'New feeding assignment',
        body: 'You have been assigned to a feeding duty.',
        relatedEntityType: 'feeding_schedule',
        relatedEntityId: scheduleDbId,
      );
    });
    final tasks = await getAllAssignments(admin);
    return tasks.firstWhere(
      (task) =>
          task.scheduleId == scheduleDbId.toString() &&
          task.volunteerUserId == volunteerDbId.toString(),
    );
  }

  Future<VolunteerTaskView> cancelAssignment({
    required AuthUser requester,
    required String assignmentId,
  }) async {
    if (requester.role != DashboardRole.administrator &&
        requester.role != DashboardRole.volunteer) {
      throw AuthorizationException(
        'Only administrators or the assigned volunteer can cancel a duty.',
      );
    }
    final id = ModelConverters.databaseIdOrNull(assignmentId);
    if (id == null) {
      throw const ValidationException('A valid assignment ID is required.');
    }
    final database = await databaseService.database;
    final requesterId = await _resolveLocalUserId(database, requester);
    if (requesterId == null) {
      throw AuthorizationException('Account is not linked to local data.');
    }
    final rows = await database.query(
      'volunteer_assignments',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) throw NotFoundException('Assignment not found.');
    final assignment = rows.single;
    if (requester.role == DashboardRole.volunteer &&
        assignment['volunteer_user_id'] != requesterId) {
      throw AuthorizationException('You can only cancel your own assignment.');
    }
    final currentStatus =
        assignment['task_status'] as String? ?? assignment['status']! as String;
    if ({'completed', 'missed', 'cancelled'}.contains(currentStatus)) {
      throw const ValidationException('This assignment is already finished.');
    }
    await database.transaction((transaction) async {
      await transaction.update(
        'volunteer_assignments',
        {
          'status': 'cancelled',
          'task_status': 'cancelled',
          'updated_at': _timestamp(),
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      await _logTaskAction(
        transaction,
        requesterId,
        assignment['schedule_id']! as int,
        'cancelled volunteer assignment',
        'Assignment $id was cancelled.',
      );
    });
    return _getAssignmentDetails(database, id);
  }

  Future<VolunteerProfileSummary?> getVolunteerProfile(
    AuthUser admin,
    String volunteerId,
  ) async {
    _requireRole(admin, DashboardRole.administrator);
    final id = ModelConverters.databaseIdOrNull(volunteerId);
    if (id == null) return null;
    final database = await databaseService.database;
    final rows = await database.query(
      'users',
      where: 'id = ? AND role = ?',
      whereArgs: [id, 'volunteer'],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final row = rows.single;
    return VolunteerProfileSummary(
      id: row['id'].toString(),
      fullName: row['full_name']! as String,
      email: row['email']! as String,
      phoneNumber: row['phone_number']! as String,
      status: row['status']! as String,
    );
  }

  Future<List<VolunteerActivityView>> getVolunteerActivity({
    required AuthUser requester,
    required String volunteerId,
  }) async {
    if (requester.role == DashboardRole.administrator) {
      // Admin-only profile activity lookup.
    } else if (requester.role == DashboardRole.volunteer) {
      final database = await databaseService.database;
      final localId = await _resolveLocalUserId(database, requester);
      if (localId?.toString() != volunteerId) {
        throw AuthorizationException(
          'You can only view your own volunteer activity.',
        );
      }
    } else {
      throw AuthorizationException(
        'Volunteer activity is restricted to administrators and volunteers.',
      );
    }
    final id = ModelConverters.databaseIdOrNull(volunteerId);
    if (id == null) return const [];
    final database = await databaseService.database;
    final rows = await database.rawQuery(
      '''
      SELECT logs.action AS title,
             COALESCE(logs.details, '') AS details,
             logs.created_at AS occurred_at
      FROM activity_logs AS logs
      WHERE logs.actor_user_id = ?
         OR (logs.entity_type = 'volunteer_assignment'
             AND logs.entity_id IN (
               SELECT id FROM volunteer_assignments
               WHERE volunteer_user_id = ?
             ))
      ORDER BY logs.created_at DESC
      LIMIT 50
      ''',
      [id, id],
    );
    final activity = rows
        .map(
          (row) => VolunteerActivityView(
            title: row['title']! as String,
            details: row['details']! as String,
            occurredAt: DateTime.parse(row['occurred_at']! as String),
          ),
        )
        .toList(growable: false);
    if (activity.isNotEmpty) return activity;

    final assignments = await database.rawQuery(
      '''
      SELECT assignments.status AS title,
             points.name AS details,
             COALESCE(reports.reported_at, assignments.updated_at) AS occurred_at
      FROM volunteer_assignments AS assignments
      JOIN feeding_schedules AS schedules
        ON schedules.id = assignments.schedule_id
      JOIN feeding_points AS points
        ON points.id = schedules.feeding_point_id
      LEFT JOIN feeding_reports AS reports
        ON reports.assignment_id = assignments.id
      WHERE assignments.volunteer_user_id = ?
      ORDER BY occurred_at DESC
      LIMIT 50
      ''',
      [id],
    );
    return assignments
        .map(
          (row) => VolunteerActivityView(
            title: row['title']! as String,
            details: 'Assignment: ${row['details']}',
            occurredAt: DateTime.parse(row['occurred_at']! as String),
          ),
        )
        .toList(growable: false);
  }

  VolunteerTaskView _taskFromRow(Map<String, Object?> row) => VolunteerTaskView(
    assignmentId: row['assignment_id']?.toString() ?? '',
    volunteerUserId: row['volunteer_user_id'].toString(),
    volunteerName: row['volunteer_name']! as String,
    scheduleId: row['schedule_id'].toString(),
    feedingPointName: row['feeding_point_name']! as String,
    feedingPointAddress: row['feeding_point_address']! as String,
    scheduledStart: DateTime.parse(row['scheduled_start']! as String),
    scheduledEnd: DateTime.parse(row['scheduled_end']! as String),
    assignmentStatus:
        row['task_status'] as String? ?? row['assignment_status']! as String,
    scheduleStatus: row['schedule_status']! as String,
    isAvailable: row['assignment_id'] == null || row['assignment_id'] == '',
    notes: row['notes'] as String?,
  );

  bool _canTransition(String from, String to) => switch (from) {
    'assigned' => to == 'accepted',
    'accepted' => {'in_progress', 'completed', 'missed'}.contains(to),
    'in_progress' => {'completed', 'missed'}.contains(to),
    _ => false,
  };

  Future<void> _checkVolunteerConflict(
    DatabaseExecutor database,
    int volunteerId,
    String scheduledStart,
    String scheduledEnd, {
    int? excludingScheduleId,
  }) async {
    final exclusion = excludingScheduleId == null
        ? ''
        : 'AND schedules.id != ? ';
    final args = <Object?>[
      volunteerId,
      'cancelled',
      'missed',
      scheduledEnd,
      scheduledStart,
    ];
    if (excludingScheduleId != null) args.add(excludingScheduleId);
    final conflicts = await database.rawQuery('''
      SELECT assignments.id
      FROM volunteer_assignments AS assignments
      JOIN feeding_schedules AS schedules
        ON schedules.id = assignments.schedule_id
      WHERE assignments.volunteer_user_id = ?
        AND assignments.task_status NOT IN (?, ?)
        AND schedules.status != 'cancelled'
        AND schedules.scheduled_start < ?
        AND schedules.scheduled_end > ?
        $exclusion
      LIMIT 1
      ''', args);
    if (conflicts.isNotEmpty) {
      throw const ValidationException(
        'This volunteer already has an overlapping duty.',
      );
    }
  }

  Future<void> _logTaskAction(
    DatabaseExecutor database,
    int actorId,
    int scheduleId,
    String action,
    String details,
  ) async {
    await database.insert('activity_logs', {
      'actor_user_id': actorId,
      'action': action,
      'entity_type': 'feeding_schedule',
      'entity_id': scheduleId,
      'details': details,
    });
  }

  Future<VolunteerTaskView> _getAssignmentDetails(
    Database database,
    int id,
  ) async {
    final rows = await database.rawQuery(
      '''
      SELECT assignments.id AS assignment_id,
             assignments.volunteer_user_id AS volunteer_user_id,
             volunteers.full_name AS volunteer_name,
             assignments.schedule_id AS schedule_id,
             points.name AS feeding_point_name,
             points.address AS feeding_point_address,
             schedules.scheduled_start AS scheduled_start,
             schedules.scheduled_end AS scheduled_end,
             assignments.status AS assignment_status,
             assignments.task_status AS task_status,
             schedules.status AS schedule_status,
             schedules.notes AS notes
      FROM volunteer_assignments AS assignments
      JOIN users AS volunteers ON volunteers.id = assignments.volunteer_user_id
      JOIN feeding_schedules AS schedules ON schedules.id = assignments.schedule_id
      JOIN feeding_points AS points ON points.id = schedules.feeding_point_id
      WHERE assignments.id = ?
      LIMIT 1
      ''',
      [id],
    );
    if (rows.isEmpty) throw NotFoundException('Assignment not found.');
    return _taskFromRow(rows.single);
  }

  Future<int?> _resolveLocalUserId(Database database, AuthUser user) async {
    final links = await database.query(
      'auth_user_links',
      columns: ['local_user_id'],
      where: 'auth_user_id = ?',
      whereArgs: [user.id],
      limit: 1,
    );
    if (links.isNotEmpty) {
      return links.single['local_user_id'] as int?;
    }
    final users = await database.query(
      'users',
      columns: ['id'],
      where: 'email = ? COLLATE NOCASE',
      whereArgs: [user.email.trim()],
      limit: 1,
    );
    if (users.isEmpty) return null;
    final id = users.single['id'] as int;
    await database.rawInsert(
      '''
      INSERT INTO auth_user_links
        (auth_user_id, local_user_id, normalized_email)
      VALUES (?, ?, ?)
      ON CONFLICT(auth_user_id) DO UPDATE SET
        local_user_id = COALESCE(
          auth_user_links.local_user_id, excluded.local_user_id
        ),
        normalized_email = excluded.normalized_email
      ''',
      [user.id, id, user.email.trim().toLowerCase()],
    );
    return id;
  }

  Future<void> _requireActiveVolunteer(
    Database database,
    int volunteerId,
  ) async {
    final volunteers = await database.query(
      'users',
      columns: ['id'],
      where: "id = ? AND role = 'volunteer' AND status = 'active'",
      whereArgs: [volunteerId],
      limit: 1,
    );
    if (volunteers.isEmpty) {
      throw AuthorizationException(
        'An active volunteer account is required for this duty.',
      );
    }
  }

  Future<void> _requireActiveAdministrator(
    Database database,
    int administratorId,
  ) async {
    final administrators = await database.query(
      'users',
      columns: ['id'],
      where: "id = ? AND role = 'administrator' AND status = 'active'",
      whereArgs: [administratorId],
      limit: 1,
    );
    if (administrators.isEmpty) {
      throw AuthorizationException(
        'An active administrator account is required to review reports.',
      );
    }
  }

  void _requireRole(AuthUser user, DashboardRole role) {
    if (user.role != role) {
      throw AuthorizationException(
        'This action requires ${role.label.toLowerCase()} permissions.',
      );
    }
  }

  String _timestamp() => DateTime.now().toUtc().toIso8601String();
}
