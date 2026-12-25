import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strayspark/core/errors/app_exception.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/models/supply_inventory_model.dart';
import 'package:strayspark/models/supply_request_model.dart';
import 'package:strayspark/repositories/supply_repository.dart';
import 'package:strayspark/services/sqlite_database_service.dart';
import 'package:strayspark/services/supply_service.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test(
    'supply request lifecycle, atomic inventory deduction, duplicate guard, and persistence',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'strayspark-supply-',
      );
      final dbPath = path.join(directory.path, 'strayspark-supply.db');
      var dbService = SqliteDatabaseService(
        factory: databaseFactoryFfi,
        databasePath: dbPath,
      );
      addTearDown(() async {
        await dbService.close();
        await directory.delete(recursive: true);
      });

      final db = await dbService.database;
      final adminDbId = await db.insert('users', {
        'full_name': 'Admin User',
        'email': 'admin@strayspark.test',
        'phone_number': '+15550001001',
        'password_hash': 'hash-1',
        'role': 'administrator',
        'status': 'active',
      });
      final volunteerDbId = await db.insert('users', {
        'full_name': 'Sam Volunteer',
        'email': 'sam@strayspark.test',
        'phone_number': '+15550001002',
        'password_hash': 'hash-2',
        'role': 'volunteer',
        'status': 'active',
      });
      final courierDbId = await db.insert('users', {
        'full_name': 'Maya Courier',
        'email': 'maya@strayspark.test',
        'phone_number': '+15550001003',
        'password_hash': 'hash-3',
        'role': 'volunteer',
        'status': 'active',
      });
      final pointId = await db.insert('feeding_points', {
        'created_by_user_id': adminDbId,
        'name': 'Harbor Corner',
        'address': '12 Harbor Rd',
        'registration_status': 'approved',
        'status': 'active',
      });

      const admin = AuthUser(
        id: 'auth-admin-1',
        fullName: 'Admin User',
        email: 'admin@strayspark.test',
        phoneNumber: '+15550001001',
        role: DashboardRole.administrator,
        status: 'active',
      );
      const volunteer = AuthUser(
        id: 'auth-vol-1',
        fullName: 'Sam Volunteer',
        email: 'sam@strayspark.test',
        phoneNumber: '+15550001002',
        role: DashboardRole.volunteer,
        status: 'active',
      );
      const community = AuthUser(
        id: 'auth-mem-1',
        fullName: 'Alex Member',
        email: 'alex@strayspark.test',
        phoneNumber: '+15550001004',
        role: DashboardRole.communityMember,
        status: 'active',
      );

      final repository = SupplyRepository(
        service: SupplyService(databaseService: dbService),
      );

      // Seed inventory with 10 kg dry food.
      final stockResult = await repository.createItem(
        admin: admin,
        item: SupplyInventoryModel(
          feedingPointId: pointId.toString(),
          itemName: 'Adult Dry Kibble',
          category: 'dry_food',
          quantity: 10,
          unit: 'kg',
          lowStockThreshold: 3,
          updatedByUserId: adminDbId.toString(),
        ),
      );
      final stockItem = stockResult.valueOrNull!;
      expect(stockItem.quantity, 10);

      // Community member cannot submit or view supply requests.
      final blockedSubmit = await repository.submitRequest(
        requester: community,
        feedingPointId: pointId.toString(),
        category: 'dry_food',
        itemName: 'Adult Dry Kibble',
        quantity: 2,
        unit: 'kg',
      );
      expect(blockedSubmit.errorOrNull, isA<AuthorizationException>());

      // Volunteer submits a shortage request -> Pending, stock unchanged!
      final submitted = (await repository.submitRequest(
        requester: volunteer,
        feedingPointId: pointId.toString(),
        category: 'dry_food',
        itemName: 'Adult Dry Kibble',
        quantity: 6,
        unit: 'kg',
        description: 'Running low before weekend feeding.',
      )).valueOrNull!;
      expect(submitted.status, 'pending');
      expect(submitted.statusLabel, 'Pending');
      expect(submitted.deliveryConfirmed, isFalse);
      expect(
        (await repository.getForViewer(admin)).valueOrNull!.single.quantity,
        10,
      );

      // Volunteer cannot approve requests.
      final volApprove = await repository.approveRequest(
        admin: volunteer,
        requestId: submitted.id,
      );
      expect(volApprove.errorOrNull, isA<AuthorizationException>());

      // Admin approves -> Approved, stock still unchanged!
      final approved = (await repository.approveRequest(
        admin: admin,
        requestId: submitted.id,
      )).valueOrNull!;
      expect(approved.status, 'approved');
      expect(approved.statusLabel, 'Approved');
      expect(
        (await repository.getForViewer(admin)).valueOrNull!.single.quantity,
        10,
      );

      // Admin assigns Maya as delivery volunteer -> Assigned.
      final assigned = (await repository.assignVolunteerToRequest(
        admin: admin,
        requestId: submitted.id,
        volunteerUserId: courierDbId.toString(),
      )).valueOrNull!;
      expect(assigned.status, 'assigned');
      expect(assigned.statusLabel, 'Assigned');
      expect(assigned.assignedVolunteerName, 'Maya Courier');

      // Insufficient stock rejection (over-request).
      final overRequest = (await repository.submitRequest(
        requester: volunteer,
        feedingPointId: pointId.toString(),
        category: 'dry_food',
        itemName: 'Adult Dry Kibble',
        quantity: 25,
        unit: 'kg',
      )).valueOrNull!;
      await repository.approveRequest(admin: admin, requestId: overRequest.id);
      final failedDelivery = await repository.confirmDelivery(
        admin: admin,
        requestId: overRequest.id,
        inventoryItemId: stockItem.id,
      );
      expect(failedDelivery.errorOrNull, isA<ValidationException>());
      expect(
        (await repository.getForViewer(admin)).valueOrNull!.single.quantity,
        10,
      );

      // Reject requires reason.
      final blankReject = await repository.rejectRequest(
        admin: admin,
        requestId: overRequest.id,
        reason: '   ',
      );
      expect(blankReject.errorOrNull, isA<ValidationException>());

      final rejected = (await repository.rejectRequest(
        admin: admin,
        requestId: overRequest.id,
        reason: 'Requested quantity exceeds warehouse supply.',
      )).valueOrNull!;
      expect(rejected.status, 'rejected');
      expect(rejected.statusLabel, 'Rejected');
      expect(
        rejected.rejectionReason,
        'Requested quantity exceeds warehouse supply.',
      );

      // Confirm delivery on valid request -> Delivered, stock deducted 10 -> 4.
      final delivery = (await repository.confirmDelivery(
        admin: admin,
        requestId: submitted.id,
        inventoryItemId: stockItem.id,
        notes: 'Dropped off at north gate.',
      )).valueOrNull!;
      expect(delivery.quantity, 6);
      expect(delivery.stockBalanceAfter, 4);
      expect(
        (await repository.getForViewer(admin)).valueOrNull!.single.quantity,
        4,
      );

      // Duplicate delivery confirmation MUST fail and NOT deduct stock again!
      final duplicate = await repository.confirmDelivery(
        admin: admin,
        requestId: submitted.id,
        inventoryItemId: stockItem.id,
      );
      expect(duplicate.errorOrNull, isA<ValidationException>());
      expect(
        (await repository.getForViewer(admin)).valueOrNull!.single.quantity,
        4,
      );

      // Check stock movement history recorded the usage transaction.
      final movements = (await repository.getStockHistory(
        viewer: admin,
        inventoryItemId: stockItem.id,
      )).valueOrNull!;
      expect(movements.length, 2); // opening addition + delivery usage
      expect(movements.first.quantity, 6);
      expect(movements.first.balanceAfter, 4);

      // Close & reopen DB to verify full persistence.
      await dbService.close();
      dbService = SqliteDatabaseService(
        factory: databaseFactoryFfi,
        databasePath: dbPath,
      );
      final reopenedRepo = SupplyRepository(
        service: SupplyService(databaseService: dbService),
      );
      final allRequests = (await reopenedRepo.getRequestsForViewer(
        admin,
      )).valueOrNull!;
      expect(allRequests.length, 2);
      expect(
        allRequests.firstWhere((r) => r.id == submitted.id).status,
        'delivered',
      );
      expect(
        allRequests.firstWhere((r) => r.id == overRequest.id).status,
        'rejected',
      );
      final deliveries = (await reopenedRepo.getDeliveries(admin)).valueOrNull!;
      expect(deliveries.length, 1);
      expect(deliveries.single.feedingPointName, 'Harbor Corner');
      expect(SupplyRequestModel.statuses, hasLength(5));
      expect(volunteerDbId, greaterThan(0));
    },
  );
}
