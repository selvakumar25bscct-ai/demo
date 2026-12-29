import 'package:strayspark/models/model_converters.dart';

final class SupplyDeliveryModel {
  const SupplyDeliveryModel({
    required this.id,
    required this.supplyRequestId,
    this.inventoryItemId,
    required this.feedingPointId,
    this.deliveredByUserId,
    required this.confirmedByUserId,
    required this.itemName,
    required this.category,
    required this.quantity,
    required this.unit,
    required this.stockBalanceAfter,
    this.notes,
    required this.deliveredAt,
    required this.createdAt,
    this.feedingPointName,
    this.deliveredByName,
    this.confirmedByName,
  });

  final String id;
  final String supplyRequestId;
  final String? inventoryItemId;
  final String feedingPointId;
  final String? deliveredByUserId;
  final String confirmedByUserId;
  final String itemName;
  final String category;
  final double quantity;
  final String unit;
  final double stockBalanceAfter;
  final String? notes;
  final DateTime deliveredAt;
  final DateTime createdAt;
  final String? feedingPointName;
  final String? deliveredByName;
  final String? confirmedByName;

  factory SupplyDeliveryModel.fromDatabaseRow(Map<String, Object?> row) =>
      SupplyDeliveryModel(
        id: ModelConverters.id(row),
        supplyRequestId: ModelConverters.requiredInt(
          row,
          'supply_request_id',
        ).toString(),
        inventoryItemId: ModelConverters.optionalId(row, 'inventory_item_id'),
        feedingPointId: ModelConverters.requiredInt(
          row,
          'feeding_point_id',
        ).toString(),
        deliveredByUserId: ModelConverters.optionalId(
          row,
          'delivered_by_user_id',
        ),
        confirmedByUserId: ModelConverters.requiredInt(
          row,
          'confirmed_by_user_id',
        ).toString(),
        itemName: ModelConverters.requiredString(row, 'item_name'),
        category: ModelConverters.requiredString(row, 'category'),
        quantity: ModelConverters.requiredDouble(row, 'quantity'),
        unit: ModelConverters.requiredString(row, 'unit'),
        stockBalanceAfter: ModelConverters.requiredDouble(
          row,
          'stock_balance_after',
        ),
        notes: ModelConverters.optionalString(row, 'notes'),
        deliveredAt: ModelConverters.requiredDateTime(row, 'delivered_at'),
        createdAt: ModelConverters.requiredDateTime(row, 'created_at'),
        feedingPointName: ModelConverters.optionalString(
          row,
          'feeding_point_name',
        ),
        deliveredByName: ModelConverters.optionalString(
          row,
          'delivered_by_name',
        ),
        confirmedByName: ModelConverters.optionalString(
          row,
          'confirmed_by_name',
        ),
      );

  Map<String, Object?> toJson() => {
    'id': id,
    'supply_request_id': supplyRequestId,
    'inventory_item_id': inventoryItemId,
    'feeding_point_id': feedingPointId,
    'delivered_by_user_id': deliveredByUserId,
    'confirmed_by_user_id': confirmedByUserId,
    'item_name': itemName,
    'category': category,
    'quantity': quantity,
    'unit': unit,
    'stock_balance_after': stockBalanceAfter,
    'notes': notes,
    'delivered_at': ModelConverters.dateTimeJson(deliveredAt),
    'created_at': ModelConverters.dateTimeJson(createdAt),
    'feeding_point_name': feedingPointName,
    'delivered_by_name': deliveredByName,
    'confirmed_by_name': confirmedByName,
  };
}
