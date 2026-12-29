import 'package:strayspark/models/model_converters.dart';

enum SupplyStockAction { addition, usage }

final class SupplyStockMovementModel {
  const SupplyStockMovementModel({
    required this.id,
    required this.inventoryItemId,
    required this.itemName,
    required this.category,
    required this.action,
    required this.quantity,
    required this.balanceAfter,
    required this.unit,
    required this.actorUserId,
    required this.actorName,
    this.notes,
    required this.createdAt,
  });

  final String id;
  final String? inventoryItemId;
  final String itemName;
  final String category;
  final SupplyStockAction action;
  final double quantity;
  final double balanceAfter;
  final String unit;
  final String actorUserId;
  final String actorName;
  final String? notes;
  final DateTime createdAt;

  factory SupplyStockMovementModel.fromDatabaseRow(
    Map<String, Object?> row,
  ) => SupplyStockMovementModel(
    id: ModelConverters.id(row),
    inventoryItemId: ModelConverters.optionalId(row, 'inventory_item_id'),
    itemName: ModelConverters.requiredString(row, 'item_name'),
    category: ModelConverters.requiredString(row, 'category'),
    action: switch (ModelConverters.requiredString(row, 'action')) {
      'addition' => SupplyStockAction.addition,
      'usage' => SupplyStockAction.usage,
      _ => throw const FormatException('Unsupported stock movement action.'),
    },
    quantity: ModelConverters.requiredDouble(row, 'quantity'),
    balanceAfter: ModelConverters.requiredDouble(row, 'balance_after'),
    unit: ModelConverters.requiredString(row, 'unit'),
    actorUserId: ModelConverters.requiredInt(row, 'actor_user_id').toString(),
    actorName: ModelConverters.requiredString(row, 'actor_name'),
    notes: ModelConverters.optionalString(row, 'notes'),
    createdAt: ModelConverters.requiredDateTime(row, 'created_at'),
  );
}
