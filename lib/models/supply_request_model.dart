import 'package:strayspark/models/base_model.dart';
import 'package:strayspark/models/model_converters.dart';
import 'package:strayspark/models/supply_inventory_model.dart';
import 'package:strayspark/utils/validators.dart';

final class SupplyRequestModel implements BaseModel {
  const SupplyRequestModel({
    this.id = '',
    required this.feedingPointId,
    required this.requestedByUserId,
    this.reviewedByUserId,
    this.assignedVolunteerUserId,
    this.deliveredByUserId,
    this.inventoryItemId,
    required this.itemName,
    this.category = 'other',
    required this.quantity,
    required this.unit,
    this.status = 'pending',
    this.description,
    this.notes,
    this.rejectionReason,
    this.deliveryConfirmed = false,
    this.requestedAt,
    this.assignedAt,
    this.deliveredAt,
    this.resolvedAt,
    this.createdAt,
    this.updatedAt,
    this.feedingPointName,
    this.feedingPointAddress,
    this.requesterName,
    this.reviewerName,
    this.assignedVolunteerName,
    this.deliveredByName,
    this.inventoryItemName,
  });

  static const Set<String> statuses = {
    'pending',
    'approved',
    'assigned',
    'delivered',
    'rejected',
  };

  static String labelForStatus(String value) => switch (value) {
    'pending' => 'Pending',
    'approved' => 'Approved',
    'assigned' => 'Assigned',
    'delivered' => 'Delivered',
    'rejected' => 'Rejected',
    _ => value,
  };

  @override
  final String id;
  final String feedingPointId;
  final String requestedByUserId;
  final String? reviewedByUserId;
  final String? assignedVolunteerUserId;
  final String? deliveredByUserId;
  final String? inventoryItemId;
  final String itemName;
  final String category;
  final double quantity;
  final String unit;
  final String status;
  final String? description;
  final String? notes;
  final String? rejectionReason;
  final bool deliveryConfirmed;
  final DateTime? requestedAt;
  final DateTime? assignedAt;
  final DateTime? deliveredAt;
  final DateTime? resolvedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String? feedingPointName;
  final String? feedingPointAddress;
  final String? requesterName;
  final String? reviewerName;
  final String? assignedVolunteerName;
  final String? deliveredByName;
  final String? inventoryItemName;

  String get statusLabel => labelForStatus(status);
  String get categoryLabel =>
      SupplyInventoryModel.categories[category] ?? 'Other';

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
        assignedVolunteerUserId: ModelConverters.optionalId(
          row,
          'assigned_volunteer_user_id',
        ),
        deliveredByUserId: ModelConverters.optionalId(
          row,
          'delivered_by_user_id',
        ),
        inventoryItemId: ModelConverters.optionalId(row, 'inventory_item_id'),
        itemName: ModelConverters.requiredString(row, 'item_name'),
        category: row['category'] as String? ?? 'other',
        quantity: ModelConverters.requiredDouble(row, 'quantity'),
        unit: ModelConverters.requiredString(row, 'unit'),
        status: ModelConverters.requiredString(row, 'status'),
        description: ModelConverters.optionalString(row, 'description'),
        notes: ModelConverters.optionalString(row, 'notes'),
        rejectionReason: ModelConverters.optionalString(
          row,
          'rejection_reason',
        ),
        deliveryConfirmed: (row['delivery_confirmed'] as int? ?? 0) == 1,
        requestedAt: ModelConverters.requiredDateTime(row, 'requested_at'),
        assignedAt: ModelConverters.optionalDateTime(row, 'assigned_at'),
        deliveredAt: ModelConverters.optionalDateTime(row, 'delivered_at'),
        resolvedAt: ModelConverters.optionalDateTime(row, 'resolved_at'),
        createdAt: ModelConverters.requiredDateTime(row, 'created_at'),
        updatedAt: ModelConverters.requiredDateTime(row, 'updated_at'),
        feedingPointName: ModelConverters.optionalString(
          row,
          'feeding_point_name',
        ),
        feedingPointAddress: ModelConverters.optionalString(
          row,
          'feeding_point_address',
        ),
        requesterName: ModelConverters.optionalString(row, 'requester_name'),
        reviewerName: ModelConverters.optionalString(row, 'reviewer_name'),
        assignedVolunteerName: ModelConverters.optionalString(
          row,
          'assigned_volunteer_name',
        ),
        deliveredByName: ModelConverters.optionalString(
          row,
          'delivered_by_name',
        ),
        inventoryItemName: ModelConverters.optionalString(
          row,
          'inventory_item_name',
        ),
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
    if (assignedVolunteerUserId != null &&
        ModelConverters.databaseIdOrNull(assignedVolunteerUserId!) == null) {
      return 'A valid assigned volunteer ID is required.';
    }
    if (deliveredByUserId != null &&
        ModelConverters.databaseIdOrNull(deliveredByUserId!) == null) {
      return 'A valid delivery user ID is required.';
    }
    if (inventoryItemId != null &&
        ModelConverters.databaseIdOrNull(inventoryItemId!) == null) {
      return 'A valid inventory item ID is required.';
    }
    if (!Validators.isNotBlank(itemName)) {
      return 'Supply item name is required.';
    }
    if (!SupplyInventoryModel.categories.containsKey(category)) {
      return 'Choose a supported food category.';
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
    if (status == 'rejected' &&
        rejectionReason != null &&
        !Validators.isNotBlank(rejectionReason)) {
      return 'Provide a clear rejection reason.';
    }
    return null;
  }

  @override
  Map<String, Object?> toJson() => {
    'id': id,
    'feeding_point_id': feedingPointId,
    'requested_by_user_id': requestedByUserId,
    'reviewed_by_user_id': reviewedByUserId,
    'assigned_volunteer_user_id': assignedVolunteerUserId,
    'delivered_by_user_id': deliveredByUserId,
    'inventory_item_id': inventoryItemId,
    'item_name': itemName,
    'category': category,
    'quantity': quantity,
    'unit': unit,
    'status': status,
    'description': description,
    'notes': notes,
    'rejection_reason': rejectionReason,
    'delivery_confirmed': deliveryConfirmed,
    'requested_at': ModelConverters.dateTimeJson(requestedAt),
    'assigned_at': ModelConverters.dateTimeJson(assignedAt),
    'delivered_at': ModelConverters.dateTimeJson(deliveredAt),
    'resolved_at': ModelConverters.dateTimeJson(resolvedAt),
    'created_at': ModelConverters.dateTimeJson(createdAt),
    'updated_at': ModelConverters.dateTimeJson(updatedAt),
    'feeding_point_name': feedingPointName,
    'feeding_point_address': feedingPointAddress,
    'requester_name': requesterName,
    'reviewer_name': reviewerName,
    'assigned_volunteer_name': assignedVolunteerName,
    'delivered_by_name': deliveredByName,
    'inventory_item_name': inventoryItemName,
  };

  @override
  Map<String, Object?> toDatabaseRow() => {
    if (id.isNotEmpty) 'id': ModelConverters.databaseId(id),
    'feeding_point_id': ModelConverters.databaseId(feedingPointId),
    'requested_by_user_id': ModelConverters.databaseId(requestedByUserId),
    'reviewed_by_user_id': reviewedByUserId == null
        ? null
        : ModelConverters.databaseId(reviewedByUserId!),
    'assigned_volunteer_user_id': assignedVolunteerUserId == null
        ? null
        : ModelConverters.databaseId(assignedVolunteerUserId!),
    'delivered_by_user_id': deliveredByUserId == null
        ? null
        : ModelConverters.databaseId(deliveredByUserId!),
    'inventory_item_id': inventoryItemId == null
        ? null
        : ModelConverters.databaseId(inventoryItemId!),
    'item_name': itemName.trim(),
    'category': category,
    'quantity': quantity,
    'unit': unit.trim(),
    'status': status,
    'description': description?.trim().isEmpty == true
        ? null
        : description?.trim(),
    'notes': notes?.trim().isEmpty == true ? null : notes?.trim(),
    'rejection_reason': rejectionReason?.trim().isEmpty == true
        ? null
        : rejectionReason?.trim(),
    'delivery_confirmed': deliveryConfirmed ? 1 : 0,
    if (requestedAt != null)
      'requested_at': ModelConverters.dateTimeValue(requestedAt!),
    if (assignedAt != null)
      'assigned_at': ModelConverters.dateTimeValue(assignedAt!),
    if (deliveredAt != null)
      'delivered_at': ModelConverters.dateTimeValue(deliveredAt!),
    if (resolvedAt != null)
      'resolved_at': ModelConverters.dateTimeValue(resolvedAt!),
    if (createdAt != null)
      'created_at': ModelConverters.dateTimeValue(createdAt!),
    if (updatedAt != null)
      'updated_at': ModelConverters.dateTimeValue(updatedAt!),
  };
}
