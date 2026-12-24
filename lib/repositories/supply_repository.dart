import 'package:strayspark/models/supply_inventory_model.dart';
import 'package:strayspark/models/supply_request_model.dart';
import 'package:strayspark/repositories/sqlite_repository.dart';
import 'package:strayspark/services/supply_service.dart';

final class SupplyRepository {
  SupplyRepository({required SupplyService service})
    : inventory = SqliteRepository<SupplyInventoryModel>(
        service: service.inventory,
      ),
      requests = SqliteRepository<SupplyRequestModel>(
        service: service.requests,
      );

  final SqliteRepository<SupplyInventoryModel> inventory;
  final SqliteRepository<SupplyRequestModel> requests;
}
