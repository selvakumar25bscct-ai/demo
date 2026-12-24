import 'package:strayspark/models/profile_activity.dart';
import 'package:strayspark/services/database_service.dart';

abstract interface class ProfileActivitySource {
  Future<VolunteerActivitySummary> load({
    required String authUserId,
    required String email,
  });
}

final class ProfileActivityService implements ProfileActivitySource {
  const ProfileActivityService({required this.databaseService});

  final DatabaseService databaseService;

  @override
  Future<VolunteerActivitySummary> load({
    required String authUserId,
    required String email,
  }) async {
    final database = await databaseService.database;
    return database.transaction((transaction) async {
      final existingLinks = await transaction.query(
        'auth_user_links',
        columns: ['local_user_id'],
        where: 'auth_user_id = ?',
        whereArgs: [authUserId],
        limit: 1,
      );
      var localUserId = existingLinks.isEmpty
          ? null
          : existingLinks.single['local_user_id'] as int?;

      if (localUserId == null) {
        final matchingUsers = await transaction.query(
          'users',
          columns: ['id'],
          where: 'email = ? COLLATE NOCASE AND status = ?',
          whereArgs: [email.trim(), 'active'],
          limit: 1,
        );
        if (matchingUsers.isNotEmpty) {
          localUserId = matchingUsers.single['id'] as int;
        }
      }

      await transaction.rawInsert(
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
        [authUserId, localUserId, email.trim().toLowerCase()],
      );

      if (localUserId == null) {
        return const VolunteerActivitySummary(
          isLinkedToLocalData: false,
          totalAssignments: 0,
          completedDuties: 0,
          recentActivity: [],
        );
      }

      final counts = await transaction.rawQuery(
        '''
        SELECT COUNT(DISTINCT assignments.id) AS total_assignments,
               COUNT(DISTINCT CASE
                 WHEN assignments.status = 'completed'
                   OR reports.outcome = 'completed'
                 THEN assignments.id
               END) AS completed_duties
        FROM volunteer_assignments AS assignments
        LEFT JOIN feeding_reports AS reports
          ON reports.assignment_id = assignments.id
        WHERE assignments.volunteer_user_id = ?
        ''',
        [localUserId],
      );
      final recentRows = await transaction.rawQuery(
        '''
        SELECT points.name AS feeding_point_name,
               COALESCE(reports.reported_at, assignments.updated_at,
                        assignments.assigned_at) AS activity_at,
               COALESCE(reports.outcome, assignments.status) AS activity_status,
               CASE
                 WHEN assignments.status = 'completed'
                   OR reports.outcome = 'completed'
                 THEN 1 ELSE 0
               END AS is_completed
        FROM volunteer_assignments AS assignments
        JOIN feeding_schedules AS schedules
          ON schedules.id = assignments.schedule_id
        JOIN feeding_points AS points
          ON points.id = schedules.feeding_point_id
        LEFT JOIN feeding_reports AS reports
          ON reports.assignment_id = assignments.id
        WHERE assignments.volunteer_user_id = ?
        ORDER BY activity_at DESC, assignments.id DESC
        LIMIT 10
        ''',
        [localUserId],
      );

      return VolunteerActivitySummary(
        isLinkedToLocalData: true,
        totalAssignments: counts.single['total_assignments']! as int,
        completedDuties: counts.single['completed_duties']! as int,
        recentActivity: recentRows
            .map(
              (row) => VolunteerActivityEntry(
                feedingPointName: row['feeding_point_name']! as String,
                activityAt: DateTime.parse(row['activity_at']! as String),
                status: row['activity_status']! as String,
                isCompleted: row['is_completed'] == 1,
              ),
            )
            .toList(growable: false),
      );
    });
  }
}
