import 'package:strayspark/models/activity_log_model.dart';
import 'package:strayspark/models/base_model.dart';
import 'package:strayspark/models/model_converters.dart';
import 'package:strayspark/utils/validators.dart';

final class NotificationModel implements BaseModel {
  const NotificationModel({
    this.id = '',
    required this.userId,
    required this.category,
    required this.title,
    required this.body,
    this.relatedEntityType,
    this.relatedEntityId,
    this.readAt,
    this.createdAt,
  });

  static const Set<String> categories = {
    'assignment',
    'schedule',
    'supply_request',
    'feeding_report',
    'general',
  };

  @override
  final String id;
  final String userId;
  final String category;
  final String title;
  final String body;
  final String? relatedEntityType;
  final String? relatedEntityId;
  final DateTime? readAt;
  final DateTime? createdAt;

  bool get isRead => readAt != null;

  String get categoryLabel => switch (category) {
    'assignment' => 'Assignment',
    'schedule' => 'Schedule',
    'supply_request' => 'Supply',
    'feeding_report' => 'Feeding report',
    _ => 'General',
  };

  factory NotificationModel.fromDatabaseRow(Map<String, Object?> row) =>
      NotificationModel(
        id: ModelConverters.id(row),
        userId: ModelConverters.requiredInt(row, 'user_id').toString(),
        category: ModelConverters.requiredString(row, 'category'),
        title: ModelConverters.requiredString(row, 'title'),
        body: ModelConverters.requiredString(row, 'body'),
        relatedEntityType: ModelConverters.optionalString(
          row,
          'related_entity_type',
        ),
        relatedEntityId: ModelConverters.optionalId(row, 'related_entity_id'),
        readAt: ModelConverters.optionalDateTime(row, 'read_at'),
        createdAt: ModelConverters.requiredDateTime(row, 'created_at'),
      );

  @override
  String? validate() {
    if (ModelConverters.databaseIdOrNull(userId) == null) {
      return 'A valid notification user ID is required.';
    }
    if (!categories.contains(category)) {
      return 'Choose a supported notification category.';
    }
    if (!Validators.isNotBlank(title)) return 'Notification title is required.';
    if (!Validators.isNotBlank(body)) return 'Notification body is required.';
    if ((relatedEntityType == null) != (relatedEntityId == null)) {
      return 'Related entity type and ID must both be provided.';
    }
    if (relatedEntityId != null &&
        ModelConverters.databaseIdOrNull(relatedEntityId!) == null) {
      return 'A valid related entity ID is required.';
    }
    if (relatedEntityType != null &&
        !ActivityLogModel.entityTypes
            .where((type) => type != 'system')
            .contains(relatedEntityType)) {
      return 'Choose a supported related entity type.';
    }
    return null;
  }

  @override
  Map<String, Object?> toJson() => {
    'id': id,
    'user_id': userId,
    'category': category,
    'title': title,
    'body': body,
    'related_entity_type': relatedEntityType,
    'related_entity_id': relatedEntityId,
    'read_at': ModelConverters.dateTimeJson(readAt),
    'created_at': ModelConverters.dateTimeJson(createdAt),
  };

  @override
  Map<String, Object?> toDatabaseRow() => {
    if (id.isNotEmpty) 'id': ModelConverters.databaseId(id),
    'user_id': ModelConverters.databaseId(userId),
    'category': category,
    'title': title.trim(),
    'body': body.trim(),
    'related_entity_type': relatedEntityType,
    'related_entity_id': relatedEntityId == null
        ? null
        : ModelConverters.databaseId(relatedEntityId!),
    if (readAt != null) 'read_at': ModelConverters.dateTimeValue(readAt!),
    if (createdAt != null)
      'created_at': ModelConverters.dateTimeValue(createdAt!),
  };
}
