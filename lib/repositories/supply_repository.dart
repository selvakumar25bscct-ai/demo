import 'package:strayspark/core/errors/app_exception.dart';
import 'package:strayspark/core/result/result.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/supply_delivery_model.dart';
import 'package:strayspark/models/supply_inventory_model.dart';
import 'package:strayspark/models/supply_request_model.dart';
import 'package:strayspark/models/supply_stock_movement_model.dart';
import 'package:strayspark/repositories/sqlite_repository.dart';
import 'package:strayspark/services/supply_service.dart';

final class SupplyRepository {
  SupplyRepository({required SupplyService service})
    : _inventoryService = service.inventory,
      _requestService = service.requests,
      inventory = SqliteRepository<SupplyInventoryModel>(
        service: service.inventory,
      ),
      requests = SqliteRepository<SupplyRequestModel>(
        service: service.requests,
      );

  final SupplyInventoryService _inventoryService;
  final SupplyRequestService _requestService;
  final SqliteRepository<SupplyInventoryModel> inventory;
  final SqliteRepository<SupplyRequestModel> requests;

  Future<Result<List<SupplyInventoryModel>>> getForViewer(AuthUser user) =>
      _run(() => _inventoryService.getForViewer(user));

  Future<Result<List<SupplyLocationOption>>> getLocations(AuthUser admin) =>
      _run(() => _inventoryService.getLocations(admin));

  Future<Result<List<SupplyStockMovementModel>>> getStockHistory({
    required AuthUser viewer,
    required String inventoryItemId,
  }) => _run(
    () => _inventoryService.getStockHistory(
      viewer: viewer,
      inventoryItemId: inventoryItemId,
    ),
  );

  Future<Result<SupplyInventoryModel>> createItem({
    required AuthUser admin,
    required SupplyInventoryModel item,
  }) => _run(() => _inventoryService.createForAdmin(admin: admin, item: item));

  Future<Result<SupplyInventoryModel>> updateItem({
    required AuthUser admin,
    required SupplyInventoryModel item,
  }) => _run(() => _inventoryService.updateForAdmin(admin: admin, item: item));

  Future<Result<void>> deleteItem({
    required AuthUser admin,
    required String inventoryItemId,
  }) => _run(
    () => _inventoryService.deleteForAdmin(
      admin: admin,
      inventoryItemId: inventoryItemId,
    ),
  );

  Future<Result<SupplyInventoryModel>> adjustStock({
    required AuthUser admin,
    required String inventoryItemId,
    required double quantity,
    required SupplyStockAction action,
    String? notes,
  }) => _run(
    () => _inventoryService.adjustStock(
      admin: admin,
      inventoryItemId: inventoryItemId,
      quantity: quantity,
      action: action,
      notes: notes,
    ),
  );

  Future<Result<List<SupplyRequestModel>>> getRequestsForViewer(
    AuthUser user,
  ) => _run(() => _requestService.getForViewer(user));

  Future<Result<List<SupplyLocationOption>>> getApprovedRequestLocations(
    AuthUser user,
  ) => _run(() => _requestService.getApprovedLocations(user));

  Future<Result<List<SupplyVolunteerOption>>> getActiveVolunteers(
    AuthUser admin,
  ) => _run(() => _requestService.getActiveVolunteers(admin));

  Future<Result<SupplyRequestModel>> submitRequest({
    required AuthUser requester,
    required String feedingPointId,
    required String category,
    required String itemName,
    required double quantity,
    required String unit,
    String? description,
  }) => _run(
    () => _requestService.submitRequest(
      requester: requester,
      feedingPointId: feedingPointId,
      category: category,
      itemName: itemName,
      quantity: quantity,
      unit: unit,
      description: description,
    ),
  );

  Future<Result<SupplyRequestModel>> approveRequest({
    required AuthUser admin,
    required String requestId,
    String? inventoryItemId,
    String? notes,
  }) => _run(
    () => _requestService.approveRequest(
      admin: admin,
      requestId: requestId,
      inventoryItemId: inventoryItemId,
      notes: notes,
    ),
  );

  Future<Result<SupplyRequestModel>> rejectRequest({
    required AuthUser admin,
    required String requestId,
    required String reason,
  }) => _run(
    () => _requestService.rejectRequest(
      admin: admin,
      requestId: requestId,
      reason: reason,
    ),
  );

  Future<Result<SupplyRequestModel>> assignVolunteerToRequest({
    required AuthUser admin,
    required String requestId,
    required String volunteerUserId,
  }) => _run(
    () => _requestService.assignVolunteer(
      admin: admin,
      requestId: requestId,
      volunteerUserId: volunteerUserId,
    ),
  );

  Future<Result<SupplyDeliveryModel>> confirmDelivery({
    required AuthUser admin,
    required String requestId,
    required String inventoryItemId,
    String? notes,
  }) => _run(
    () => _requestService.confirmDelivery(
      admin: admin,
      requestId: requestId,
      inventoryItemId: inventoryItemId,
      notes: notes,
    ),
  );

  Future<Result<List<SupplyDeliveryModel>>> getDeliveries(AuthUser viewer) =>
      _run(() => _requestService.getDeliveries(viewer));

  Future<Result<T>> _run<T>(Future<T> Function() operation) async {
    try {
      return Success(await operation());
    } on AppException catch (error) {
      return Failure(error);
    } on Exception catch (error, stackTrace) {
      return Failure(
        StorageException(
          'Unable to complete the food inventory operation.',
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }
}
