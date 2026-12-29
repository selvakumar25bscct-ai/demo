import 'package:sqflite/sqflite.dart';
import 'package:strayspark/core/errors/app_exception.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/models/model_converters.dart';
import 'package:strayspark/models/notification_model.dart';
import 'package:strayspark/services/sqlite_entity_service.dart';

/// Shared transactional helper for inserting deduplicated notifications from
/// domain services without duplicating SQL across modules.
abstract final class NotificationWriter {
  static Future<bool> insertUnique(
    DatabaseExecutor db, {
    required int userId,
    required String category,
    required String title,
    required String body,
    String? relatedEntityType,
    int? relatedEntityId,
    bool dedupeOnlyUnread = false,
  }) async {
    final trimmedTitle = title.trim();
    final trimmedBody = body.trim();
    if (trimmedTitle.isEmpty || trimmedBody.isEmpty) return false;

    final readClause = dedupeOnlyUnread ? ' AND read_at IS NULL' : '';
    final entityTypeClause = relatedEntityType == null
        ? 'related_entity_type IS NULL'
        : 'related_entity_type = ?';
    final entityIdClause = relatedEntityId == null
        ? 'related_entity_id IS NULL'
        : 'related_entity_id = ?';
    final existing = await db.query(
      'notifications',
      columns: ['id'],
      where:
          'user_id = ? AND category = ? AND title = ? AND body = ? '
          'AND $entityTypeClause AND $entityIdClause$readClause',
      whereArgs: [
        userId,
        category,
        trimmedTitle,
        trimmedBody,
        ?relatedEntityType,
        ?relatedEntityId,
      ],
      limit: 1,
    );
    if (existing.isNotEmpty) return false;

    await db.insert('notifications', {
      'user_id': userId,
      'category': category,
      'title': trimmedTitle,
      'body': trimmedBody,
      'related_entity_type': relatedEntityType,
      'related_entity_id': relatedEntityId,
    });
    return true;
  }

  static Future<int> notifyRole(
    DatabaseExecutor db, {
    required String role,
    required String category,
    required String title,
    required String body,
    String? relatedEntityType,
    int? relatedEntityId,
    int? excludingUserId,
    bool dedupeOnlyUnread = false,
  }) async {
    final users = await db.query(
      'users',
      columns: ['id'],
      where:
          "role = ? AND status = 'active'"
          '${excludingUserId == null ? '' : ' AND id != ?'}',
      whereArgs: [role, ?excludingUserId],
    );
    var count = 0;
    for (final row in users) {
      final inserted = await insertUnique(
        db,
        userId: row['id']! as int,
        category: category,
        title: title,
        body: body,
        relatedEntityType: relatedEntityType,
        relatedEntityId: relatedEntityId,
        dedupeOnlyUnread: dedupeOnlyUnread,
      );
      if (inserted) count++;
    }
    return count;
  }

  static Future<int> notifyAllActive(
    DatabaseExecutor db, {
    required String category,
    required String title,
    required String body,
    String? relatedEntityType,
    int? relatedEntityId,
  }) async {
    final users = await db.query(
      'users',
      columns: ['id'],
      where: "status = 'active'",
    );
    var count = 0;
    for (final row in users) {
      final inserted = await insertUnique(
        db,
        userId: row['id']! as int,
        category: category,
        title: title,
        body: body,
        relatedEntityType: relatedEntityType,
        relatedEntityId: relatedEntityId,
      );
      if (inserted) count++;
    }
    return count;
  }

  /// Generates idempotent upcoming-schedule and missed-duty notifications
  /// based on the current UTC time.
  static Future<void> syncScheduleAlerts(
    DatabaseExecutor db, {
    DateTime? nowUtc,
  }) async {
    final now = (nowUtc ?? DateTime.now()).toUtc();
    final upcomingCutoff = now.add(const Duration(hours: 24));
    final nowIso = now.toIso8601String();
    final cutoffIso = upcomingCutoff.toIso8601String();

    final upcomingRows = await db.rawQuery(
      '''
      SELECT assignments.volunteer_user_id AS volunteer_id,
             schedules.id AS schedule_id,
             schedules.scheduled_start AS scheduled_start,
             points.name AS point_name
      FROM volunteer_assignments AS assignments
      JOIN feeding_schedules AS schedules
        ON schedules.id = assignments.schedule_id
      JOIN feeding_points AS points
        ON points.id = schedules.feeding_point_id
      WHERE schedules.status = 'scheduled'
        AND assignments.task_status IN ('assigned', 'accepted')
        AND schedules.scheduled_start >= ?
        AND schedules.scheduled_start <= ?
      ''',
      [nowIso, cutoffIso],
    );
    for (final row in upcomingRows) {
      final scheduleId = row['schedule_id']! as int;
      final pointName = row['point_name']! as String;
      final start = DateTime.parse(row['scheduled_start']! as String).toLocal();
      final when =
          '${start.year}-${start.month.toString().padLeft(2, '0')}-'
          '${start.day.toString().padLeft(2, '0')} '
          '${start.hour.toString().padLeft(2, '0')}:'
          '${start.minute.toString().padLeft(2, '0')}';
      await insertUnique(
        db,
        userId: row['volunteer_id']! as int,
        category: 'schedule',
        title: 'Upcoming feeding duty',
        body: 'Scheduled feeding at $pointName starts at $when.',
        relatedEntityType: 'feeding_schedule',
        relatedEntityId: scheduleId,
      );
    }

    final missedRows = await db.rawQuery(
      '''
      SELECT assignments.id AS assignment_id,
             assignments.volunteer_user_id AS volunteer_id,
             volunteers.full_name AS volunteer_name,
             schedules.id AS schedule_id,
             points.name AS point_name
      FROM volunteer_assignments AS assignments
      JOIN users AS volunteers
        ON volunteers.id = assignments.volunteer_user_id
      JOIN feeding_schedules AS schedules
        ON schedules.id = assignments.schedule_id
      JOIN feeding_points AS points
        ON points.id = schedules.feeding_point_id
      WHERE (
        assignments.task_status = 'missed'
        OR (
          schedules.status = 'scheduled'
          AND assignments.task_status IN ('assigned', 'accepted')
          AND schedules.scheduled_end < ?
        )
      )
      ''',
      [nowIso],
    );
    for (final row in missedRows) {
      final scheduleId = row['schedule_id']! as int;
      final pointName = row['point_name']! as String;
      final volunteerId = row['volunteer_id']! as int;
      final volunteerName = row['volunteer_name']! as String;
      await insertUnique(
        db,
        userId: volunteerId,
        category: 'schedule',
        title: 'Missed feeding duty',
        body: 'The feeding duty at $pointName was missed.',
        relatedEntityType: 'feeding_schedule',
        relatedEntityId: scheduleId,
      );
      await notifyRole(
        db,
        role: 'administrator',
        category: 'schedule',
        title: 'Missed feeding duty alert',
        body: '$volunteerName missed the feeding duty at $pointName.',
        relatedEntityType: 'feeding_schedule',
        relatedEntityId: scheduleId,
      );
    }
  }
}

final class NotificationService extends SqliteEntityService<NotificationModel> {
  const NotificationService({required super.databaseService})
    : super(
        tableName: 'notifications',
        fromDatabaseRow: NotificationModel.fromDatabaseRow,
      );

  Future<List<NotificationModel>> getForUser(
    AuthUser user, {
    bool syncAlerts = true,
  }) async {
    final database = await databaseService.database;
    final localUserId = await _resolveLocalUserId(database, user);
    if (localUserId == null) return const [];
    if (syncAlerts) {
      await NotificationWriter.syncScheduleAlerts(database);
    }
    final rows = await database.query(
      tableName,
      where: 'user_id = ?',
      whereArgs: [localUserId],
      orderBy: 'created_at DESC, id DESC',
    );
    return rows.map(fromDatabaseRow).toList(growable: false);
  }

  Future<int> getUnreadCount(AuthUser user) async {
    final database = await databaseService.database;
    final localUserId = await _resolveLocalUserId(database, user);
    if (localUserId == null) return 0;
    final rows = await database.rawQuery(
      'SELECT COUNT(*) AS count FROM notifications '
      'WHERE user_id = ? AND read_at IS NULL',
      [localUserId],
    );
    return (rows.single['count'] as int?) ?? 0;
  }

  Future<NotificationModel> markAsRead({
    required AuthUser user,
    required String notificationId,
  }) async {
    final id = ModelConverters.databaseIdOrNull(notificationId);
    if (id == null) {
      throw const ValidationException('A valid notification ID is required.');
    }
    final database = await databaseService.database;
    final localUserId = await _resolveLocalUserId(database, user);
    if (localUserId == null) {
      throw const AuthorizationException(
        'This account is not linked to local notifications.',
      );
    }
    final rows = await database.query(
      tableName,
      where: 'id = ? AND user_id = ?',
      whereArgs: [id, localUserId],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw NotFoundException('Notification not found.');
    }
    if (rows.single['read_at'] == null) {
      await database.update(
        tableName,
        {'read_at': DateTime.now().toUtc().toIso8601String()},
        where: 'id = ? AND user_id = ?',
        whereArgs: [id, localUserId],
      );
    }
    final updated = await database.query(
      tableName,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return fromDatabaseRow(updated.single);
  }

  Future<int> markAllAsRead(AuthUser user) async {
    final database = await databaseService.database;
    final localUserId = await _resolveLocalUserId(database, user);
    if (localUserId == null) return 0;
    return database.update(
      tableName,
      {'read_at': DateTime.now().toUtc().toIso8601String()},
      where: 'user_id = ? AND read_at IS NULL',
      whereArgs: [localUserId],
    );
  }

  Future<int> sendAnnouncement({
    required AuthUser admin,
    required String title,
    required String body,
    String? targetRole,
  }) async {
    if (admin.role != DashboardRole.administrator) {
      throw const AuthorizationException(
        'Only administrators can send announcements.',
      );
    }
    final trimmedTitle = title.trim();
    final trimmedBody = body.trim();
    if (trimmedTitle.isEmpty) {
      throw const ValidationException('Announcement title is required.');
    }
    if (trimmedBody.isEmpty) {
      throw const ValidationException('Announcement message is required.');
    }
    const supportedRoles = {'administrator', 'volunteer', 'community_member'};
    if (targetRole != null && !supportedRoles.contains(targetRole)) {
      throw const ValidationException('Choose a supported audience.');
    }

    final database = await databaseService.database;
    return database.transaction((transaction) async {
      final adminId = await _requireActiveAdmin(transaction, admin);
      final count = targetRole == null
          ? await NotificationWriter.notifyAllActive(
              transaction,
              category: 'general',
              title: trimmedTitle,
              body: trimmedBody,
            )
          : await NotificationWriter.notifyRole(
              transaction,
              role: targetRole,
              category: 'general',
              title: trimmedTitle,
              body: trimmedBody,
            );
      await transaction.insert('activity_logs', {
        'actor_user_id': adminId,
        'action': 'announcement_sent',
        'entity_type': 'system',
        'entity_id': null,
        'details':
            'Sent "$trimmedTitle" to ${targetRole ?? 'all active users'} '
            '($count recipient${count == 1 ? '' : 's'}).',
      });
      return count;
    });
  }

  Future<int?> _resolveLocalUserId(
    DatabaseExecutor database,
    AuthUser user,
  ) async {
    final links = await database.query(
      'auth_user_links',
      columns: ['local_user_id'],
      where: 'auth_user_id = ?',
      whereArgs: [user.id],
      limit: 1,
    );
    if (links.isNotEmpty) {
      final id = links.single['local_user_id'] as int?;
      if (id != null) return id;
    }
    final users = await database.query(
      'users',
      columns: ['id'],
      where: 'email = ? COLLATE NOCASE',
      whereArgs: [user.email.trim()],
      limit: 1,
    );
    if (users.isEmpty) return null;
    final id = users.single['id']! as int;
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

  Future<int> _requireActiveAdmin(
    DatabaseExecutor database,
    AuthUser admin,
  ) async {
    final id = await _resolveLocalUserId(database, admin);
    if (id == null) {
      throw const AuthorizationException(
        'Administrator account is not linked to the local database.',
      );
    }
    final rows = await database.query(
      'users',
      columns: ['id'],
      where: "id = ? AND role = 'administrator' AND status = 'active'",
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const AuthorizationException(
        'An active administrator account is required.',
      );
    }
    return id;
  }
}
