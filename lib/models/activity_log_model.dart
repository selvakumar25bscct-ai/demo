import 'package:strayspark/models/base_model.dart';
import 'package:strayspark/models/model_converters.dart';
import 'package:strayspark/utils/validators.dart';

final class ActivityLogModel implements BaseModel {
  const ActivityLogModel({
    this.id = '',
    this.actorUserId,
    required this.action,
    required this.entityType,
    this.entityId,
    this.details,
    this.createdAt,
  });

  static const Set<String> entityTypes = {
    'system',
    'user',
    'feeding_point',
    'feeding_schedule',
    'volunteer_assignment',
    'feeding_report',
    'supply_inventory',
    'supply_request',
    'notification',
  };

  @override
  final String id;
  final String? actorUserId;
  final String action;
  final String entityType;
  final String? entityId;
  final String? details;
  final DateTime? createdAt;

  factory ActivityLogModel.fromDatabaseRow(Map<String, Object?> row) =>
      ActivityLogModel(
        id: ModelConverters.id(row),
        actorUserId: ModelConverters.optionalId(row, 'actor_user_id'),
        action: ModelConverters.requiredString(row, 'action'),
        entityType: ModelConverters.requiredString(row, 'entity_type'),
        entityId: ModelConverters.optionalId(row, 'entity_id'),
        details: ModelConverters.optionalString(row, 'details'),
        createdAt: ModelConverters.requiredDateTime(row, 'created_at'),
      );

  @override
  String? validate() {
    if (actorUserId != null &&
        ModelConverters.databaseIdOrNull(actorUserId!) == null) {
      return 'A valid actor user ID is required.';
    }
    if (!Validators.isNotBlank(action)) return 'Activity action is required.';
    if (!entityTypes.contains(entityType)) {
      return 'Choose a supported activity entity type.';
    }
    if (entityType == 'system') {
      if (entityId != null) return 'System activity cannot have an entity ID.';
    } else if (ModelConverters.databaseIdOrNull(entityId ?? '') == null) {
      return 'A valid entity ID is required for this activity.';
    }
    return null;
  }

  @override
  Map<String, Object?> toJson() => {
    'id': id,
    'actor_user_id': actorUserId,
    'action': action,
    'entity_type': entityType,
    'entity_id': entityId,
    'details': details,
    'created_at': ModelConverters.dateTimeJson(createdAt),
  };

  @override
  Map<String, Object?> toDatabaseRow() => {
    if (id.isNotEmpty) 'id': ModelConverters.databaseId(id),
    'actor_user_id': actorUserId == null
        ? null
        : ModelConverters.databaseId(actorUserId!),
    'action': action.trim(),
    'entity_type': entityType,
    'entity_id': entityId == null
        ? null
        : ModelConverters.databaseId(entityId!),
    'details': details,
    if (createdAt != null)
      'created_at': ModelConverters.dateTimeValue(createdAt!),
  };
}
