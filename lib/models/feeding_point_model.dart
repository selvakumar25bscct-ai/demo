import 'dart:convert';
import 'dart:typed_data';

import 'package:strayspark/models/base_model.dart';
import 'package:strayspark/models/model_converters.dart';
import 'package:strayspark/utils/validators.dart';

final class FeedingPointModel implements BaseModel {
  const FeedingPointModel({
    this.id = '',
    this.createdByUserId = '',
    this.createdByAuthUserId,
    required this.name,
    required this.address,
    this.description,
    this.latitude,
    this.longitude,
    this.animalType = 'Other',
    this.animalCount = 0,
    this.feedingRequirements = 'Not recorded',
    this.locationPhoto,
    this.registrationStatus = 'pending',
<<<<<<< HEAD
    this.rejectionReason,
=======
    this.reviewNote,
>>>>>>> 5344c40911ff2f0eabe8b962631308e3e4b2eac5
    this.status = 'active',
    this.lastFedAt,
    this.createdAt,
    this.updatedAt,
  });

  static const Set<String> statuses = {'active', 'inactive', 'needs_attention'};
  static const Set<String> registrationStatuses = {
    'pending',
    'approved',
    'rejected',
  };
  static const List<String> animalTypes = [
    'Dogs',
    'Cats',
    'Dogs and cats',
    'Birds',
    'Other',
  ];

  @override
  final String id;
  final String createdByUserId;
  final String? createdByAuthUserId;
  final String name;
  final String address;
  final String? description;
  final double? latitude;
  final double? longitude;
  final String animalType;
  final int animalCount;
  final String feedingRequirements;
  final Uint8List? locationPhoto;
  final String registrationStatus;
<<<<<<< HEAD
  final String? rejectionReason;
=======
  final String? reviewNote;
>>>>>>> 5344c40911ff2f0eabe8b962631308e3e4b2eac5
  final String status;
  final DateTime? lastFedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory FeedingPointModel.fromDatabaseRow(Map<String, Object?> row) =>
      FeedingPointModel(
        id: ModelConverters.id(row),
        createdByUserId:
            ModelConverters.optionalId(row, 'created_by_user_id') ?? '',
        createdByAuthUserId: ModelConverters.optionalString(
          row,
          'created_by_auth_user_id',
        ),
        name: ModelConverters.requiredString(row, 'name'),
        address: ModelConverters.requiredString(row, 'address'),
        description: ModelConverters.optionalString(row, 'description'),
        latitude: ModelConverters.optionalDouble(row, 'latitude'),
        longitude: ModelConverters.optionalDouble(row, 'longitude'),
        animalType: ModelConverters.requiredString(row, 'animal_type'),
        animalCount: ModelConverters.requiredInt(row, 'animal_count'),
        feedingRequirements: ModelConverters.requiredString(
          row,
          'feeding_requirements',
        ),
        locationPhoto: _photoBytes(row['location_photo']),
        registrationStatus: ModelConverters.requiredString(
          row,
          'registration_status',
        ),
<<<<<<< HEAD
        rejectionReason: ModelConverters.optionalString(
          row,
          'rejection_reason',
        ),
=======
        reviewNote: ModelConverters.optionalString(row, 'review_note'),
>>>>>>> 5344c40911ff2f0eabe8b962631308e3e4b2eac5
        status: ModelConverters.requiredString(row, 'status'),
        lastFedAt: ModelConverters.optionalDateTime(row, 'last_fed_at'),
        createdAt: ModelConverters.requiredDateTime(row, 'created_at'),
        updatedAt: ModelConverters.requiredDateTime(row, 'updated_at'),
      );

  @override
  String? validate() {
    if (createdByUserId.isNotEmpty &&
        ModelConverters.databaseIdOrNull(createdByUserId) == null) {
      return 'A valid creator ID is required.';
    }
    if (createdByUserId.isEmpty &&
        !Validators.isNotBlank(createdByAuthUserId)) {
      return 'A valid creator ID is required.';
    }
    if (!Validators.isNotBlank(name)) {
      return 'Feeding point name is required.';
    }
    if (!Validators.isNotBlank(address)) {
      return 'Feeding point address is required.';
    }
    if (!animalTypes.contains(animalType)) {
      return 'Choose a supported animal type.';
    }
    if (animalCount < 0) {
      return 'Animal count cannot be negative.';
    }
    if (!Validators.isNotBlank(feedingRequirements)) {
      return 'Feeding requirements are required.';
    }
    if (locationPhoto != null && locationPhoto!.length > 4 * 1024 * 1024) {
      return 'Location photos must be 4 MB or smaller.';
    }
    if ((latitude == null) != (longitude == null)) {
      return 'Latitude and longitude must both be provided.';
    }
    if (latitude != null &&
        (!latitude!.isFinite ||
            !longitude!.isFinite ||
            latitude! < -90 ||
            latitude! > 90 ||
            longitude! < -180 ||
            longitude! > 180)) {
      return 'Feeding point coordinates are out of range.';
    }
    if (!statuses.contains(status)) {
      return 'Choose a supported feeding point status.';
    }
    if (!registrationStatuses.contains(registrationStatus)) {
      return 'Choose a supported registration status.';
    }
    return null;
  }

  FeedingPointModel withCreator({
    required String userId,
    required String authUserId,
  }) => FeedingPointModel(
    id: id,
    createdByUserId: userId,
    createdByAuthUserId: authUserId,
    name: name,
    address: address,
    description: description,
    latitude: latitude,
    longitude: longitude,
    animalType: animalType,
    animalCount: animalCount,
    feedingRequirements: feedingRequirements,
    locationPhoto: locationPhoto,
    registrationStatus: registrationStatus,
<<<<<<< HEAD
    rejectionReason: rejectionReason,
=======
    reviewNote: reviewNote,
>>>>>>> 5344c40911ff2f0eabe8b962631308e3e4b2eac5
    status: status,
    lastFedAt: lastFedAt,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );

  @override
  Map<String, Object?> toJson() => {
    'id': id,
    'created_by_user_id': createdByUserId,
    'created_by_auth_user_id': createdByAuthUserId,
    'name': name,
    'address': address,
    'description': description,
    'latitude': latitude,
    'longitude': longitude,
    'animal_type': animalType,
    'animal_count': animalCount,
    'feeding_requirements': feedingRequirements,
    'location_photo': locationPhoto == null
        ? null
        : base64Encode(locationPhoto!),
    'registration_status': registrationStatus,
<<<<<<< HEAD
    'rejection_reason': rejectionReason,
=======
    'review_note': reviewNote,
>>>>>>> 5344c40911ff2f0eabe8b962631308e3e4b2eac5
    'status': status,
    'last_fed_at': ModelConverters.dateTimeJson(lastFedAt),
    'created_at': ModelConverters.dateTimeJson(createdAt),
    'updated_at': ModelConverters.dateTimeJson(updatedAt),
  };

  @override
  Map<String, Object?> toDatabaseRow() => {
    if (id.isNotEmpty) 'id': ModelConverters.databaseId(id),
    if (createdByUserId.isNotEmpty)
      'created_by_user_id': ModelConverters.databaseId(createdByUserId),
    'created_by_auth_user_id': createdByAuthUserId,
    'name': name.trim(),
    'address': address.trim(),
    'description': description?.trim(),
    'latitude': latitude,
    'longitude': longitude,
    'animal_type': animalType,
    'animal_count': animalCount,
    'feeding_requirements': feedingRequirements.trim(),
    'location_photo': locationPhoto,
    'registration_status': registrationStatus,
<<<<<<< HEAD
    'rejection_reason': rejectionReason,
=======
    'review_note': reviewNote,
>>>>>>> 5344c40911ff2f0eabe8b962631308e3e4b2eac5
    'status': status,
    if (lastFedAt != null)
      'last_fed_at': ModelConverters.dateTimeValue(lastFedAt!),
    if (createdAt != null)
      'created_at': ModelConverters.dateTimeValue(createdAt!),
    if (updatedAt != null)
      'updated_at': ModelConverters.dateTimeValue(updatedAt!),
  };

  static Uint8List? _photoBytes(Object? value) {
    if (value == null) return null;
    if (value is Uint8List) return Uint8List.fromList(value);
    if (value is List<int>) return Uint8List.fromList(value);
    throw const FormatException('Expected image bytes in location_photo.');
  }
}

final class FeedingPointApprovalHistory {
  const FeedingPointApprovalHistory({
    required this.id,
    required this.feedingPointId,
    required this.actorUserId,
    required this.registrationStatus,
    required this.status,
    required this.createdAt,
    this.previousRegistrationStatus,
    this.previousStatus,
    this.rejectionReason,
    this.actorName,
  });

  final String id;
  final String feedingPointId;
  final String actorUserId;
  final String? previousRegistrationStatus;
  final String registrationStatus;
  final String? previousStatus;
  final String status;
  final String? rejectionReason;
  final String? actorName;
  final DateTime createdAt;

  factory FeedingPointApprovalHistory.fromDatabaseRow(
    Map<String, Object?> row,
  ) => FeedingPointApprovalHistory(
    id: ModelConverters.id(row),
    feedingPointId: ModelConverters.requiredInt(
      row,
      'feeding_point_id',
    ).toString(),
    actorUserId: ModelConverters.requiredInt(row, 'actor_user_id').toString(),
    previousRegistrationStatus: ModelConverters.optionalString(
      row,
      'previous_registration_status',
    ),
    registrationStatus: ModelConverters.requiredString(
      row,
      'registration_status',
    ),
    previousStatus: ModelConverters.optionalString(row, 'previous_status'),
    status: ModelConverters.requiredString(row, 'status'),
    rejectionReason: ModelConverters.optionalString(row, 'rejection_reason'),
    actorName: ModelConverters.optionalString(row, 'actor_name'),
    createdAt: ModelConverters.requiredDateTime(row, 'created_at'),
  );
}
