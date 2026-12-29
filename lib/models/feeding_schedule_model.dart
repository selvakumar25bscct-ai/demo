import 'package:strayspark/models/base_model.dart';
import 'package:strayspark/models/model_converters.dart';

final class FeedingScheduleModel implements BaseModel {
  const FeedingScheduleModel({
    this.id = '',
    required this.feedingPointId,
    required this.createdByUserId,
    required this.scheduledStart,
    required this.scheduledEnd,
    this.notes,
    this.frequency = 'once',
    this.status = 'scheduled',
    this.createdAt,
    this.updatedAt,
  });

  static const Set<String> statuses = {
    'scheduled',
    'in_progress',
    'completed',
    'cancelled',
  };
  static const Set<String> frequencies = {'once', 'daily', 'weekly'};

  @override
  final String id;
  final String feedingPointId;
  final String createdByUserId;
  final DateTime scheduledStart;
  final DateTime scheduledEnd;
  final String? notes;
  final String frequency;
  final String status;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory FeedingScheduleModel.fromDatabaseRow(Map<String, Object?> row) =>
      FeedingScheduleModel(
        id: ModelConverters.id(row),
        feedingPointId: ModelConverters.requiredInt(
          row,
          'feeding_point_id',
        ).toString(),
        createdByUserId: ModelConverters.requiredInt(
          row,
          'created_by_user_id',
        ).toString(),
        scheduledStart: ModelConverters.requiredDateTime(
          row,
          'scheduled_start',
        ),
        scheduledEnd: ModelConverters.requiredDateTime(row, 'scheduled_end'),
        notes: ModelConverters.optionalString(row, 'notes'),
        frequency: ModelConverters.optionalString(row, 'frequency') ?? 'once',
        status: ModelConverters.requiredString(row, 'status'),
        createdAt: ModelConverters.requiredDateTime(row, 'created_at'),
        updatedAt: ModelConverters.requiredDateTime(row, 'updated_at'),
      );

  @override
  String? validate() {
    if (ModelConverters.databaseIdOrNull(feedingPointId) == null) {
      return 'A valid feeding point ID is required.';
    }
    if (ModelConverters.databaseIdOrNull(createdByUserId) == null) {
      return 'A valid creator ID is required.';
    }
    if (!scheduledEnd.isAfter(scheduledStart)) {
      return 'The scheduled end must be after the start.';
    }
    if (!statuses.contains(status)) {
      return 'Choose a supported schedule status.';
    }
    if (!frequencies.contains(frequency)) {
      return 'Choose a supported feeding frequency.';
    }
    return null;
  }

  @override
  Map<String, Object?> toJson() => {
    'id': id,
    'feeding_point_id': feedingPointId,
    'created_by_user_id': createdByUserId,
    'scheduled_start': ModelConverters.dateTimeValue(scheduledStart),
    'scheduled_end': ModelConverters.dateTimeValue(scheduledEnd),
    'notes': notes,
    'frequency': frequency,
    'status': status,
    'created_at': ModelConverters.dateTimeJson(createdAt),
    'updated_at': ModelConverters.dateTimeJson(updatedAt),
  };

  @override
  Map<String, Object?> toDatabaseRow() => {
    if (id.isNotEmpty) 'id': ModelConverters.databaseId(id),
    'feeding_point_id': ModelConverters.databaseId(feedingPointId),
    'created_by_user_id': ModelConverters.databaseId(createdByUserId),
    'scheduled_start': ModelConverters.dateTimeValue(scheduledStart),
    'scheduled_end': ModelConverters.dateTimeValue(scheduledEnd),
    'notes': notes?.trim(),
    'frequency': frequency,
    'status': status,
    if (createdAt != null)
      'created_at': ModelConverters.dateTimeValue(createdAt!),
    if (updatedAt != null)
      'updated_at': ModelConverters.dateTimeValue(updatedAt!),
  };
}

final class FeedingScheduleView {
  const FeedingScheduleView({
    required this.id,
    required this.feedingPointId,
    required this.feedingPointName,
    required this.feedingPointAddress,
    required this.scheduledStart,
    required this.scheduledEnd,
    required this.frequency,
    required this.status,
    this.notes,
    this.assignedVolunteerIds = const [],
    this.assignedVolunteerNames = const [],
  });

  final String id;
  final String feedingPointId;
  final String feedingPointName;
  final String feedingPointAddress;
  final DateTime scheduledStart;
  final DateTime scheduledEnd;
  final String frequency;
  final String status;
  final String? notes;
  final List<String> assignedVolunteerIds;
  final List<String> assignedVolunteerNames;
}
