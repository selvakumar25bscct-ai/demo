import 'package:strayspark/models/base_model.dart';
import 'package:strayspark/models/model_converters.dart';
import 'package:strayspark/utils/validators.dart';

final class UserModel implements BaseModel {
  const UserModel({
    this.id = '',
    required this.fullName,
    required this.email,
    required this.phoneNumber,
    required this.passwordHash,
    required this.role,
    this.status = 'active',
    this.createdAt,
    this.updatedAt,
  });

  static const Set<String> roles = {
    'administrator',
    'volunteer',
    'community_member',
    'feeding_point_coordinator',
    'supporter',
  };
  static const Set<String> statuses = {'active', 'suspended', 'deactivated'};

  @override
  final String id;
  final String fullName;
  final String email;
  final String phoneNumber;
  final String passwordHash;
  final String role;
  final String status;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory UserModel.fromDatabaseRow(Map<String, Object?> row) => UserModel(
    id: ModelConverters.id(row),
    fullName: ModelConverters.requiredString(row, 'full_name'),
    email: ModelConverters.requiredString(row, 'email'),
    phoneNumber: ModelConverters.requiredString(row, 'phone_number'),
    passwordHash: ModelConverters.requiredString(row, 'password_hash'),
    role: ModelConverters.requiredString(row, 'role'),
    status: ModelConverters.requiredString(row, 'status'),
    createdAt: ModelConverters.requiredDateTime(row, 'created_at'),
    updatedAt: ModelConverters.requiredDateTime(row, 'updated_at'),
  );

  @override
  String? validate() {
    if (!Validators.isNotBlank(fullName)) return 'Full name is required.';
    if (!Validators.isValidEmail(email)) return 'Enter a valid email address.';
    if (!Validators.isValidPhoneNumber(phoneNumber)) {
      return 'Enter a valid phone number.';
    }
    if (!Validators.isNotBlank(passwordHash)) {
      return 'A password hash is required.';
    }
    if (!roles.contains(role)) return 'Choose a supported user role.';
    if (!statuses.contains(status)) return 'Choose a supported user status.';
    return null;
  }

  @override
  Map<String, Object?> toJson() => {
    'id': id,
    'full_name': fullName,
    'email': email,
    'phone_number': phoneNumber,
    'role': role,
    'status': status,
    'created_at': ModelConverters.dateTimeJson(createdAt),
    'updated_at': ModelConverters.dateTimeJson(updatedAt),
  };

  @override
  Map<String, Object?> toDatabaseRow() => {
    if (id.isNotEmpty) 'id': ModelConverters.databaseId(id),
    'full_name': fullName.trim(),
    'email': email.trim(),
    'phone_number': phoneNumber.trim(),
    'password_hash': passwordHash,
    'role': role,
    'status': status,
    if (createdAt != null)
      'created_at': ModelConverters.dateTimeValue(createdAt!),
    if (updatedAt != null)
      'updated_at': ModelConverters.dateTimeValue(updatedAt!),
  };
}
