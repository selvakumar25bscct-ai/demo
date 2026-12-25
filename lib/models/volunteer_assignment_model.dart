import 'package:strayspark/models/base_model.dart';
import 'package:strayspark/models/model_converters.dart';

final class VolunteerAssignmentModel implements BaseModel {
  const VolunteerAssignmentModel({
    this.id = '',
    required this.scheduleId,
    required this.volunteerUserId,
    required this.assignedByUserId,
    this.status = 'assigned',
    this.taskStatus = 'assigned',
    this.assignedAt,
    this.createdAt,
    this.updatedAt,
  });

  static const Set<String> statuses = {
    'assigned',
    'accepted',
    'declined',
    'completed',
    'cancelled',
  };
  static const Set<String> taskStatuses = {
    'available',
    'assigned',
    'accepted',
    'in_progress',
    'completed',
    'missed',
    'cancelled',
  };

  @override
  final String id;
  final String scheduleId;
  final String volunteerUserId;
  final String assignedByUserId;
  final String status;
  final String taskStatus;
  final DateTime? assignedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory VolunteerAssignmentModel.fromDatabaseRow(Map<String, Object?> row) =>
      VolunteerAssignmentModel(
        id: ModelConverters.id(row),
        scheduleId: ModelConverters.requiredInt(row, 'schedule_id').toString(),
        volunteerUserId: ModelConverters.requiredInt(
          row,
          'volunteer_user_id',
        ).toString(),
        assignedByUserId: ModelConverters.requiredInt(
          row,
          'assigned_by_user_id',
        ).toString(),
        status: ModelConverters.requiredString(row, 'status'),
        taskStatus:
            ModelConverters.optionalString(row, 'task_status') ??
            ModelConverters.requiredString(row, 'status'),
        assignedAt: ModelConverters.requiredDateTime(row, 'assigned_at'),
        createdAt: ModelConverters.requiredDateTime(row, 'created_at'),
        updatedAt: ModelConverters.requiredDateTime(row, 'updated_at'),
      );

  @override
  String? validate() {
    if (ModelConverters.databaseIdOrNull(scheduleId) == null) {
      return 'A valid schedule ID is required.';
    }
    if (ModelConverters.databaseIdOrNull(volunteerUserId) == null) {
      return 'A valid volunteer ID is required.';
    }
    if (ModelConverters.databaseIdOrNull(assignedByUserId) == null) {
      return 'A valid assigning user ID is required.';
    }
    if (!statuses.contains(status)) {
      return 'Choose a supported assignment status.';
    }
    if (!taskStatuses.contains(taskStatus)) {
      return 'Choose a supported volunteer task status.';
    }
    return null;
  }

  @override
  Map<String, Object?> toJson() => {
    'id': id,
    'schedule_id': scheduleId,
    'volunteer_user_id': volunteerUserId,
    'assigned_by_user_id': assignedByUserId,
    'status': status,
    'task_status': taskStatus,
    'assigned_at': ModelConverters.dateTimeJson(assignedAt),
    'created_at': ModelConverters.dateTimeJson(createdAt),
    'updated_at': ModelConverters.dateTimeJson(updatedAt),
  };

  @override
  Map<String, Object?> toDatabaseRow() => {
    if (id.isNotEmpty) 'id': ModelConverters.databaseId(id),
    'schedule_id': ModelConverters.databaseId(scheduleId),
    'volunteer_user_id': ModelConverters.databaseId(volunteerUserId),
    'assigned_by_user_id': ModelConverters.databaseId(assignedByUserId),
    'status': status,
    'task_status': taskStatus,
    if (assignedAt != null)
      'assigned_at': ModelConverters.dateTimeValue(assignedAt!),
    if (createdAt != null)
      'created_at': ModelConverters.dateTimeValue(createdAt!),
    if (updatedAt != null)
      'updated_at': ModelConverters.dateTimeValue(updatedAt!),
  };
}
