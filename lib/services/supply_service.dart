import 'package:strayspark/models/supply_inventory_model.dart';
import 'package:strayspark/models/supply_request_model.dart';
import 'package:strayspark/services/database_service.dart';
import 'package:strayspark/services/sqlite_entity_service.dart';

final class SupplyService {
  SupplyService({required DatabaseService databaseService})
    : inventory = _SupplyInventoryService(databaseService),
      requests = _SupplyRequestService(databaseService);

  final SqliteEntityService<SupplyInventoryModel> inventory;
  final SqliteEntityService<SupplyRequestModel> requests;
}

final class _SupplyInventoryService
    extends SqliteEntityService<SupplyInventoryModel> {
  _SupplyInventoryService(DatabaseService databaseService)
    : super(
        databaseService: databaseService,
        tableName: 'supply_inventory',
        fromDatabaseRow: SupplyInventoryModel.fromDatabaseRow,
      );
}

final class _SupplyRequestService
    extends SqliteEntityService<SupplyRequestModel> {
  _SupplyRequestService(DatabaseService databaseService)
    : super(
        databaseService: databaseService,
        tableName: 'supply_requests',
        fromDatabaseRow: SupplyRequestModel.fromDatabaseRow,
      );
}
