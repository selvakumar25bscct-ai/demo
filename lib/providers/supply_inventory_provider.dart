import 'package:strayspark/core/result/result.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/supply_delivery_model.dart';
import 'package:strayspark/models/supply_inventory_model.dart';
import 'package:strayspark/models/supply_request_model.dart';
import 'package:strayspark/models/supply_stock_movement_model.dart';
import 'package:strayspark/providers/base_provider.dart';
import 'package:strayspark/repositories/supply_repository.dart';
import 'package:strayspark/services/supply_service.dart';

final class SupplyInventoryProvider extends BaseProvider {
  SupplyInventoryProvider({required this.repository});

  final SupplyRepository repository;
  List<SupplyInventoryModel> items = const [];
  List<SupplyLocationOption> locations = const [];
  List<SupplyStockMovementModel> history = const [];
  List<SupplyRequestModel> requests = const [];
  List<SupplyDeliveryModel> deliveries = const [];
  List<SupplyVolunteerOption> volunteers = const [];
  AuthUser? _viewer;

  Future<Result<List<SupplyInventoryModel>>> load(AuthUser viewer) async {
    _viewer = viewer;
    final result = await runGuarded(() => repository.getForViewer(viewer));
    if (result case Success<List<SupplyInventoryModel>>(:final value)) {
      items = value;
      notifyListeners();
    }
    return result;
  }

  Future<Result<List<SupplyLocationOption>>> loadLocations(
    AuthUser admin,
  ) async {
    final result = await repository.getLocations(admin);
    if (result case Success<List<SupplyLocationOption>>(:final value)) {
      locations = value;
      notifyListeners();
    }
    return result;
  }

  Future<Result<List<SupplyStockMovementModel>>> loadHistory({
    required AuthUser viewer,
    required String inventoryItemId,
  }) async {
    final result = await repository.getStockHistory(
      viewer: viewer,
      inventoryItemId: inventoryItemId,
    );
    if (result case Success<List<SupplyStockMovementModel>>(:final value)) {
      history = value;
      notifyListeners();
    }
    return result;
  }

  Future<Result<SupplyInventoryModel>> saveItem({
    required AuthUser admin,
    required SupplyInventoryModel item,
  }) async {
    final result = await runGuarded(
      () => item.id.isEmpty
          ? repository.createItem(admin: admin, item: item)
          : repository.updateItem(admin: admin, item: item),
    );
    if (result case Success<SupplyInventoryModel>()) {
      await load(_viewer ?? admin);
    }
    return result;
  }

  Future<Result<void>> deleteItem({
    required AuthUser admin,
    required String inventoryItemId,
  }) async {
    final result = await runGuarded(
      () =>
          repository.deleteItem(admin: admin, inventoryItemId: inventoryItemId),
    );
    if (result case Success<void>()) await load(_viewer ?? admin);
    return result;
  }

  Future<Result<SupplyInventoryModel>> adjustStock({
    required AuthUser admin,
    required String inventoryItemId,
    required double quantity,
    required SupplyStockAction action,
    String? notes,
  }) async {
    final result = await runGuarded(
      () => repository.adjustStock(
        admin: admin,
        inventoryItemId: inventoryItemId,
        quantity: quantity,
        action: action,
        notes: notes,
      ),
    );
    if (result case Success<SupplyInventoryModel>()) {
      await load(_viewer ?? admin);
    }
    return result;
  }

  Future<Result<List<SupplyRequestModel>>> loadRequests(AuthUser viewer) async {
    _viewer = viewer;
    final result = await runGuarded(
      () => repository.getRequestsForViewer(viewer),
    );
    if (result case Success<List<SupplyRequestModel>>(:final value)) {
      requests = value;
      notifyListeners();
    }
    return result;
  }

  Future<Result<List<SupplyDeliveryModel>>> loadDeliveries(
    AuthUser viewer,
  ) async {
    final result = await repository.getDeliveries(viewer);
    if (result case Success<List<SupplyDeliveryModel>>(:final value)) {
      deliveries = value;
      notifyListeners();
    }
    return result;
  }

  Future<Result<List<SupplyLocationOption>>> loadApprovedLocations(
    AuthUser user,
  ) async {
    final result = await repository.getApprovedRequestLocations(user);
    if (result case Success<List<SupplyLocationOption>>(:final value)) {
      locations = value;
      notifyListeners();
    }
    return result;
  }

  Future<Result<List<SupplyVolunteerOption>>> loadActiveVolunteers(
    AuthUser admin,
  ) async {
    final result = await repository.getActiveVolunteers(admin);
    if (result case Success<List<SupplyVolunteerOption>>(:final value)) {
      volunteers = value;
      notifyListeners();
    }
    return result;
  }

  Future<Result<SupplyRequestModel>> submitRequest({
    required AuthUser requester,
    required String feedingPointId,
    required String category,
    required String itemName,
    required double quantity,
    required String unit,
    String? description,
  }) async {
    final result = await runGuarded(
      () => repository.submitRequest(
        requester: requester,
        feedingPointId: feedingPointId,
        category: category,
        itemName: itemName,
        quantity: quantity,
        unit: unit,
        description: description,
      ),
    );
    if (result case Success<SupplyRequestModel>()) {
      await loadRequests(requester);
    }
    return result;
  }

  Future<Result<SupplyRequestModel>> approveRequest({
    required AuthUser admin,
    required String requestId,
    String? inventoryItemId,
    String? notes,
  }) async {
    final result = await runGuarded(
      () => repository.approveRequest(
        admin: admin,
        requestId: requestId,
        inventoryItemId: inventoryItemId,
        notes: notes,
      ),
    );
    if (result case Success<SupplyRequestModel>()) {
      await loadRequests(admin);
    }
    return result;
  }

  Future<Result<SupplyRequestModel>> rejectRequest({
    required AuthUser admin,
    required String requestId,
    required String reason,
  }) async {
    final result = await runGuarded(
      () => repository.rejectRequest(
        admin: admin,
        requestId: requestId,
        reason: reason,
      ),
    );
    if (result case Success<SupplyRequestModel>()) {
      await loadRequests(admin);
    }
    return result;
  }

  Future<Result<SupplyRequestModel>> assignVolunteerToRequest({
    required AuthUser admin,
    required String requestId,
    required String volunteerUserId,
  }) async {
    final result = await runGuarded(
      () => repository.assignVolunteerToRequest(
        admin: admin,
        requestId: requestId,
        volunteerUserId: volunteerUserId,
      ),
    );
    if (result case Success<SupplyRequestModel>()) {
      await loadRequests(admin);
    }
    return result;
  }

  Future<Result<SupplyDeliveryModel>> confirmDelivery({
    required AuthUser admin,
    required String requestId,
    required String inventoryItemId,
    String? notes,
  }) async {
    final result = await runGuarded(
      () => repository.confirmDelivery(
        admin: admin,
        requestId: requestId,
        inventoryItemId: inventoryItemId,
        notes: notes,
      ),
    );
    if (result case Success<SupplyDeliveryModel>()) {
      await Future.wait([
        load(admin),
        loadRequests(admin),
        loadDeliveries(admin),
      ]);
    }
    return result;
  }
}
