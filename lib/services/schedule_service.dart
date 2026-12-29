import 'package:sqflite/sqflite.dart';
import 'package:strayspark/core/errors/app_exception.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/models/feeding_schedule_model.dart';
import 'package:strayspark/models/model_converters.dart';
import 'package:strayspark/services/database_service.dart';
import 'package:strayspark/services/notification_service.dart';

final class ScheduleService {
  const ScheduleService({required this.databaseService});

  final DatabaseService databaseService;

  Future<List<FeedingScheduleView>> getForViewer(AuthUser user) async {
    final database = await databaseService.database;
    final localUserId = await _resolveLocalUserId(database, user);
    late final String join;
    late final List<Object?> args;
    if (user.role == DashboardRole.administrator) {
      join = '';
      args = const [];
    } else if (user.role == DashboardRole.volunteer && localUserId != null) {
      join =
          'JOIN volunteer_assignments AS my_assignments '
          'ON my_assignments.schedule_id = schedules.id '
          'AND my_assignments.volunteer_user_id = ? ';
      args = [localUserId];
    } else {
      throw AuthorizationException(
        'Only administrators and volunteers can view schedules.',
      );
    }
    final rows = await database.rawQuery('''
      SELECT schedules.*,
             points.name AS feeding_point_name,
             points.address AS feeding_point_address
      FROM feeding_schedules AS schedules
      JOIN feeding_points AS points
        ON points.id = schedules.feeding_point_id
      $join
      ORDER BY schedules.scheduled_start ASC, schedules.id ASC
      ''', args);
    final views = <FeedingScheduleView>[];
    for (final row in rows) {
      final assignmentRows = await database.rawQuery(
        '''
        SELECT assignments.volunteer_user_id AS volunteer_id,
               users.full_name AS volunteer_name
        FROM volunteer_assignments AS assignments
        JOIN users ON users.id = assignments.volunteer_user_id
        WHERE assignments.schedule_id = ?
        ORDER BY users.full_name COLLATE NOCASE ASC
        ''',
        [row['id']],
      );
      views.add(
        FeedingScheduleView(
          id: row['id'].toString(),
          feedingPointId: row['feeding_point_id'].toString(),
          feedingPointName: row['feeding_point_name']! as String,
          feedingPointAddress: row['feeding_point_address']! as String,
          scheduledStart: DateTime.parse(row['scheduled_start']! as String),
          scheduledEnd: DateTime.parse(row['scheduled_end']! as String),
          frequency: row['frequency'] as String? ?? 'once',
          status: row['status']! as String,
          notes: row['notes'] as String?,
          assignedVolunteerIds: assignmentRows
              .map((item) => item['volunteer_id'].toString())
              .toList(growable: false),
          assignedVolunteerNames: assignmentRows
              .map((item) => item['volunteer_name']! as String)
              .toList(growable: false),
        ),
      );
    }
    return views;
  }

  Future<List<FeedingPointScheduleOption>> getLocations(AuthUser admin) async {
    _requireAdmin(admin);
    final database = await databaseService.database;
    final rows = await database.query(
      'feeding_points',
      columns: ['id', 'name', 'address'],
      where: "registration_status = 'approved' AND status = 'active'",
      orderBy: 'name COLLATE NOCASE ASC',
    );
    return rows
        .map(
          (row) => FeedingPointScheduleOption(
            id: row['id'].toString(),
            name: row['name']! as String,
            address: row['address']! as String,
          ),
        )
        .toList(growable: false);
  }

  Future<List<VolunteerScheduleOption>> getActiveVolunteers(
    AuthUser admin,
  ) async {
    _requireAdmin(admin);
    final database = await databaseService.database;
    final rows = await database.query(
      'users',
      columns: ['id', 'full_name', 'email'],
      where: "role = 'volunteer' AND status = 'active'",
      orderBy: 'full_name COLLATE NOCASE ASC',
    );
    return rows
        .map(
          (row) => VolunteerScheduleOption(
            id: row['id'].toString(),
            name: row['full_name']! as String,
            email: row['email']! as String,
          ),
        )
        .toList(growable: false);
  }

  Future<FeedingScheduleView> createLegacy(FeedingScheduleModel item) async {
    final message = item.validate();
    if (message != null) throw ValidationException(message);
    if (item.scheduledStart.isBefore(DateTime.now())) {
      throw const ValidationException(
        'A feeding schedule cannot start in the past.',
      );
    }
    final database = await databaseService.database;
    final pointId = int.parse(item.feedingPointId);
    final creatorId = int.parse(item.createdByUserId);
    await _checkDuplicate(
      database,
      pointId,
      item.scheduledStart,
      item.scheduledEnd,
    );
    final id = await database.insert('feeding_schedules', {
      'feeding_point_id': pointId,
      'created_by_user_id': creatorId,
      'scheduled_start': item.scheduledStart.toUtc().toIso8601String(),
      'scheduled_end': item.scheduledEnd.toUtc().toIso8601String(),
      'notes': item.notes?.trim(),
      'frequency': item.frequency,
      'status': item.status,
    });
    final adminRows = await database.query(
      'users',
      where: 'id = ?',
      whereArgs: [creatorId],
      limit: 1,
    );
    if (adminRows.isEmpty) {
      throw NotFoundException('Schedule creator not found.');
    }
    final row = adminRows.single;
    final admin = AuthUser(
      id: 'legacy-$creatorId',
      fullName: row['full_name']! as String,
      email: row['email']! as String,
      phoneNumber: row['phone_number']! as String,
      role: DashboardRole.administrator,
      status: row['status']! as String,
    );
    final schedules = await getForViewer(admin);
    return schedules.firstWhere((schedule) => schedule.id == id.toString());
  }

  Future<FeedingScheduleModel> getByIdLegacy(String id) async {
    final parsed = int.tryParse(id);
    if (parsed == null || parsed <= 0) {
      throw const ValidationException('A positive schedule ID is required.');
    }
    final database = await databaseService.database;
    final rows = await database.query(
      'feeding_schedules',
      where: 'id = ?',
      whereArgs: [parsed],
      limit: 1,
    );
    if (rows.isEmpty) throw NotFoundException('Feeding schedule not found.');
    return FeedingScheduleModel.fromDatabaseRow(rows.single);
  }

  Future<List<FeedingScheduleView>> createSchedule({
    required AuthUser admin,
    required String feedingPointId,
    required DateTime start,
    required DateTime end,
    required String frequency,
    required List<String> volunteerIds,
    String? notes,
  }) async {
    _requireAdmin(admin);
    _validateTimes(start, end);
    if (!FeedingScheduleModel.frequencies.contains(frequency)) {
      throw const ValidationException('Unsupported feeding frequency.');
    }
    final pointId = ModelConverters.databaseIdOrNull(feedingPointId);
    if (pointId == null) {
      throw const ValidationException('A valid feeding location is required.');
    }
    final database = await databaseService.database;
    final adminId = await _ensureLocalUser(database, admin);
    final point = await database.query(
      'feeding_points',
      columns: ['id', 'name'],
      where: 'id = ? AND registration_status = ? AND status = ?',
      whereArgs: [pointId, 'approved', 'active'],
      limit: 1,
    );
    if (point.isEmpty) {
      throw const ValidationException(
        'Choose an approved active feeding location.',
      );
    }
    final pointName = point.single['name']! as String;
    final selectedVolunteers = await _validateVolunteers(
      database,
      volunteerIds,
    );
    final occurrences = _occurrences(start, end, frequency);
    final createdIds = <int>[];
    await database.transaction((transaction) async {
      for (var index = 0; index < occurrences.length; index++) {
        final occurrence = occurrences[index];
        await _checkDuplicate(
          transaction,
          pointId,
          occurrence.start,
          occurrence.end,
        );
        for (final volunteerId in selectedVolunteers) {
          await _checkVolunteerConflict(
            transaction,
            volunteerId,
            occurrence.start,
            occurrence.end,
          );
        }
        final scheduleId = await transaction.insert('feeding_schedules', {
          'feeding_point_id': pointId,
          'created_by_user_id': adminId,
          'scheduled_start': occurrence.start.toUtc().toIso8601String(),
          'scheduled_end': occurrence.end.toUtc().toIso8601String(),
          'notes': notes?.trim(),
          'frequency': frequency,
          'status': 'scheduled',
        });
        createdIds.add(scheduleId);
        for (final volunteerId in selectedVolunteers) {
          await transaction.insert('volunteer_assignments', {
            'schedule_id': scheduleId,
            'volunteer_user_id': volunteerId,
            'assigned_by_user_id': adminId,
            'status': 'assigned',
          });
          await NotificationWriter.insertUnique(
            transaction,
            userId: volunteerId,
            category: 'assignment',
            title: 'New feeding assignment',
            body: 'You have been assigned to a feeding schedule at $pointName.',
            relatedEntityType: 'feeding_schedule',
            relatedEntityId: scheduleId,
          );
        }
      }
    });
    await database.insert('activity_logs', {
      'actor_user_id': adminId,
      'action': 'created feeding schedule',
      'entity_type': 'feeding_schedule',
      'entity_id': createdIds.first,
      'details': 'Created $frequency schedule at feeding point $pointId.',
    });
    return getForViewer(admin).then(
      (schedules) => schedules
          .where((schedule) {
            return createdIds.contains(int.parse(schedule.id));
          })
          .toList(growable: false),
    );
  }

  Future<FeedingScheduleView> updateSchedule({
    required AuthUser admin,
    required String scheduleId,
    required String feedingPointId,
    required DateTime start,
    required DateTime end,
    required String frequency,
    required List<String> volunteerIds,
    String? notes,
  }) async {
    _requireAdmin(admin);
    _validateTimes(start, end);
    if (!FeedingScheduleModel.frequencies.contains(frequency)) {
      throw const ValidationException('Unsupported feeding frequency.');
    }
    final id = ModelConverters.databaseIdOrNull(scheduleId);
    final pointId = ModelConverters.databaseIdOrNull(feedingPointId);
    if (id == null || pointId == null) {
      throw const ValidationException(
        'A valid schedule and feeding location are required.',
      );
    }
    final database = await databaseService.database;
    final adminId = await _ensureLocalUser(database, admin);
    final selectedVolunteers = await _validateVolunteers(
      database,
      volunteerIds,
    );
    final location = await database.query(
      'feeding_points',
      columns: ['id'],
      where:
          "id = ? AND registration_status = 'approved' AND status = 'active'",
      whereArgs: [pointId],
      limit: 1,
    );
    if (location.isEmpty) {
      throw const ValidationException(
        'Choose an approved active feeding location.',
      );
    }
    await database.transaction((transaction) async {
      final existing = await transaction.query(
        'feeding_schedules',
        where: "id = ? AND status = 'scheduled'",
        whereArgs: [id],
        limit: 1,
      );
      if (existing.isEmpty) {
        throw NotFoundException('Feeding schedule not found.');
      }
      await _checkDuplicate(transaction, pointId, start, end, excludingId: id);
      for (final volunteerId in selectedVolunteers) {
        await _checkVolunteerConflict(
          transaction,
          volunteerId,
          start,
          end,
          excludingScheduleId: id,
        );
      }
      await transaction.update(
        'feeding_schedules',
        {
          'feeding_point_id': pointId,
          'scheduled_start': start.toUtc().toIso8601String(),
          'scheduled_end': end.toUtc().toIso8601String(),
          'notes': notes?.trim(),
          'frequency': frequency,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      final currentAssignments = await transaction.query(
        'volunteer_assignments',
        where: 'schedule_id = ?',
        whereArgs: [id],
      );
      final byVolunteer = {
        for (final assignment in currentAssignments)
          assignment['volunteer_user_id']! as int: assignment,
      };
      final selectedIds = selectedVolunteers.toSet();
      for (final assignment in currentAssignments) {
        final volunteerId = assignment['volunteer_user_id']! as int;
        if (selectedIds.contains(volunteerId)) continue;
        final taskStatus =
            assignment['task_status'] as String? ??
            assignment['status']! as String;
        if ({'completed', 'missed', 'cancelled'}.contains(taskStatus)) {
          continue;
        }
        await transaction.update(
          'volunteer_assignments',
          {
            'status': 'cancelled',
            'task_status': 'cancelled',
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          },
          where: 'id = ?',
          whereArgs: [assignment['id']],
        );
      }
      for (final volunteerId in selectedVolunteers) {
        final current = byVolunteer[volunteerId];
        if (current == null) {
          await transaction.insert('volunteer_assignments', {
            'schedule_id': id,
            'volunteer_user_id': volunteerId,
            'assigned_by_user_id': adminId,
            'status': 'assigned',
            'task_status': 'assigned',
          });
        } else {
          final taskStatus =
              current['task_status'] as String? ?? current['status']! as String;
          if ({'cancelled', 'missed'}.contains(taskStatus)) {
            await transaction.update(
              'volunteer_assignments',
              {
                'assigned_by_user_id': adminId,
                'status': 'assigned',
                'task_status': 'assigned',
                'assigned_at': DateTime.now().toUtc().toIso8601String(),
                'updated_at': DateTime.now().toUtc().toIso8601String(),
              },
              where: 'id = ?',
              whereArgs: [current['id']],
            );
          }
        }
      }
    });
    await database.insert('activity_logs', {
      'actor_user_id': adminId,
      'action': 'updated feeding schedule',
      'entity_type': 'feeding_schedule',
      'entity_id': id,
      'details': 'Updated feeding schedule $id.',
    });
    final schedules = await getForViewer(admin);
    return schedules.firstWhere((schedule) => schedule.id == scheduleId);
  }

  Future<FeedingScheduleView> cancelSchedule({
    required AuthUser admin,
    required String scheduleId,
  }) async {
    _requireAdmin(admin);
    final id = ModelConverters.databaseIdOrNull(scheduleId);
    if (id == null) {
      throw const ValidationException('A valid schedule ID is required.');
    }
    final database = await databaseService.database;
    final adminId = await _ensureLocalUser(database, admin);
    final count = await database.update(
      'feeding_schedules',
      {
        'status': 'cancelled',
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
    if (count == 0) throw NotFoundException('Feeding schedule not found.');
    await database.update(
      'volunteer_assignments',
      {
        'status': 'cancelled',
        'task_status': 'cancelled',
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      where: "schedule_id = ? AND task_status NOT IN ('completed', 'missed')",
      whereArgs: [id],
    );
    await database.insert('activity_logs', {
      'actor_user_id': adminId,
      'action': 'cancelled feeding schedule',
      'entity_type': 'feeding_schedule',
      'entity_id': id,
      'details': 'Cancelled feeding schedule $id.',
    });
    final schedules = await getForViewer(admin);
    return schedules.firstWhere((schedule) => schedule.id == scheduleId);
  }

  Future<List<int>> _validateVolunteers(
    Database database,
    List<String> volunteerIds,
  ) async {
    final ids = volunteerIds
        .map((id) => int.tryParse(id))
        .whereType<int>()
        .toSet()
        .toList(growable: false);
    if (ids.isEmpty) return const [];
    final placeholders = List.filled(ids.length, '?').join(',');
    final rows = await database.rawQuery('''
      SELECT id FROM users
      WHERE role = 'volunteer' AND status = 'active'
        AND id IN ($placeholders)
      ''', ids);
    final valid = rows.map((row) => row['id']! as int).toSet();
    if (valid.length != ids.length) {
      throw const ValidationException(
        'Only active volunteers can be assigned.',
      );
    }
    return valid.toList(growable: false);
  }

  Future<void> _checkDuplicate(
    DatabaseExecutor database,
    int pointId,
    DateTime start,
    DateTime end, {
    int? excludingId,
  }) async {
    final exclusion = excludingId == null ? '' : ' AND id != ?';
    final args = <Object?>[
      pointId,
      'cancelled',
      end.toUtc().toIso8601String(),
      start.toUtc().toIso8601String(),
    ];
    if (excludingId != null) args.add(excludingId);
    final rows = await database.rawQuery('''
      SELECT id FROM feeding_schedules
      WHERE feeding_point_id = ?
        AND status != ?
        AND scheduled_start < ?
        AND scheduled_end > ?$exclusion
      LIMIT 1
      ''', args);
    if (rows.isNotEmpty) {
      throw const ValidationException(
        'This feeding location already has an overlapping schedule.',
      );
    }
  }

  Future<void> _checkVolunteerConflict(
    DatabaseExecutor database,
    int volunteerId,
    DateTime start,
    DateTime end, {
    int? excludingScheduleId,
  }) async {
    final exclusion = excludingScheduleId == null
        ? ''
        : 'AND schedules.id != ? ';
    final args = <Object?>[
      volunteerId,
      end.toUtc().toIso8601String(),
      start.toUtc().toIso8601String(),
    ];
    if (excludingScheduleId != null) args.add(excludingScheduleId);
    final conflicts = await database.rawQuery('''
      SELECT assignments.id
      FROM volunteer_assignments AS assignments
      JOIN feeding_schedules AS schedules
        ON schedules.id = assignments.schedule_id
      WHERE assignments.volunteer_user_id = ?
        AND assignments.task_status NOT IN ('cancelled', 'missed')
        AND schedules.status != 'cancelled'
        AND schedules.scheduled_start < ?
        AND schedules.scheduled_end > ?
        $exclusion
      LIMIT 1
      ''', args);
    if (conflicts.isNotEmpty) {
      throw const ValidationException(
        'An assigned volunteer already has an overlapping duty.',
      );
    }
  }

  List<_ScheduleOccurrence> _occurrences(
    DateTime start,
    DateTime end,
    String frequency,
  ) {
    final duration = end.difference(start);
    final count = switch (frequency) {
      'daily' => 30,
      'weekly' => 12,
      _ => 1,
    };
    final step = switch (frequency) {
      'daily' => const Duration(days: 1),
      'weekly' => const Duration(days: 7),
      _ => Duration.zero,
    };
    return [
      for (var index = 0; index < count; index++)
        _ScheduleOccurrence(
          start.add(step * index),
          start.add(step * index).add(duration),
        ),
    ];
  }

  void _validateTimes(DateTime start, DateTime end) {
    if (start.isBefore(DateTime.now())) {
      throw const ValidationException(
        'A feeding schedule cannot start in the past.',
      );
    }
    if (!end.isAfter(start)) {
      throw const ValidationException(
        'The scheduled end must be after the start.',
      );
    }
  }

  Future<int> _ensureLocalUser(Database database, AuthUser user) async {
    final links = await database.query(
      'auth_user_links',
      columns: ['local_user_id'],
      where: 'auth_user_id = ?',
      whereArgs: [user.id],
      limit: 1,
    );
    if (links.isNotEmpty && links.single['local_user_id'] != null) {
      return links.single['local_user_id']! as int;
    }
    final users = await database.query(
      'users',
      columns: ['id'],
      where: 'email = ? COLLATE NOCASE',
      whereArgs: [user.email.trim()],
      limit: 1,
    );
    if (users.isNotEmpty) {
      final id = users.single['id']! as int;
      await database.rawInsert(
        '''
        INSERT INTO auth_user_links
          (auth_user_id, local_user_id, normalized_email)
        VALUES (?, ?, ?)
        ON CONFLICT(auth_user_id) DO UPDATE SET
          local_user_id = excluded.local_user_id,
          normalized_email = excluded.normalized_email
        ''',
        [user.id, id, user.email.trim().toLowerCase()],
      );
      return id;
    }
    final id = await database.insert('users', {
      'full_name': user.fullName.trim(),
      'email': user.email.trim(),
      'phone_number': user.phoneNumber.trim(),
      'password_hash': 'auth-managed:${user.id}',
      'role': switch (user.role) {
        DashboardRole.administrator => 'administrator',
        DashboardRole.volunteer => 'volunteer',
        DashboardRole.communityMember => 'community_member',
      },
      'status': 'active',
    });
    await database.rawInsert(
      '''
      INSERT INTO auth_user_links
        (auth_user_id, local_user_id, normalized_email)
      VALUES (?, ?, ?)
      ON CONFLICT(auth_user_id) DO UPDATE SET
        local_user_id = excluded.local_user_id,
        normalized_email = excluded.normalized_email
      ''',
      [user.id, id, user.email.trim().toLowerCase()],
    );
    return id;
  }

  Future<int?> _resolveLocalUserId(Database database, AuthUser user) async {
    final links = await database.query(
      'auth_user_links',
      columns: ['local_user_id'],
      where: 'auth_user_id = ?',
      whereArgs: [user.id],
      limit: 1,
    );
    if (links.isNotEmpty) return links.single['local_user_id'] as int?;
    final users = await database.query(
      'users',
      columns: ['id'],
      where: 'email = ? COLLATE NOCASE',
      whereArgs: [user.email.trim()],
      limit: 1,
    );
    return users.isEmpty ? null : users.single['id']! as int;
  }

  void _requireAdmin(AuthUser user) {
    if (user.role != DashboardRole.administrator) {
      throw AuthorizationException(
        'Feeding schedule management requires administrator permissions.',
      );
    }
  }
}

final class FeedingPointScheduleOption {
  const FeedingPointScheduleOption({
    required this.id,
    required this.name,
    required this.address,
  });

  final String id;
  final String name;
  final String address;
}

final class VolunteerScheduleOption {
  const VolunteerScheduleOption({
    required this.id,
    required this.name,
    required this.email,
  });

  final String id;
  final String name;
  final String email;
}

final class _ScheduleOccurrence {
  const _ScheduleOccurrence(this.start, this.end);

  final DateTime start;
  final DateTime end;
}
