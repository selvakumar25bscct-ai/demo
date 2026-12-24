import 'package:strayspark/models/base_model.dart';
import 'package:strayspark/models/model_converters.dart';

final class FeedingReportModel implements BaseModel {
  const FeedingReportModel({
    this.id = '',
    required this.assignmentId,
    required this.reportedByUserId,
    required this.outcome,
    this.notes,
    this.foodAmountGrams,
    this.photoUri,
    this.reportedAt,
    this.createdAt,
    this.updatedAt,
  });

  static const Set<String> outcomes = {
    'completed',
    'partial',
    'unable_to_complete',
  };

  @override
  final String id;
  final String assignmentId;
  final String reportedByUserId;
  final String outcome;
  final String? notes;
  final double? foodAmountGrams;
  final String? photoUri;
  final DateTime? reportedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory FeedingReportModel.fromDatabaseRow(
    Map<String, Object?> row,
  ) => FeedingReportModel(
    id: ModelConverters.id(row),
    assignmentId: ModelConverters.requiredInt(row, 'assignment_id').toString(),
    reportedByUserId: ModelConverters.requiredInt(
      row,
      'reported_by_user_id',
    ).toString(),
    outcome: ModelConverters.requiredString(row, 'outcome'),
    notes: ModelConverters.optionalString(row, 'notes'),
    foodAmountGrams: ModelConverters.optionalDouble(row, 'food_amount_grams'),
    photoUri: ModelConverters.optionalString(row, 'photo_uri'),
    reportedAt: ModelConverters.requiredDateTime(row, 'reported_at'),
    createdAt: ModelConverters.requiredDateTime(row, 'created_at'),
    updatedAt: ModelConverters.requiredDateTime(row, 'updated_at'),
  );

  @override
  String? validate() {
    if (ModelConverters.databaseIdOrNull(assignmentId) == null) {
      return 'A valid assignment ID is required.';
    }
    if (ModelConverters.databaseIdOrNull(reportedByUserId) == null) {
      return 'A valid reporting user ID is required.';
    }
    if (!outcomes.contains(outcome)) {
      return 'Choose a supported feeding report outcome.';
    }
    if (foodAmountGrams != null &&
        (!foodAmountGrams!.isFinite || foodAmountGrams! < 0)) {
      return 'Food amount must be a nonnegative number.';
    }
    return null;
  }

  @override
  Map<String, Object?> toJson() => {
    'id': id,
    'assignment_id': assignmentId,
    'reported_by_user_id': reportedByUserId,
    'outcome': outcome,
    'notes': notes,
    'food_amount_grams': foodAmountGrams,
    'photo_uri': photoUri,
    'reported_at': ModelConverters.dateTimeJson(reportedAt),
    'created_at': ModelConverters.dateTimeJson(createdAt),
    'updated_at': ModelConverters.dateTimeJson(updatedAt),
  };

  @override
  Map<String, Object?> toDatabaseRow() => {
    if (id.isNotEmpty) 'id': ModelConverters.databaseId(id),
    'assignment_id': ModelConverters.databaseId(assignmentId),
    'reported_by_user_id': ModelConverters.databaseId(reportedByUserId),
    'outcome': outcome,
    'notes': notes?.trim(),
    'food_amount_grams': foodAmountGrams,
    'photo_uri': photoUri,
    if (reportedAt != null)
      'reported_at': ModelConverters.dateTimeValue(reportedAt!),
    if (createdAt != null)
      'created_at': ModelConverters.dateTimeValue(createdAt!),
    if (updatedAt != null)
      'updated_at': ModelConverters.dateTimeValue(updatedAt!),
  };
}
