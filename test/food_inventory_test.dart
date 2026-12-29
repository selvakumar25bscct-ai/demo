import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strayspark/core/errors/app_exception.dart';
import 'package:strayspark/core/result/result.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/models/supply_inventory_model.dart';
import 'package:strayspark/models/supply_stock_movement_model.dart';
import 'package:strayspark/repositories/supply_repository.dart';
import 'package:strayspark/services/sqlite_database_service.dart';
import 'package:strayspark/services/supply_service.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('stock changes are transactional, authorized, and auditable', () async {
    final directory = await Directory.systemTemp.createTemp(
      'strayspark-food-inventory-',
    );
    final databaseService = SqliteDatabaseService(
      factory: databaseFactoryFfi,
      databasePath: path.join(directory.path, 'inventory.db'),
    );
    addTearDown(() async {
      await databaseService.close();
      await directory.delete(recursive: true);
    });

    final database = await databaseService.database;
    final adminId = await _insertUser(
      database,
      name: 'Inventory Admin',
      email: 'inventory-admin@example.org',
      phone: '+15550000001',
      role: 'administrator',
    );
    await _insertUser(
      database,
      name: 'Inventory Volunteer',
      email: 'inventory-volunteer@example.org',
      phone: '+15550000002',
      role: 'volunteer',
    );
    final feedingPointId = await database.insert('feeding_points', {
      'created_by_user_id': adminId,
      'name': 'Maple Street',
      'address': '10 Maple Street',
    });
    final admin = _authUser(
      id: 'auth-admin',
      name: 'Inventory Admin',
      email: 'inventory-admin@example.org',
      role: DashboardRole.administrator,
    );
    final volunteer = _authUser(
      id: 'auth-volunteer',
      name: 'Inventory Volunteer',
      email: 'inventory-volunteer@example.org',
      role: DashboardRole.volunteer,
    );
    final repository = SupplyRepository(
      service: SupplyService(databaseService: databaseService),
    );

    final created = await repository.createItem(
      admin: admin,
      item: SupplyInventoryModel(
        feedingPointId: feedingPointId.toString(),
        itemName: 'Kibble',
        category: 'dry_food',
        quantity: 6,
        unit: 'kg',
        lowStockThreshold: 2,
        updatedByUserId: '0',
      ),
    );
    expect(created, isA<Success<SupplyInventoryModel>>());
    final item = created.valueOrNull!;
    expect(item.quantity, 6);
    expect(item.feedingPointName, 'Maple Street');
    expect(
      (await repository.getForViewer(volunteer)).valueOrNull,
      hasLength(1),
    );

    final initialHistory = await repository.getStockHistory(
      viewer: admin,
      inventoryItemId: item.id,
    );
    expect(initialHistory.valueOrNull, hasLength(1));
    expect(
      initialHistory.valueOrNull!.single.action,
      SupplyStockAction.addition,
    );
    expect(initialHistory.valueOrNull!.single.notes, 'Opening stock');

    final used = await repository.adjustStock(
      admin: admin,
      inventoryItemId: item.id,
      quantity: 1.5,
      action: SupplyStockAction.usage,
      notes: 'Feeding visit',
    );
    expect(used.valueOrNull?.quantity, 4.5);
    expect(used.valueOrNull?.isLowStock, isFalse);

    final added = await repository.adjustStock(
      admin: admin,
      inventoryItemId: item.id,
      quantity: 2,
      action: SupplyStockAction.addition,
    );
    expect(added.valueOrNull?.quantity, 6.5);

    final overdraw = await repository.adjustStock(
      admin: admin,
      inventoryItemId: item.id,
      quantity: 7,
      action: SupplyStockAction.usage,
    );
    expect(overdraw.errorOrNull, isA<ValidationException>());
    expect(
      (await repository.inventory.getById(item.id)).valueOrNull?.quantity,
      6.5,
    );
    expect(
      (await repository.getStockHistory(
        viewer: admin,
        inventoryItemId: item.id,
      )).valueOrNull,
      hasLength(3),
    );

    final edit = SupplyInventoryModel(
      id: item.id,
      feedingPointId: item.feedingPointId,
      itemName: 'Kibble',
      category: 'wet_food',
      quantity: 6.5,
      unit: 'kg',
      lowStockThreshold: 7,
      updatedByUserId: adminId.toString(),
    );
    final updated = await repository.inventory.update(edit);
    expect(updated.valueOrNull?.category, 'wet_food');
    expect(updated.valueOrNull?.isLowStock, isTrue);

    final invalidDirectQuantityUpdate = await repository.inventory.update(
      SupplyInventoryModel(
        id: item.id,
        feedingPointId: item.feedingPointId,
        itemName: 'Kibble',
        category: 'wet_food',
        quantity: 7,
        unit: 'kg',
        lowStockThreshold: 7,
        updatedByUserId: adminId.toString(),
      ),
    );
    expect(invalidDirectQuantityUpdate.errorOrNull, isA<ValidationException>());
    final locationMove = await repository.inventory.update(
      SupplyInventoryModel(
        id: item.id,
        feedingPointId: '99999',
        itemName: 'Kibble',
        category: 'wet_food',
        quantity: 6.5,
        unit: 'kg',
        lowStockThreshold: 7,
        updatedByUserId: adminId.toString(),
      ),
    );
    expect(locationMove.errorOrNull, isA<ValidationException>());

    final deleteWithStock = await repository.deleteItem(
      admin: admin,
      inventoryItemId: item.id,
    );
    expect(deleteWithStock.errorOrNull, isA<ValidationException>());

    final unauthorized = await repository.adjustStock(
      admin: volunteer,
      inventoryItemId: item.id,
      quantity: 1,
      action: SupplyStockAction.usage,
    );
    expect(unauthorized.errorOrNull, isA<AuthorizationException>());
    final unauthorizedList = await repository.getForViewer(
      _authUser(
        id: 'auth-admin',
        name: 'Inventory Admin',
        email: 'inventory-admin@example.org',
        role: DashboardRole.volunteer,
      ),
    );
    expect(unauthorizedList.errorOrNull, isA<AuthorizationException>());

    final removed = await repository.adjustStock(
      admin: admin,
      inventoryItemId: item.id,
      quantity: 6.5,
      action: SupplyStockAction.usage,
    );
    expect(removed.valueOrNull?.quantity, 0);
    final deleted = await repository.deleteItem(
      admin: admin,
      inventoryItemId: item.id,
    );
    expect(deleted.isSuccess, isTrue);

    final retainedHistory = await database.query(
      'supply_stock_movements',
      where: 'item_name = ?',
      whereArgs: ['Kibble'],
    );
    expect(retainedHistory, hasLength(4));
    expect(
      retainedHistory.every((row) => row['inventory_item_id'] == null),
      isTrue,
    );

    final invalidQuantity = await repository.adjustStock(
      admin: admin,
      inventoryItemId: item.id,
      quantity: double.nan,
      action: SupplyStockAction.addition,
    );
    expect(invalidQuantity.errorOrNull, isA<ValidationException>());
  });
}

Future<int> _insertUser(
  Database database, {
  required String name,
  required String email,
  required String phone,
  required String role,
}) => database.insert('users', {
  'full_name': name,
  'email': email,
  'phone_number': phone,
  'password_hash': 'test-only-password-hash',
  'role': role,
});

AuthUser _authUser({
  required String id,
  required String name,
  required String email,
  required DashboardRole role,
}) => AuthUser(
  id: id,
  fullName: name,
  email: email,
  phoneNumber: '+15550000000',
  role: role,
  status: 'active',
);
