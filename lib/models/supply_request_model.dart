import 'package:strayspark/models/base_model.dart';
import 'package:strayspark/models/model_converters.dart';
import 'package:strayspark/utils/validators.dart';

final class SupplyRequestModel implements BaseModel {
  const SupplyRequestModel({
    this.id = '',
    required this.feedingPointId,
    required this.requestedByUserId,
    this.reviewedByUserId,
    required this.itemName,
    required this.quantity,
    required this.unit,
    this.status = 'pending',
    this.notes,
    this.requestedAt,
    this.resolvedAt,
    this.createdAt,
    this.updatedAt,
  });

  static const Set<String> statuses = {
    'pending',
    'approved',
    'rejected',
    'fulfilled',
    'cancelled',
  };

  @override
  final String id;
  final String feedingPointId;
  final String requestedByUserId;
  final String? reviewedByUserId;
  final String itemName;
  final double quantity;
  final String unit;
  final String status;
  final String? notes;
  final DateTime? requestedAt;
  final DateTime? resolvedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory SupplyRequestModel.fromDatabaseRow(Map<String, Object?> row) =>
      SupplyRequestModel(
        id: ModelConverters.id(row),
        feedingPointId: ModelConverters.requiredInt(
          row,
          'feeding_point_id',
        ).toString(),
        requestedByUserId: ModelConverters.requiredInt(
          row,
          'requested_by_user_id',
        ).toString(),
        reviewedByUserId: ModelConverters.optionalId(
          row,
          'reviewed_by_user_id',
        ),
        itemName: ModelConverters.requiredString(row, 'item_name'),
        quantity: ModelConverters.requiredDouble(row, 'quantity'),
        unit: ModelConverters.requiredString(row, 'unit'),
        status: ModelConverters.requiredString(row, 'status'),
        notes: ModelConverters.optionalString(row, 'notes'),
        requestedAt: ModelConverters.requiredDateTime(row, 'requested_at'),
        resolvedAt: ModelConverters.optionalDateTime(row, 'resolved_at'),
        createdAt: ModelConverters.requiredDateTime(row, 'created_at'),
        updatedAt: ModelConverters.requiredDateTime(row, 'updated_at'),
      );

  @override
  String? validate() {
    if (ModelConverters.databaseIdOrNull(feedingPointId) == null) {
      return 'A valid feeding point ID is required.';
    }
    if (ModelConverters.databaseIdOrNull(requestedByUserId) == null) {
      return 'A valid requesting user ID is required.';
    }
    if (reviewedByUserId != null &&
        ModelConverters.databaseIdOrNull(reviewedByUserId!) == null) {
      return 'A valid reviewing user ID is required.';
    }
    if (!Validators.isNotBlank(itemName)) {
      return 'Supply item name is required.';
    }
    if (!quantity.isFinite || quantity <= 0) {
      return 'Requested quantity must be greater than zero.';
    }
    if (!Validators.isNotBlank(unit)) {
      return 'Supply unit is required.';
    }
    if (!statuses.contains(status)) {
      return 'Choose a supported supply request status.';
    }
    return null;
  }

  @override
  Map<String, Object?> toJson() => {
    'id': id,
    'feeding_point_id': feedingPointId,
    'requested_by_user_id': requestedByUserId,
    'reviewed_by_user_id': reviewedByUserId,
    'item_name': itemName,
    'quantity': quantity,
    'unit': unit,
    'status': status,
    'notes': notes,
    'requested_at': ModelConverters.dateTimeJson(requestedAt),
    'resolved_at': ModelConverters.dateTimeJson(resolvedAt),
    'created_at': ModelConverters.dateTimeJson(createdAt),
    'updated_at': ModelConverters.dateTimeJson(updatedAt),
  };

  @override
  Map<String, Object?> toDatabaseRow() => {
    if (id.isNotEmpty) 'id': ModelConverters.databaseId(id),
    'feeding_point_id': ModelConverters.databaseId(feedingPointId),
    'requested_by_user_id': ModelConverters.databaseId(requestedByUserId),
    'reviewed_by_user_id': reviewedByUserId == null
        ? null
        : ModelConverters.databaseId(reviewedByUserId!),
    'item_name': itemName.trim(),
    'quantity': quantity,
    'unit': unit.trim(),
    'status': status,
    'notes': notes?.trim(),
    if (requestedAt != null)
      'requested_at': ModelConverters.dateTimeValue(requestedAt!),
    if (resolvedAt != null)
      'resolved_at': ModelConverters.dateTimeValue(resolvedAt!),
    if (createdAt != null)
      'created_at': ModelConverters.dateTimeValue(createdAt!),
    if (updatedAt != null)
      'updated_at': ModelConverters.dateTimeValue(updatedAt!),
  };
}
