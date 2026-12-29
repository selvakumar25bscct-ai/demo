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

<<<<<<< HEAD
  Future<List<FeedingPointModel>> getForAdministrator(AuthUser user) async {
    _requireAdministrator(user);
    final database = await databaseService.database;
    final rows = await database.query(
      tableName,
      orderBy:
          "CASE registration_status WHEN 'pending' THEN 0 "
          "WHEN 'rejected' THEN 1 ELSE 2 END, id DESC",
=======
  Future<List<FeedingPointModel>> getApproved() async {
    final database = await databaseService.database;
    final rows = await database.query(
      tableName,
      where:
          "registration_status = 'approved' AND status = 'active' "
          'AND latitude IS NOT NULL AND longitude IS NOT NULL',
      orderBy: 'name COLLATE NOCASE ASC',
>>>>>>> 5344c40911ff2f0eabe8b962631308e3e4b2eac5
    );
    return rows.map(fromDatabaseRow).toList(growable: false);
  }

<<<<<<< HEAD
  Future<List<FeedingPointApprovalHistory>> getApprovalHistory(
    AuthUser user,
    String feedingPointId,
  ) async {
    _requireAdministrator(user);
    final id = _parseFeedingPointId(feedingPointId);
    final database = await databaseService.database;
    final rows = await database.rawQuery(
      '''
      SELECT history.*, users.full_name AS actor_name
      FROM feeding_point_approval_history AS history
      JOIN users ON users.id = history.actor_user_id
      WHERE history.feeding_point_id = ?
      ORDER BY history.created_at DESC, history.id DESC
      ''',
      [id],
    );
    return rows
        .map(FeedingPointApprovalHistory.fromDatabaseRow)
        .toList(growable: false);
  }

  Future<FeedingPointModel> reviewForAdministrator(
    AuthUser user,
    String feedingPointId, {
    required String registrationStatus,
    String? rejectionReason,
  }) async {
    _requireAdministrator(user);
    if (registrationStatus != 'approved' && registrationStatus != 'rejected') {
      throw const ValidationException(
        'Choose approved or rejected for the review decision.',
      );
    }
    final reason = rejectionReason?.trim();
    if (registrationStatus == 'rejected' &&
        (reason == null || reason.isEmpty)) {
      throw const ValidationException(
        'A rejection reason is required when rejecting a feeding point.',
      );
    }

    final database = await databaseService.database;
    return database.transaction((transaction) async {
      final reviewerId = await _ensureLocalUser(transaction, user);
      final id = _parseFeedingPointId(feedingPointId);
      final rows = await transaction.query(
        tableName,
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (rows.isEmpty) {
        throw NotFoundException('$tableName record not found.');
      }
      final existing = rows.single;
      if (existing['registration_status'] != 'pending') {
        throw const ValidationException(
          'Only pending feeding points can be reviewed.',
        );
      }
      final status = registrationStatus == 'approved' ? 'active' : 'inactive';
      await transaction.update(
        tableName,
        {
          'registration_status': registrationStatus,
          'rejection_reason': registrationStatus == 'rejected' ? reason : null,
          'status': status,
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      await _insertApprovalHistory(
        transaction,
        feedingPointId: id,
        actorId: reviewerId,
        previousRegistrationStatus: existing['registration_status']! as String,
        registrationStatus: registrationStatus,
        previousStatus: existing['status']! as String,
        status: status,
        rejectionReason: registrationStatus == 'rejected' ? reason : null,
      );
      return _getById(transaction, id);
    });
  }

  Future<FeedingPointModel> updateStatusForAdministrator(
    AuthUser user,
    String feedingPointId, {
    required String status,
  }) async {
    _requireAdministrator(user);
    if (status != 'active' && status != 'inactive') {
      throw const ValidationException('Choose active or inactive status.');
    }

    final database = await databaseService.database;
    return database.transaction((transaction) async {
      final reviewerId = await _ensureLocalUser(transaction, user);
      final id = _parseFeedingPointId(feedingPointId);
      final rows = await transaction.query(
        tableName,
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (rows.isEmpty) {
        throw NotFoundException('$tableName record not found.');
      }
      final existing = rows.single;
      if (existing['registration_status'] != 'approved') {
        throw const ValidationException(
          'Only approved feeding points can be activated or deactivated.',
        );
      }
      final previousStatus = existing['status']! as String;
      if (previousStatus == status) return fromDatabaseRow(existing);
      await transaction.update(
        tableName,
        {'status': status},
        where: 'id = ?',
        whereArgs: [id],
      );
      await _insertApprovalHistory(
        transaction,
        feedingPointId: id,
        actorId: reviewerId,
        previousRegistrationStatus: existing['registration_status']! as String,
        registrationStatus: existing['registration_status']! as String,
        previousStatus: previousStatus,
        status: status,
      );
      return _getById(transaction, id);
    });
  }

=======
>>>>>>> 5344c40911ff2f0eabe8b962631308e3e4b2eac5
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
        ..['registration_status'] = 'pending'
        ..['rejection_reason'] = null
        ..['status'] = 'inactive';
      final id = await transaction.insert(tableName, row);
<<<<<<< HEAD
      await _insertApprovalHistory(
        transaction,
        feedingPointId: id,
        actorId: localUserId,
        previousRegistrationStatus: null,
        registrationStatus: 'pending',
        previousStatus: null,
        status: 'inactive',
=======
      await NotificationWriter.notifyRole(
        transaction,
        role: 'administrator',
        category: 'general',
        title: 'New feeding point submitted',
        body: '${user.fullName} submitted "${submission.name}" for review.',
        relatedEntityType: 'feeding_point',
        relatedEntityId: id,
        excludingUserId: localUserId,
>>>>>>> 5344c40911ff2f0eabe8b962631308e3e4b2eac5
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
        ..['registration_status'] = 'pending'
        ..['rejection_reason'] = null
        ..['status'] = 'inactive';
      await transaction.update(
        tableName,
        row,
        where: 'id = ?',
        whereArgs: [id],
      );
      await _insertApprovalHistory(
        transaction,
        feedingPointId: id,
        actorId: localUserId,
        previousRegistrationStatus: existing['registration_status']! as String,
        registrationStatus: 'pending',
        previousStatus: existing['status']! as String,
        status: 'inactive',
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

  Future<void> _insertApprovalHistory(
    DatabaseExecutor database, {
    required int feedingPointId,
    required int actorId,
    required String? previousRegistrationStatus,
    required String registrationStatus,
    required String? previousStatus,
    required String status,
    String? rejectionReason,
  }) async {
    await database.insert('feeding_point_approval_history', {
      'feeding_point_id': feedingPointId,
      'actor_user_id': actorId,
      'previous_registration_status': previousRegistrationStatus,
      'registration_status': registrationStatus,
      'previous_status': previousStatus,
      'status': status,
      'rejection_reason': rejectionReason,
    });
  }

  Future<FeedingPointModel> _getById(DatabaseExecutor database, int id) async {
    final rows = await database.query(
      tableName,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) throw NotFoundException('$tableName record not found.');
    return fromDatabaseRow(rows.single);
  }

  void _requireAdministrator(AuthUser user) {
    if (user.role != DashboardRole.administrator) {
      throw const AuthorizationException(
        'Administrator access is required to review feeding points.',
      );
    }
  }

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
