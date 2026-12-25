import 'package:sqflite/sqflite.dart';
import 'package:strayspark/core/errors/app_exception.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/models/feeding_point_model.dart';
import 'package:strayspark/services/notification_service.dart';
import 'package:strayspark/services/sqlite_entity_service.dart';

final class FeedingPointService extends SqliteEntityService<FeedingPointModel> {
  const FeedingPointService({required super.databaseService})
    : super(
        tableName: 'feeding_points',
        fromDatabaseRow: FeedingPointModel.fromDatabaseRow,
      );

  Future<List<FeedingPointModel>> getForUser(AuthUser user) async {
    final database = await databaseService.database;
    return database.transaction((transaction) async {
      final localUserId = await _ensureLocalUser(transaction, user);
      final rows = await transaction.query(
        tableName,
        where: 'created_by_auth_user_id = ? OR created_by_user_id = ?',
        whereArgs: [user.id, localUserId],
        orderBy: 'id DESC',
      );
      return rows.map(fromDatabaseRow).toList(growable: false);
    });
  }

  Future<List<FeedingPointModel>> getApproved() async {
    final database = await databaseService.database;
    final rows = await database.query(
      tableName,
      where:
          "registration_status = 'approved' AND status = 'active' "
          'AND latitude IS NOT NULL AND longitude IS NOT NULL',
      orderBy: 'name COLLATE NOCASE ASC',
    );
    return rows.map(fromDatabaseRow).toList(growable: false);
  }

  Future<FeedingPointModel> createForUser(
    AuthUser user,
    FeedingPointModel item,
  ) async {
    if (item.id.isNotEmpty) {
      throw const ValidationException(
        'A new feeding point cannot have an existing ID.',
      );
    }
    final database = await databaseService.database;
    return database.transaction((transaction) async {
      final localUserId = await _ensureLocalUser(transaction, user);
      final submission = item.withCreator(
        userId: localUserId.toString(),
        authUserId: user.id,
      );
      _validateFeedingPoint(submission);
      await _checkDuplicate(transaction, submission);
      final row = submission.toDatabaseRow()
        ..remove('id')
        ..['registration_status'] = 'pending';
      final id = await transaction.insert(tableName, row);
      await NotificationWriter.notifyRole(
        transaction,
        role: 'administrator',
        category: 'general',
        title: 'New feeding point submitted',
        body: '${user.fullName} submitted "${submission.name}" for review.',
        relatedEntityType: 'feeding_point',
        relatedEntityId: id,
        excludingUserId: localUserId,
      );
      final rows = await transaction.query(
        tableName,
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      return fromDatabaseRow(rows.single);
    });
  }

  Future<List<FeedingPointModel>> getAllForAdmin(AuthUser admin) async {
    if (admin.role != DashboardRole.administrator) {
      throw const AuthorizationException(
        'Only administrators can review all feeding points.',
      );
    }
    final database = await databaseService.database;
    await _ensureLocalUser(database, admin);
    final rows = await database.rawQuery('''
      SELECT *
      FROM $tableName
      ORDER BY
        CASE registration_status
          WHEN 'pending' THEN 0
          WHEN 'approved' THEN 1
          ELSE 2
        END,
        id DESC
    ''');
    return rows.map(fromDatabaseRow).toList(growable: false);
  }

  Future<FeedingPointModel> reviewFeedingPoint({
    required AuthUser admin,
    required String feedingPointId,
    required bool approve,
    String? reason,
  }) async {
    if (admin.role != DashboardRole.administrator) {
      throw const AuthorizationException(
        'Only administrators can approve or reject feeding points.',
      );
    }
    final id = _parseFeedingPointId(feedingPointId);
    final trimmedReason = reason?.trim().isEmpty == true ? null : reason?.trim();
    if (!approve && trimmedReason == null) {
      throw const ValidationException(
        'Please provide a reason when rejecting a feeding point.',
      );
    }
    final database = await databaseService.database;
    return database.transaction((transaction) async {
      final adminId = await _ensureLocalUser(transaction, admin);
      final existingRows = await transaction.query(
        tableName,
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (existingRows.isEmpty) {
        throw NotFoundException('Feeding point not found.');
      }
      final existing = fromDatabaseRow(existingRows.single);
      final newStatus = approve ? 'approved' : 'rejected';
      await transaction.update(
        tableName,
        {
          'registration_status': newStatus,
          'review_note': trimmedReason,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      await transaction.insert('activity_logs', {
        'actor_user_id': adminId,
        'action': approve ? 'feeding_point_approved' : 'feeding_point_rejected',
        'entity_type': 'feeding_point',
        'entity_id': id,
        'details': approve
            ? 'Approved feeding point "${existing.name}".'
            : 'Rejected feeding point "${existing.name}": $trimmedReason',
      });
      final creatorId = int.tryParse(existing.createdByUserId);
      if (creatorId != null && creatorId > 0) {
        await NotificationWriter.insertUnique(
          transaction,
          userId: creatorId,
          category: 'general',
          title: approve
              ? 'Feeding point approved'
              : 'Feeding point rejected',
          body: approve
              ? '"${existing.name}" has been approved and is now live on the map.'
              : '"${existing.name}" was rejected: $trimmedReason',
          relatedEntityType: 'feeding_point',
          relatedEntityId: id,
        );
      }
      final updatedRows = await transaction.query(
        tableName,
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      return fromDatabaseRow(updatedRows.single);
    });
  }

  Future<FeedingPointModel> updateForUser(
    AuthUser user,
    FeedingPointModel item,
  ) async {
    final database = await databaseService.database;
    return database.transaction((transaction) async {
      final localUserId = await _ensureLocalUser(transaction, user);
      final id = _parseFeedingPointId(item.id);
      final existingRows = await transaction.query(
        tableName,
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (existingRows.isEmpty) {
        throw NotFoundException('$tableName record not found.');
      }

      final existing = existingRows.single;
      final belongsToUser =
          existing['created_by_auth_user_id'] == user.id ||
          existing['created_by_user_id'] == localUserId;
      if (!belongsToUser) {
        throw const AuthorizationException(
          'You can only edit feeding points you submitted.',
        );
      }

      final submission = item.withCreator(
        userId: localUserId.toString(),
        authUserId: user.id,
      );
      _validateFeedingPoint(submission);
      await _checkDuplicate(transaction, submission, excludingId: id);
      final row = submission.toDatabaseRow()
        ..remove('id')
        ..remove('created_at')
        ..remove('updated_at')
        ..['registration_status'] = 'pending';
      await transaction.update(
        tableName,
        row,
        where: 'id = ?',
        whereArgs: [id],
      );
      final updatedRows = await transaction.query(
        tableName,
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      return fromDatabaseRow(updatedRows.single);
    });
  }

  Future<int> _ensureLocalUser(DatabaseExecutor database, AuthUser user) async {
    final existingLinks = await database.query(
      'auth_user_links',
      columns: ['local_user_id'],
      where: 'auth_user_id = ?',
      whereArgs: [user.id],
      limit: 1,
    );
    var localUserId = existingLinks.isEmpty
        ? null
        : existingLinks.single['local_user_id'] as int?;

    if (localUserId == null) {
      final matchingUsers = await database.query(
        'users',
        columns: ['id'],
        where: 'email = ? COLLATE NOCASE',
        whereArgs: [user.email.trim()],
        limit: 1,
      );
      if (matchingUsers.isNotEmpty) {
        localUserId = matchingUsers.single['id'] as int;
      }
    }

    localUserId ??= await database.insert('users', {
      'full_name': user.fullName.trim(),
      'email': user.email.trim(),
      'phone_number': user.phoneNumber.trim(),
      'password_hash': 'auth-managed:${user.id}',
      'role': _localRole(user.role),
      'status': 'active',
    });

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
      [user.id, localUserId, user.email.trim().toLowerCase()],
    );
    return localUserId;
  }

  Future<void> _checkDuplicate(
    DatabaseExecutor database,
    FeedingPointModel item, {
    int? excludingId,
  }) async {
    final exclusion = excludingId == null ? '' : ' AND id != ?';
    final whereArgs = <Object?>[item.name, item.address];
    if (excludingId != null) whereArgs.add(excludingId);
    final duplicates = await database.query(
      tableName,
      columns: ['id'],
      where:
          'lower(trim(name)) = lower(trim(?)) AND '
          'lower(trim(address)) = lower(trim(?))$exclusion',
      whereArgs: whereArgs,
      limit: 1,
    );
    if (duplicates.isNotEmpty) {
      throw const ValidationException(
        'A feeding point with this name and address is already registered.',
      );
    }
  }

  String _localRole(DashboardRole role) => switch (role) {
    DashboardRole.administrator => 'administrator',
    DashboardRole.volunteer => 'volunteer',
    DashboardRole.communityMember => 'community_member',
  };

  void _validateFeedingPoint(FeedingPointModel item) {
    final message = item.validate();
    if (message != null) throw ValidationException(message);
  }

  int _parseFeedingPointId(String id) {
    final parsed = int.tryParse(id);
    if (parsed == null || parsed <= 0) {
      throw const ValidationException('A positive record ID is required.');
    }
    return parsed;
  }
}
