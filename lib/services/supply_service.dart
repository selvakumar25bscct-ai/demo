import 'package:sqflite/sqflite.dart';
import 'package:strayspark/core/errors/app_exception.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/models/model_converters.dart';
import 'package:strayspark/models/supply_delivery_model.dart';
import 'package:strayspark/models/supply_inventory_model.dart';
import 'package:strayspark/models/supply_request_model.dart';
import 'package:strayspark/models/supply_stock_movement_model.dart';
import 'package:strayspark/services/database_service.dart';
import 'package:strayspark/services/notification_service.dart';
import 'package:strayspark/services/sqlite_entity_service.dart';

final class SupplyService {
  SupplyService({required DatabaseService databaseService})
    : inventory = SupplyInventoryService(databaseService),
      requests = SupplyRequestService(databaseService);

  final SupplyInventoryService inventory;
  final SupplyRequestService requests;
}

final class SupplyVolunteerOption {
  const SupplyVolunteerOption({
    required this.id,
    required this.fullName,
    required this.email,
  });

  final String id;
  final String fullName;
  final String email;
}

final class SupplyLocationOption {
  const SupplyLocationOption({
    required this.id,
    required this.name,
    required this.address,
  });

  final String id;
  final String name;
  final String address;
}

final class SupplyInventoryService
    extends SqliteEntityService<SupplyInventoryModel> {
  SupplyInventoryService(DatabaseService databaseService)
    : super(
        databaseService: databaseService,
        tableName: 'supply_inventory',
        fromDatabaseRow: SupplyInventoryModel.fromDatabaseRow,
      );

  @override
  Future<SupplyInventoryModel> getById(String id) async {
    final itemId = _parseId(id);
    final database = await databaseService.database;
    final rows = await database.rawQuery(
      '''
      SELECT inventory.*, points.name AS feeding_point_name
      FROM supply_inventory AS inventory
      JOIN feeding_points AS points ON points.id = inventory.feeding_point_id
      WHERE inventory.id = ? AND points.status = 'active'
        AND points.registration_status = 'approved'
      LIMIT 1
      ''',
      [itemId],
    );
    if (rows.isEmpty) throw NotFoundException('Food item not found.');
    return SupplyInventoryModel.fromDatabaseRow(rows.single);
  }

  @override
  Future<List<SupplyInventoryModel>> getAll() async {
    final database = await databaseService.database;
    final rows = await database.rawQuery('''
      SELECT inventory.*, points.name AS feeding_point_name
      FROM supply_inventory AS inventory
      JOIN feeding_points AS points ON points.id = inventory.feeding_point_id
      WHERE points.status = 'active'
        AND points.registration_status = 'approved'
      ORDER BY points.name COLLATE NOCASE, inventory.item_name COLLATE NOCASE
      ''');
    return rows
        .map(SupplyInventoryModel.fromDatabaseRow)
        .toList(growable: false);
  }

  Future<List<SupplyInventoryModel>> getForViewer(AuthUser user) async {
    final database = await databaseService.database;
    await _requireActiveLocalUser(database, user);
    final role = _databaseRole(user.role);
    final rows = await database.rawQuery('''
      SELECT inventory.*, points.name AS feeding_point_name
      FROM supply_inventory AS inventory
      JOIN feeding_points AS points ON points.id = inventory.feeding_point_id
      ${role == 'administrator' ? '' : "WHERE points.status = 'active' AND points.registration_status = 'approved'"}
      ORDER BY points.name COLLATE NOCASE, inventory.item_name COLLATE NOCASE
      ''');
    return rows
        .map(SupplyInventoryModel.fromDatabaseRow)
        .toList(growable: false);
  }

  Future<List<SupplyLocationOption>> getLocations(AuthUser admin) async {
    final database = await databaseService.database;
    await _requireActiveAdministrator(database, admin);
    final rows = await database.query(
      'feeding_points',
      columns: ['id', 'name', 'address'],
      where: "status = 'active' AND registration_status = 'approved'",
      orderBy: 'name COLLATE NOCASE ASC',
    );
    return rows
        .map(
          (row) => SupplyLocationOption(
            id: row['id'].toString(),
            name: row['name']! as String,
            address: row['address']! as String,
          ),
        )
        .toList(growable: false);
  }

  Future<List<SupplyStockMovementModel>> getStockHistory({
    required AuthUser viewer,
    required String inventoryItemId,
  }) async {
    final itemId = _parseId(inventoryItemId);
    final database = await databaseService.database;
    await _requireActiveLocalUser(database, viewer);
    final exists = await database.query(
      'supply_inventory',
      columns: ['id'],
      where: 'id = ?',
      whereArgs: [itemId],
      limit: 1,
    );
    if (exists.isEmpty) throw NotFoundException('Food item not found.');
    final rows = await database.rawQuery(
      '''
      SELECT movements.*, users.full_name AS actor_name
      FROM supply_stock_movements AS movements
      JOIN users ON users.id = movements.actor_user_id
      WHERE movements.inventory_item_id = ?
      ORDER BY movements.created_at DESC, movements.id DESC
      ''',
      [itemId],
    );
    return rows
        .map(SupplyStockMovementModel.fromDatabaseRow)
        .toList(growable: false);
  }

  Future<SupplyInventoryModel> createForAdmin({
    required AuthUser admin,
    required SupplyInventoryModel item,
  }) async {
    final database = await databaseService.database;
    return database.transaction((transaction) async {
      final localId = await _requireActiveAdministrator(transaction, admin);
      return _createItem(transaction, item.withUpdater(localId.toString()));
    });
  }

  Future<SupplyInventoryModel> updateForAdmin({
    required AuthUser admin,
    required SupplyInventoryModel item,
  }) async {
    final database = await databaseService.database;
    return database.transaction((transaction) async {
      final localId = await _requireActiveAdministrator(transaction, admin);
      return _updateItem(transaction, item.withUpdater(localId.toString()));
    });
  }

  Future<void> deleteForAdmin({
    required AuthUser admin,
    required String inventoryItemId,
  }) async {
    final itemId = _parseId(inventoryItemId);
    final database = await databaseService.database;
    await database.transaction((transaction) async {
      final actorId = await _requireActiveAdministrator(transaction, admin);
      final rows = await transaction.query(
        'supply_inventory',
        where: 'id = ?',
        whereArgs: [itemId],
        limit: 1,
      );
      if (rows.isEmpty) throw NotFoundException('Food item not found.');
      final item = SupplyInventoryModel.fromDatabaseRow(rows.single);
      if (item.quantity != 0) {
        throw const ValidationException(
          'Use or remove all remaining stock before deleting this food item.',
        );
      }
      await transaction.delete(
        'supply_inventory',
        where: 'id = ?',
        whereArgs: [itemId],
      );
      await _logActivity(
        transaction,
        actorId: actorId,
        action: 'food_item_deleted',
        entityId: itemId,
        details: '${item.itemName} was deleted with zero stock remaining.',
      );
    });
  }

  Future<SupplyInventoryModel> adjustStock({
    required AuthUser admin,
    required String inventoryItemId,
    required double quantity,
    required SupplyStockAction action,
    String? notes,
  }) async {
    final itemId = _parseId(inventoryItemId);
    if (!quantity.isFinite || quantity <= 0) {
      throw const ValidationException(
        'Stock quantity must be a finite value greater than zero.',
      );
    }
    final database = await databaseService.database;
    return database.transaction((transaction) async {
      final actorId = await _requireActiveAdministrator(transaction, admin);
      final rows = await transaction.query(
        'supply_inventory',
        where: 'id = ?',
        whereArgs: [itemId],
        limit: 1,
      );
      if (rows.isEmpty) throw NotFoundException('Food item not found.');
      final item = SupplyInventoryModel.fromDatabaseRow(rows.single);
      final newBalance = action == SupplyStockAction.addition
          ? item.quantity + quantity
          : item.quantity - quantity;
      if (!newBalance.isFinite) {
        throw const ValidationException(
          'The resulting stock amount is too large.',
        );
      }
      if (newBalance < 0) {
        throw ValidationException(
          'Only ${_formatQuantity(item.quantity)} ${item.unit} is available.',
        );
      }
      final actorName = await _actorName(transaction, actorId);
      final now = _timestamp();
      final changed = await transaction.update(
        'supply_inventory',
        {
          'quantity': newBalance,
          'updated_by_user_id': actorId,
          'updated_at': now,
        },
        where: 'id = ? AND quantity = ?',
        whereArgs: [itemId, item.quantity],
      );
      if (changed != 1) {
        throw const ValidationException(
          'Food stock changed while this operation was in progress. Refresh and retry.',
        );
      }
      await _insertMovement(
        transaction,
        item: item,
        actorId: actorId,
        actorName: actorName,
        action: action,
        quantity: quantity,
        balanceAfter: newBalance,
        notes: notes,
      );
      await _logActivity(
        transaction,
        actorId: actorId,
        action: action == SupplyStockAction.addition
            ? 'food_stock_added'
            : 'food_stock_used',
        entityId: itemId,
        details:
            '${_formatQuantity(quantity)} ${item.unit} ${action.name} '
            'for ${item.itemName}; balance ${_formatQuantity(newBalance)}.',
      );
      return _getItem(transaction, itemId);
    });
  }

  @override
  Future<SupplyInventoryModel> create(SupplyInventoryModel item) async {
    final validation = item.validate();
    if (validation != null) throw ValidationException(validation);
    final database = await databaseService.database;
    return database.transaction((transaction) async {
      final actorId = ModelConverters.databaseId(item.updatedByUserId);
      await _requireActiveAdministratorById(transaction, actorId);
      return _createItem(transaction, item);
    });
  }

  @override
  Future<SupplyInventoryModel> update(SupplyInventoryModel item) async {
    final validation = item.validate();
    if (validation != null) throw ValidationException(validation);
    final database = await databaseService.database;
    return database.transaction((transaction) async {
      final actorId = ModelConverters.databaseId(item.updatedByUserId);
      await _requireActiveAdministratorById(transaction, actorId);
      return _updateItem(transaction, item);
    });
  }

  @override
  Future<void> delete(String id) async {
    throw const AuthorizationException(
      'Delete food items through the administrator inventory workflow.',
    );
  }

  Future<SupplyInventoryModel> _createItem(
    DatabaseExecutor database,
    SupplyInventoryModel item,
  ) async {
    final validation = item.validate();
    if (validation != null) throw ValidationException(validation);
    final actorId = ModelConverters.databaseId(item.updatedByUserId);
    await _requireActiveAdministratorById(database, actorId);
    await _requireAvailableLocation(database, item.feedingPointId);
    final row = item.toDatabaseRow()..remove('id');
    final itemId = await database.insert('supply_inventory', row);
    if (item.quantity > 0) {
      final actorName = await _actorName(database, actorId);
      await _insertMovement(
        database,
        item: item,
        inventoryItemId: itemId,
        actorId: actorId,
        actorName: actorName,
        action: SupplyStockAction.addition,
        quantity: item.quantity,
        balanceAfter: item.quantity,
        notes: 'Opening stock',
      );
    }
    await _logActivity(
      database,
      actorId: actorId,
      action: 'food_item_added',
      entityId: itemId,
      details: 'Added ${item.itemName} to food inventory.',
    );
    return _getItem(database, itemId);
  }

  Future<SupplyInventoryModel> _updateItem(
    DatabaseExecutor database,
    SupplyInventoryModel item,
  ) async {
    final validation = item.validate();
    if (validation != null) throw ValidationException(validation);
    final id = _parseId(item.id);
    final actorId = ModelConverters.databaseId(item.updatedByUserId);
    await _requireActiveAdministratorById(database, actorId);
    final existingRows = await database.query(
      'supply_inventory',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (existingRows.isEmpty) throw NotFoundException('Food item not found.');
    final existing = SupplyInventoryModel.fromDatabaseRow(existingRows.single);
    if (item.quantity != existing.quantity) {
      throw const ValidationException(
        'Use the stock addition or usage action to change quantities.',
      );
    }
    if (item.feedingPointId != existing.feedingPointId) {
      throw const ValidationException(
        'Food stock cannot be moved between feeding points. Add a separate item at the new location.',
      );
    }
    final row = item.toDatabaseRow()
      ..remove('id')
      ..remove('created_at')
      ..remove('updated_at')
      ..remove('quantity');
    final changed = await database.update(
      'supply_inventory',
      row,
      where: 'id = ?',
      whereArgs: [id],
    );
    if (changed == 0) throw NotFoundException('Food item not found.');
    await _logActivity(
      database,
      actorId: actorId,
      action: 'food_item_updated',
      entityId: id,
      details: 'Updated ${item.itemName} inventory details.',
    );
    return _getItem(database, id);
  }

  Future<SupplyInventoryModel> _getItem(
    DatabaseExecutor database,
    int itemId,
  ) async {
    final rows = await database.rawQuery(
      '''
      SELECT inventory.*, points.name AS feeding_point_name
      FROM supply_inventory AS inventory
      JOIN feeding_points AS points ON points.id = inventory.feeding_point_id
      WHERE inventory.id = ?
      LIMIT 1
      ''',
      [itemId],
    );
    if (rows.isEmpty) throw NotFoundException('Food item not found.');
    return SupplyInventoryModel.fromDatabaseRow(rows.single);
  }

  Future<void> _insertMovement(
    DatabaseExecutor database, {
    required SupplyInventoryModel item,
    int? inventoryItemId,
    required int actorId,
    required String actorName,
    required SupplyStockAction action,
    required double quantity,
    required double balanceAfter,
    String? notes,
  }) async {
    await database.insert('supply_stock_movements', {
      'inventory_item_id':
          inventoryItemId ?? ModelConverters.databaseId(item.id),
      'item_name': item.itemName.trim(),
      'category': item.category,
      'action': action.name,
      'quantity': quantity,
      'balance_after': balanceAfter,
      'unit': item.unit.trim(),
      'actor_user_id': actorId,
      'actor_name': actorName,
      'notes': notes?.trim().isEmpty == true ? null : notes?.trim(),
    });
  }

  Future<void> _requireAvailableLocation(
    DatabaseExecutor database,
    String locationId,
  ) async {
    final id = ModelConverters.databaseIdOrNull(locationId);
    if (id == null) {
      throw const ValidationException('Choose a valid feeding location.');
    }
    final rows = await database.query(
      'feeding_points',
      columns: ['id'],
      where:
          "id = ? AND status = 'active' AND registration_status = 'approved'",
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const ValidationException(
        'Choose an active, approved feeding location.',
      );
    }
  }

  Future<int> _requireActiveAdministrator(
    DatabaseExecutor database,
    AuthUser user,
  ) async {
    if (user.role != DashboardRole.administrator) {
      throw const AuthorizationException(
        'This action requires administrator permissions.',
      );
    }
    final localId = await _resolveLocalUserId(database, user);
    await _requireActiveAdministratorById(database, localId, email: user.email);
    return localId;
  }

  Future<int> _requireActiveLocalUser(
    DatabaseExecutor database,
    AuthUser user,
  ) async {
    final localId = await _resolveLocalUserId(database, user);
    final rows = await database.query(
      'users',
      columns: ['id'],
      where: 'id = ? AND role = ? AND status = ? AND email = ? COLLATE NOCASE',
      whereArgs: [
        localId,
        _databaseRole(user.role),
        'active',
        user.email.trim(),
      ],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const AuthorizationException(
        'An active account linked to this inventory is required.',
      );
    }
    return localId;
  }

  Future<void> _requireActiveAdministratorById(
    DatabaseExecutor database,
    int id, {
    String? email,
  }) async {
    final rows = await database.query(
      'users',
      columns: ['id'],
      where:
          "id = ? AND role = 'administrator' AND status = 'active'"
          '${email == null ? '' : ' AND email = ? COLLATE NOCASE'}',
      whereArgs: [id, if (email != null) email.trim()],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const AuthorizationException(
        'An active administrator account is required to manage food inventory.',
      );
    }
  }

  Future<int> _resolveLocalUserId(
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
    final linkedId = links.isEmpty
        ? null
        : links.single['local_user_id'] as int?;
    if (linkedId != null) return linkedId;
    final users = await database.query(
      'users',
      columns: ['id'],
      where: 'email = ? COLLATE NOCASE',
      whereArgs: [user.email.trim()],
      limit: 1,
    );
    if (users.isEmpty) {
      throw const AuthorizationException(
        'This account is not linked to the local inventory database.',
      );
    }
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

  Future<String> _actorName(DatabaseExecutor database, int actorId) async {
    final rows = await database.query(
      'users',
      columns: ['full_name'],
      where: 'id = ?',
      whereArgs: [actorId],
      limit: 1,
    );
    if (rows.isEmpty) throw NotFoundException('Inventory user not found.');
    return rows.single['full_name']! as String;
  }

  Future<void> _logActivity(
    DatabaseExecutor database, {
    required int actorId,
    required String action,
    required int entityId,
    required String details,
  }) async {
    await database.insert('activity_logs', {
      'actor_user_id': actorId,
      'action': action,
      'entity_type': 'supply_inventory',
      'entity_id': entityId,
      'details': details,
    });
  }

  String _databaseRole(DashboardRole role) => switch (role) {
    DashboardRole.administrator => 'administrator',
    DashboardRole.volunteer => 'volunteer',
    DashboardRole.communityMember => 'community_member',
  };

  int _parseId(String id) {
    final parsed = ModelConverters.databaseIdOrNull(id);
    if (parsed == null) {
      throw const ValidationException('A positive food item ID is required.');
    }
    return parsed;
  }

  String _timestamp() => DateTime.now().toUtc().toIso8601String();

  String _formatQuantity(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toString();
}

final class SupplyRequestService
    extends SqliteEntityService<SupplyRequestModel> {
  SupplyRequestService(DatabaseService databaseService)
    : super(
        databaseService: databaseService,
        tableName: 'supply_requests',
        fromDatabaseRow: SupplyRequestModel.fromDatabaseRow,
      );

  static const String _selectWithJoins = '''
    SELECT requests.*,
           points.name AS feeding_point_name,
           points.address AS feeding_point_address,
           requester.full_name AS requester_name,
           reviewer.full_name AS reviewer_name,
           volunteer.full_name AS assigned_volunteer_name,
           deliverer.full_name AS delivered_by_name,
           inventory.item_name AS inventory_item_name
    FROM supply_requests AS requests
    JOIN feeding_points AS points ON points.id = requests.feeding_point_id
    JOIN users AS requester ON requester.id = requests.requested_by_user_id
    LEFT JOIN users AS reviewer ON reviewer.id = requests.reviewed_by_user_id
    LEFT JOIN users AS volunteer ON volunteer.id = requests.assigned_volunteer_user_id
    LEFT JOIN users AS deliverer ON deliverer.id = requests.delivered_by_user_id
    LEFT JOIN supply_inventory AS inventory ON inventory.id = requests.inventory_item_id
  ''';

  Future<List<SupplyRequestModel>> getForViewer(AuthUser user) async {
    final database = await databaseService.database;
    final localId = await _resolveOrEnsureLocalUser(database, user);
    if (user.role == DashboardRole.administrator) {
      final rows = await database.rawQuery('''
        $_selectWithJoins
        ORDER BY
          CASE requests.status
            WHEN 'pending' THEN 0
            WHEN 'approved' THEN 1
            WHEN 'assigned' THEN 2
            WHEN 'delivered' THEN 3
            ELSE 4
          END,
          requests.requested_at DESC,
          requests.id DESC
        ''');
      return rows
          .map(SupplyRequestModel.fromDatabaseRow)
          .toList(growable: false);
    }
    if (user.role == DashboardRole.volunteer) {
      final rows = await database.rawQuery(
        '''
        $_selectWithJoins
        WHERE requests.requested_by_user_id = ?
           OR requests.assigned_volunteer_user_id = ?
        ORDER BY requests.requested_at DESC, requests.id DESC
        ''',
        [localId, localId],
      );
      return rows
          .map(SupplyRequestModel.fromDatabaseRow)
          .toList(growable: false);
    }
    throw const AuthorizationException(
      'Supply requests are available to volunteers and administrators.',
    );
  }

  Future<List<SupplyLocationOption>> getApprovedLocations(AuthUser user) async {
    final database = await databaseService.database;
    await _resolveOrEnsureLocalUser(database, user);
    final rows = await database.query(
      'feeding_points',
      columns: ['id', 'name', 'address'],
      where: "status = 'active' AND registration_status = 'approved'",
      orderBy: 'name COLLATE NOCASE ASC',
    );
    return rows
        .map(
          (row) => SupplyLocationOption(
            id: row['id'].toString(),
            name: row['name']! as String,
            address: row['address']! as String,
          ),
        )
        .toList(growable: false);
  }

  Future<List<SupplyVolunteerOption>> getActiveVolunteers(
    AuthUser admin,
  ) async {
    final database = await databaseService.database;
    await _requireAdmin(database, admin);
    final rows = await database.query(
      'users',
      columns: ['id', 'full_name', 'email'],
      where: "role = 'volunteer' AND status = 'active'",
      orderBy: 'full_name COLLATE NOCASE ASC',
    );
    return rows
        .map(
          (row) => SupplyVolunteerOption(
            id: row['id'].toString(),
            fullName: row['full_name']! as String,
            email: row['email']! as String,
          ),
        )
        .toList(growable: false);
  }

  Future<SupplyRequestModel> submitRequest({
    required AuthUser requester,
    required String feedingPointId,
    required String category,
    required String itemName,
    required double quantity,
    required String unit,
    String? description,
  }) async {
    if (requester.role != DashboardRole.volunteer &&
        requester.role != DashboardRole.administrator) {
      throw const AuthorizationException(
        'Only volunteers and administrators can submit supply requests.',
      );
    }
    final pointId = ModelConverters.databaseIdOrNull(feedingPointId);
    if (pointId == null) {
      throw const ValidationException('Choose a valid feeding point.');
    }
    if (!SupplyInventoryModel.categories.containsKey(category)) {
      throw const ValidationException('Choose a supported food category.');
    }
    final trimmedName = itemName.trim();
    if (trimmedName.isEmpty) {
      throw const ValidationException('Supply item name is required.');
    }
    if (!quantity.isFinite || quantity <= 0) {
      throw const ValidationException(
        'Requested quantity must be greater than zero.',
      );
    }
    final trimmedUnit = unit.trim();
    if (trimmedUnit.isEmpty) {
      throw const ValidationException('Supply unit is required.');
    }
    final trimmedDesc = description?.trim().isEmpty == true
        ? null
        : description?.trim();

    final database = await databaseService.database;
    return database.transaction((transaction) async {
      final localUserId = await _resolveOrEnsureLocalUser(
        transaction,
        requester,
      );
      final points = await transaction.query(
        'feeding_points',
        columns: ['id', 'name'],
        where:
            "id = ? AND status = 'active' AND registration_status = 'approved'",
        whereArgs: [pointId],
        limit: 1,
      );
      if (points.isEmpty) {
        throw const ValidationException(
          'Choose an active, approved feeding point.',
        );
      }
      final pointName = points.single['name']! as String;
      final now = _timestamp();
      final requestId = await transaction.insert('supply_requests', {
        'feeding_point_id': pointId,
        'requested_by_user_id': localUserId,
        'item_name': trimmedName,
        'category': category,
        'quantity': quantity,
        'unit': trimmedUnit,
        'status': 'pending',
        'description': trimmedDesc,
        'notes': trimmedDesc,
        'delivery_confirmed': 0,
        'requested_at': now,
      });
      await transaction.insert('activity_logs', {
        'actor_user_id': localUserId,
        'action': 'supply_request_submitted',
        'entity_type': 'supply_request',
        'entity_id': requestId,
        'details':
            'Requested ${_fmt(quantity)} $trimmedUnit of $trimmedName '
            'for $pointName.',
      });
      await NotificationWriter.notifyRole(
        transaction,
        role: 'administrator',
        category: 'supply_request',
        title: 'New food shortage reported',
        body:
            '${requester.fullName} requested ${_fmt(quantity)} $trimmedUnit '
            'of $trimmedName for $pointName.',
        relatedEntityType: 'supply_request',
        relatedEntityId: requestId,
        excludingUserId: localUserId,
      );
      return _getJoinedById(transaction, requestId);
    });
  }

  Future<SupplyRequestModel> approveRequest({
    required AuthUser admin,
    required String requestId,
    String? inventoryItemId,
    String? notes,
  }) async {
    final id = _parseId(requestId);
    final linkedInventoryId =
        inventoryItemId == null || inventoryItemId.trim().isEmpty
        ? null
        : _parseId(inventoryItemId);
    final database = await databaseService.database;
    return database.transaction((transaction) async {
      final adminId = await _requireAdmin(transaction, admin);
      final current = await _requireRequest(transaction, id);
      if (current.status != 'pending') {
        throw ValidationException(
          'Only pending requests can be approved (current: ${current.statusLabel}).',
        );
      }

      if (linkedInventoryId != null) {
        final stockRows = await transaction.query(
          'supply_inventory',
          where: 'id = ?',
          whereArgs: [linkedInventoryId],
          limit: 1,
        );
        if (stockRows.isEmpty) {
          throw NotFoundException('Selected inventory item not found.');
        }
        final stock = SupplyInventoryModel.fromDatabaseRow(stockRows.single);
        if (stock.quantity < current.quantity) {
          throw ValidationException(
            'Insufficient stock for approval. Available: '
            '${_fmt(stock.quantity)} ${stock.unit}.',
          );
        }
      }

      final now = _timestamp();
      final changed = await transaction.update(
        'supply_requests',
        {
          'status': 'approved',
          'reviewed_by_user_id': adminId,
          'inventory_item_id': linkedInventoryId ??
              ModelConverters.databaseIdOrNull(current.inventoryItemId ?? ''),
          if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
          'rejection_reason': null,
          'resolved_at': now,
          'updated_at': now,
        },
        where: "id = ? AND status = 'pending'",
        whereArgs: [id],
      );
      if (changed != 1) {
        throw const ValidationException(
          'Supply request status changed. Refresh and try again.',
        );
      }
      await transaction.insert('activity_logs', {
        'actor_user_id': adminId,
        'action': 'supply_request_approved',
        'entity_type': 'supply_request',
        'entity_id': id,
        'details': 'Approved request for ${current.itemName}.',
      });
      final updated = await _getJoinedById(transaction, id);
      await NotificationWriter.insertUnique(
        transaction,
        userId: int.parse(updated.requestedByUserId),
        category: 'supply_request',
        title: 'Supply request approved',
        body:
            'Your request for ${_fmt(updated.quantity)} ${updated.unit} '
            'of ${updated.itemName} has been approved.',
        relatedEntityType: 'supply_request',
        relatedEntityId: id,
      );
      return updated;
    });
  }

  Future<SupplyRequestModel> rejectRequest({
    required AuthUser admin,
    required String requestId,
    required String reason,
  }) async {
    final id = _parseId(requestId);
    final trimmedReason = reason.trim();
    if (trimmedReason.isEmpty) {
      throw const ValidationException('Please provide a rejection reason.');
    }
    final database = await databaseService.database;
    return database.transaction((transaction) async {
      final adminId = await _requireAdmin(transaction, admin);
      final current = await _requireRequest(transaction, id);
      if (current.status != 'pending' && current.status != 'approved') {
        throw ValidationException(
          'Cannot reject a request that is already ${current.statusLabel.toLowerCase()}.',
        );
      }
      final now = _timestamp();
      final changed = await transaction.update(
        'supply_requests',
        {
          'status': 'rejected',
          'reviewed_by_user_id': adminId,
          'rejection_reason': trimmedReason,
          'resolved_at': now,
          'updated_at': now,
        },
        where: "id = ? AND status IN ('pending', 'approved')",
        whereArgs: [id],
      );
      if (changed != 1) {
        throw const ValidationException(
          'Supply request status changed. Refresh and try again.',
        );
      }
      await transaction.insert('activity_logs', {
        'actor_user_id': adminId,
        'action': 'supply_request_rejected',
        'entity_type': 'supply_request',
        'entity_id': id,
        'details': 'Rejected request for ${current.itemName}: $trimmedReason',
      });
      final updated = await _getJoinedById(transaction, id);
      await NotificationWriter.insertUnique(
        transaction,
        userId: int.parse(updated.requestedByUserId),
        category: 'supply_request',
        title: 'Supply request rejected',
        body:
            'Your request for ${updated.itemName} was rejected: $trimmedReason',
        relatedEntityType: 'supply_request',
        relatedEntityId: id,
      );
      return updated;
    });
  }

  Future<SupplyRequestModel> assignVolunteer({
    required AuthUser admin,
    required String requestId,
    required String volunteerUserId,
  }) async {
    final id = _parseId(requestId);
    final volunteerId = _parseId(volunteerUserId);
    final database = await databaseService.database;
    return database.transaction((transaction) async {
      final adminId = await _requireAdmin(transaction, admin);
      final current = await _requireRequest(transaction, id);
      if (current.status != 'approved' && current.status != 'assigned') {
        throw ValidationException(
          'Only approved supply requests can be assigned (current: ${current.statusLabel}).',
        );
      }
      final volunteers = await transaction.query(
        'users',
        columns: ['id', 'full_name'],
        where: "id = ? AND role = 'volunteer' AND status = 'active'",
        whereArgs: [volunteerId],
        limit: 1,
      );
      if (volunteers.isEmpty) {
        throw const ValidationException(
          'Choose an active volunteer account for distribution.',
        );
      }
      final volunteerName = volunteers.single['full_name']! as String;
      final now = _timestamp();
      final changed = await transaction.update(
        'supply_requests',
        {
          'status': 'assigned',
          'assigned_volunteer_user_id': volunteerId,
          'assigned_at': now,
          'updated_at': now,
        },
        where: "id = ? AND status IN ('approved', 'assigned')",
        whereArgs: [id],
      );
      if (changed != 1) {
        throw const ValidationException(
          'Supply request status changed. Refresh and try again.',
        );
      }
      await transaction.insert('activity_logs', {
        'actor_user_id': adminId,
        'action': 'supply_request_assigned',
        'entity_type': 'supply_request',
        'entity_id': id,
        'details': 'Assigned $volunteerName to deliver ${current.itemName}.',
      });
      final updated = await _getJoinedById(transaction, id);
      await NotificationWriter.insertUnique(
        transaction,
        userId: volunteerId,
        category: 'assignment',
        title: 'Supply delivery assigned',
        body:
            'Deliver ${_fmt(updated.quantity)} ${updated.unit} of '
            '${updated.itemName} to ${updated.feedingPointName ?? 'feeding point'}.',
        relatedEntityType: 'supply_request',
        relatedEntityId: id,
      );
      final requesterId = int.parse(updated.requestedByUserId);
      if (requesterId != volunteerId) {
        await NotificationWriter.insertUnique(
          transaction,
          userId: requesterId,
          category: 'supply_request',
          title: 'Volunteer assigned to supply request',
          body:
              '$volunteerName has been assigned to deliver '
              '${updated.itemName}.',
          relatedEntityType: 'supply_request',
          relatedEntityId: id,
        );
      }
      return updated;
    });
  }

  /// Atomically confirms delivery, prevents duplicate confirmations/deductions,
  /// deducts stock from [supply_inventory], records a [supply_stock_movements]
  /// row, inserts a [supply_deliveries] row, and notifies relevant users.
  Future<SupplyDeliveryModel> confirmDelivery({
    required AuthUser admin,
    required String requestId,
    required String inventoryItemId,
    String? notes,
  }) async {
    final id = _parseId(requestId);
    final stockItemId = _parseId(inventoryItemId);
    final trimmedNotes = notes?.trim().isEmpty == true ? null : notes?.trim();

    final database = await databaseService.database;
    return database.transaction((transaction) async {
      final adminId = await _requireAdmin(transaction, admin);
      final current = await _requireRequest(transaction, id);
      if (current.deliveryConfirmed || current.status == 'delivered') {
        throw const ValidationException(
          'Delivery has already been confirmed for this supply request.',
        );
      }
      if (current.status != 'approved' && current.status != 'assigned') {
        throw ValidationException(
          'Only approved or assigned requests can be confirmed as delivered '
          '(current: ${current.statusLabel}).',
        );
      }
      final existingDelivery = await transaction.query(
        'supply_deliveries',
        columns: ['id'],
        where: 'supply_request_id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (existingDelivery.isNotEmpty) {
        throw const ValidationException(
          'A delivery record already exists for this supply request.',
        );
      }

      final stockRows = await transaction.query(
        'supply_inventory',
        where: 'id = ?',
        whereArgs: [stockItemId],
        limit: 1,
      );
      if (stockRows.isEmpty) {
        throw NotFoundException('Selected food inventory item not found.');
      }
      final stock = SupplyInventoryModel.fromDatabaseRow(stockRows.single);
      if (stock.quantity < current.quantity) {
        throw ValidationException(
          'Insufficient inventory stock. Available: '
          '${_fmt(stock.quantity)} ${stock.unit}, requested: '
          '${_fmt(current.quantity)} ${current.unit}.',
        );
      }

      final newBalance = stock.quantity - current.quantity;
      if (newBalance < 0) {
        throw const ValidationException(
          'Stock quantity cannot become negative.',
        );
      }

      final now = _timestamp();
      final stockUpdated = await transaction.update(
        'supply_inventory',
        {
          'quantity': newBalance,
          'updated_by_user_id': adminId,
          'updated_at': now,
        },
        where: 'id = ? AND quantity = ? AND quantity >= ?',
        whereArgs: [stockItemId, stock.quantity, current.quantity],
      );
      if (stockUpdated != 1) {
        throw const ValidationException(
          'Inventory stock changed concurrently. Please refresh and try again.',
        );
      }

      final requestUpdated = await transaction.update(
        'supply_requests',
        {
          'status': 'delivered',
          'delivery_confirmed': 1,
          'inventory_item_id': stockItemId,
          'delivered_by_user_id':
              ModelConverters.databaseIdOrNull(
                current.assignedVolunteerUserId ?? '',
              ) ??
              adminId,
          'delivered_at': now,
          'resolved_at': now,
          'notes': ?trimmedNotes,
          'updated_at': now,
        },
        where:
            "id = ? AND delivery_confirmed = 0 "
            "AND status IN ('approved', 'assigned')",
        whereArgs: [id],
      );
      if (requestUpdated != 1) {
        throw const ValidationException(
          'Delivery confirmation could not complete because the request changed.',
        );
      }

      final adminNameRows = await transaction.query(
        'users',
        columns: ['full_name'],
        where: 'id = ?',
        whereArgs: [adminId],
        limit: 1,
      );
      final adminName = adminNameRows.isEmpty
          ? admin.fullName
          : adminNameRows.single['full_name']! as String;

      await transaction.insert('supply_stock_movements', {
        'inventory_item_id': stockItemId,
        'item_name': stock.itemName,
        'category': stock.category,
        'action': 'usage',
        'quantity': current.quantity,
        'balance_after': newBalance,
        'unit': stock.unit,
        'actor_user_id': adminId,
        'actor_name': adminName,
        'notes':
            'Supply delivery for request #$id'
            '${trimmedNotes == null ? '' : ' — $trimmedNotes'}',
      });

      final deliveredById =
          ModelConverters.databaseIdOrNull(
            current.assignedVolunteerUserId ?? '',
          ) ??
          adminId;
      final deliveryId = await transaction.insert('supply_deliveries', {
        'supply_request_id': id,
        'inventory_item_id': stockItemId,
        'feeding_point_id': ModelConverters.databaseId(current.feedingPointId),
        'delivered_by_user_id': deliveredById,
        'confirmed_by_user_id': adminId,
        'item_name': current.itemName,
        'category': current.category,
        'quantity': current.quantity,
        'unit': current.unit,
        'stock_balance_after': newBalance,
        'notes': trimmedNotes,
        'delivered_at': now,
      });

      await transaction.insert('activity_logs', {
        'actor_user_id': adminId,
        'action': 'supply_delivery_confirmed',
        'entity_type': 'supply_request',
        'entity_id': id,
        'details':
            'Confirmed delivery of ${_fmt(current.quantity)} ${current.unit} '
            '${current.itemName}; remaining stock ${_fmt(newBalance)} ${stock.unit}.',
      });

      final pointName = current.feedingPointName ?? 'feeding point';
      await NotificationWriter.insertUnique(
        transaction,
        userId: int.parse(current.requestedByUserId),
        category: 'supply_request',
        title: 'Supply delivery confirmed',
        body:
            '${_fmt(current.quantity)} ${current.unit} of ${current.itemName} '
            'was delivered to $pointName.',
        relatedEntityType: 'supply_request',
        relatedEntityId: id,
      );
      if (current.assignedVolunteerUserId != null &&
          current.assignedVolunteerUserId != current.requestedByUserId) {
        await NotificationWriter.insertUnique(
          transaction,
          userId: int.parse(current.assignedVolunteerUserId!),
          category: 'supply_request',
          title: 'Supply delivery completed',
          body:
              'Delivery of ${current.itemName} to $pointName has been confirmed.',
          relatedEntityType: 'supply_request',
          relatedEntityId: id,
        );
      }

      final deliveryRows = await transaction.rawQuery(
        '''
        SELECT deliveries.*,
               points.name AS feeding_point_name,
               deliverer.full_name AS delivered_by_name,
               confirmer.full_name AS confirmed_by_name
        FROM supply_deliveries AS deliveries
        JOIN feeding_points AS points ON points.id = deliveries.feeding_point_id
        LEFT JOIN users AS deliverer ON deliverer.id = deliveries.delivered_by_user_id
        JOIN users AS confirmer ON confirmer.id = deliveries.confirmed_by_user_id
        WHERE deliveries.id = ?
        LIMIT 1
        ''',
        [deliveryId],
      );
      return SupplyDeliveryModel.fromDatabaseRow(deliveryRows.single);
    });
  }

  Future<List<SupplyDeliveryModel>> getDeliveries(AuthUser viewer) async {
    final database = await databaseService.database;
    final localId = await _resolveOrEnsureLocalUser(database, viewer);
    final isAdmin = viewer.role == DashboardRole.administrator;
    if (!isAdmin && viewer.role != DashboardRole.volunteer) {
      throw const AuthorizationException(
        'Delivery history is available to administrators and volunteers.',
      );
    }
    final whereClause = isAdmin
        ? ''
        : 'WHERE deliveries.delivered_by_user_id = ? '
              'OR requests.requested_by_user_id = ?';
    final args = isAdmin ? const <Object?>[] : [localId, localId];
    final rows = await database.rawQuery('''
      SELECT deliveries.*,
             points.name AS feeding_point_name,
             deliverer.full_name AS delivered_by_name,
             confirmer.full_name AS confirmed_by_name
      FROM supply_deliveries AS deliveries
      JOIN supply_requests AS requests ON requests.id = deliveries.supply_request_id
      JOIN feeding_points AS points ON points.id = deliveries.feeding_point_id
      LEFT JOIN users AS deliverer ON deliverer.id = deliveries.delivered_by_user_id
      JOIN users AS confirmer ON confirmer.id = deliveries.confirmed_by_user_id
      $whereClause
      ORDER BY deliveries.delivered_at DESC, deliveries.id DESC
      ''', args);
    return rows
        .map(SupplyDeliveryModel.fromDatabaseRow)
        .toList(growable: false);
  }

  Future<SupplyRequestModel> _requireRequest(
    DatabaseExecutor db,
    int id,
  ) async {
    final rows = await db.rawQuery(
      '''
      $_selectWithJoins
      WHERE requests.id = ?
      LIMIT 1
      ''',
      [id],
    );
    if (rows.isEmpty) throw NotFoundException('Supply request not found.');
    return SupplyRequestModel.fromDatabaseRow(rows.single);
  }

  Future<SupplyRequestModel> _getJoinedById(DatabaseExecutor db, int id) =>
      _requireRequest(db, id);

  Future<int> _requireAdmin(DatabaseExecutor db, AuthUser user) async {
    if (user.role != DashboardRole.administrator) {
      throw const AuthorizationException(
        'This action requires administrator permissions.',
      );
    }
    final localId = await _resolveOrEnsureLocalUser(db, user);
    final rows = await db.query(
      'users',
      columns: ['id'],
      where: "id = ? AND role = 'administrator' AND status = 'active'",
      whereArgs: [localId],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const AuthorizationException(
        'An active administrator account is required.',
      );
    }
    return localId;
  }

  Future<int> _resolveOrEnsureLocalUser(
    DatabaseExecutor db,
    AuthUser user,
  ) async {
    final links = await db.query(
      'auth_user_links',
      columns: ['local_user_id'],
      where: 'auth_user_id = ?',
      whereArgs: [user.id],
      limit: 1,
    );
    final linkedId = links.isEmpty
        ? null
        : links.single['local_user_id'] as int?;
    if (linkedId != null) return linkedId;

    final users = await db.query(
      'users',
      columns: ['id'],
      where: 'email = ? COLLATE NOCASE',
      whereArgs: [user.email.trim()],
      limit: 1,
    );
    int localId;
    if (users.isNotEmpty) {
      localId = users.single['id']! as int;
    } else {
      localId = await db.insert('users', {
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
    }
    await db.rawInsert(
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
      [user.id, localId, user.email.trim().toLowerCase()],
    );
    return localId;
  }

  int _parseId(String id) {
    final parsed = ModelConverters.databaseIdOrNull(id);
    if (parsed == null) {
      throw const ValidationException('A positive ID is required.');
    }
    return parsed;
  }

  String _timestamp() => DateTime.now().toUtc().toIso8601String();

  String _fmt(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toString();
}
