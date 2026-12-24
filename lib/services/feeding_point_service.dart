import 'package:sqflite/sqflite.dart';
import 'package:strayspark/core/errors/app_exception.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/models/feeding_point_model.dart';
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
      final rows = await transaction.query(
        tableName,
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      return fromDatabaseRow(rows.single);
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
