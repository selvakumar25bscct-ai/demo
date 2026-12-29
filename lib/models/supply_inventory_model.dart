import 'package:strayspark/models/base_model.dart';
import 'package:strayspark/models/model_converters.dart';
import 'package:strayspark/utils/validators.dart';

final class SupplyInventoryModel implements BaseModel {
  const SupplyInventoryModel({
    this.id = '',
    required this.feedingPointId,
    required this.itemName,
    this.category = 'other',
    required this.quantity,
    required this.unit,
    this.lowStockThreshold = 0,
    this.expiryDate,
    required this.updatedByUserId,
    this.feedingPointName,
    this.createdAt,
    this.updatedAt,
  });

  static const Map<String, String> categories = {
    'dry_food': 'Dry food',
    'wet_food': 'Wet food',
    'treats': 'Treats',
    'special_diet': 'Special diet',
    'other': 'Other',
  };

  @override
  final String id;
  final String feedingPointId;
  final String itemName;
  final String category;
  final double quantity;
  final String unit;
  final double lowStockThreshold;
  final DateTime? expiryDate;
  final String updatedByUserId;
  final String? feedingPointName;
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
        category: ModelConverters.requiredString(row, 'category'),
        quantity: ModelConverters.requiredDouble(row, 'quantity'),
        unit: ModelConverters.requiredString(row, 'unit'),
        lowStockThreshold: ModelConverters.requiredDouble(
          row,
          'low_stock_threshold',
        ),
        expiryDate: ModelConverters.optionalDateTime(row, 'expires_on'),
        updatedByUserId: ModelConverters.requiredInt(
          row,
          'updated_by_user_id',
        ).toString(),
        feedingPointName: ModelConverters.optionalString(
          row,
          'feeding_point_name',
        ),
        createdAt: ModelConverters.requiredDateTime(row, 'created_at'),
        updatedAt: ModelConverters.requiredDateTime(row, 'updated_at'),
      );

  bool get isLowStock => quantity <= lowStockThreshold;

  bool get isExpired {
    final expiry = expiryDate;
    if (expiry == null) return false;
    final today = DateTime.now();
    return DateTime(
      expiry.year,
      expiry.month,
      expiry.day,
    ).isBefore(DateTime(today.year, today.month, today.day));
  }

  @override
  String? validate() {
    if (ModelConverters.databaseIdOrNull(feedingPointId) == null) {
      return 'A valid feeding point ID is required.';
    }
    if (!Validators.isNotBlank(itemName)) {
      return 'Supply item name is required.';
    }
    if (!categories.containsKey(category)) {
      return 'Choose a supported food category.';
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
    if (expiryDate != null &&
        (expiryDate!.year < 1 ||
            expiryDate!.month < 1 ||
            expiryDate!.month > 12 ||
            expiryDate!.day < 1 ||
            expiryDate!.day >
                DateTime(expiryDate!.year, expiryDate!.month + 1, 0).day)) {
      return 'Enter a valid expiry date.';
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
    'category': category,
    'quantity': quantity,
    'unit': unit,
    'low_stock_threshold': lowStockThreshold,
    'expires_on': _dateOnlyJson(expiryDate),
    'updated_by_user_id': updatedByUserId,
    'feeding_point_name': feedingPointName,
    'created_at': ModelConverters.dateTimeJson(createdAt),
    'updated_at': ModelConverters.dateTimeJson(updatedAt),
  };

  @override
  Map<String, Object?> toDatabaseRow() => {
    if (id.isNotEmpty) 'id': ModelConverters.databaseId(id),
    'feeding_point_id': ModelConverters.databaseId(feedingPointId),
    'item_name': itemName.trim(),
    'category': category,
    'quantity': quantity,
    'unit': unit.trim(),
    'low_stock_threshold': lowStockThreshold,
    'expires_on': _dateOnlyJson(expiryDate),
    'updated_by_user_id': ModelConverters.databaseId(updatedByUserId),
    if (createdAt != null)
      'created_at': ModelConverters.dateTimeValue(createdAt!),
    if (updatedAt != null)
      'updated_at': ModelConverters.dateTimeValue(updatedAt!),
  };

  SupplyInventoryModel withUpdater(String userId) => SupplyInventoryModel(
    id: id,
    feedingPointId: feedingPointId,
    itemName: itemName,
    category: category,
    quantity: quantity,
    unit: unit,
    lowStockThreshold: lowStockThreshold,
    expiryDate: expiryDate,
    updatedByUserId: userId,
    feedingPointName: feedingPointName,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );
}

String? _dateOnlyJson(DateTime? value) => value == null
    ? null
    : '${value.year.toString().padLeft(4, '0')}-'
          '${value.month.toString().padLeft(2, '0')}-'
          '${value.day.toString().padLeft(2, '0')}';
