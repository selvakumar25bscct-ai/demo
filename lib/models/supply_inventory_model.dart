import 'package:strayspark/models/base_model.dart';
import 'package:strayspark/models/model_converters.dart';
import 'package:strayspark/utils/validators.dart';

final class SupplyInventoryModel implements BaseModel {
  const SupplyInventoryModel({
    this.id = '',
    required this.feedingPointId,
    required this.itemName,
    required this.quantity,
    required this.unit,
    this.lowStockThreshold = 0,
    required this.updatedByUserId,
    this.createdAt,
    this.updatedAt,
  });

  @override
  final String id;
  final String feedingPointId;
  final String itemName;
  final double quantity;
  final String unit;
  final double lowStockThreshold;
  final String updatedByUserId;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory SupplyInventoryModel.fromDatabaseRow(Map<String, Object?> row) =>
      SupplyInventoryModel(
        id: ModelConverters.id(row),
        feedingPointId: ModelConverters.requiredInt(
          row,
          'feeding_point_id',
        ).toString(),
        itemName: ModelConverters.requiredString(row, 'item_name'),
        quantity: ModelConverters.requiredDouble(row, 'quantity'),
        unit: ModelConverters.requiredString(row, 'unit'),
        lowStockThreshold: ModelConverters.requiredDouble(
          row,
          'low_stock_threshold',
        ),
        updatedByUserId: ModelConverters.requiredInt(
          row,
          'updated_by_user_id',
        ).toString(),
        createdAt: ModelConverters.requiredDateTime(row, 'created_at'),
        updatedAt: ModelConverters.requiredDateTime(row, 'updated_at'),
      );

  @override
  String? validate() {
    if (ModelConverters.databaseIdOrNull(feedingPointId) == null) {
      return 'A valid feeding point ID is required.';
    }
    if (!Validators.isNotBlank(itemName)) {
      return 'Supply item name is required.';
    }
    if (!quantity.isFinite || quantity < 0) {
      return 'Supply quantity must be nonnegative.';
    }
    if (!Validators.isNotBlank(unit)) {
      return 'Supply unit is required.';
    }
    if (!lowStockThreshold.isFinite || lowStockThreshold < 0) {
      return 'Low-stock threshold must be nonnegative.';
    }
    if (ModelConverters.databaseIdOrNull(updatedByUserId) == null) {
      return 'A valid updating user ID is required.';
    }
    return null;
  }

  @override
  Map<String, Object?> toJson() => {
    'id': id,
    'feeding_point_id': feedingPointId,
    'item_name': itemName,
    'quantity': quantity,
    'unit': unit,
    'low_stock_threshold': lowStockThreshold,
    'updated_by_user_id': updatedByUserId,
    'created_at': ModelConverters.dateTimeJson(createdAt),
    'updated_at': ModelConverters.dateTimeJson(updatedAt),
  };

  @override
  Map<String, Object?> toDatabaseRow() => {
    if (id.isNotEmpty) 'id': ModelConverters.databaseId(id),
    'feeding_point_id': ModelConverters.databaseId(feedingPointId),
    'item_name': itemName.trim(),
    'quantity': quantity,
    'unit': unit.trim(),
    'low_stock_threshold': lowStockThreshold,
    'updated_by_user_id': ModelConverters.databaseId(updatedByUserId),
    if (createdAt != null)
      'created_at': ModelConverters.dateTimeValue(createdAt!),
    if (updatedAt != null)
      'updated_at': ModelConverters.dateTimeValue(updatedAt!),
  };
}
