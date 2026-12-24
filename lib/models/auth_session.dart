import 'package:strayspark/models/dashboard_role.dart';

final class AuthUser {
  const AuthUser({
    required this.id,
    required this.fullName,
    required this.email,
    required this.phoneNumber,
    required this.role,
    required this.status,
    this.address = '',
    this.hasProfilePhoto = false,
  });

  final String id;
  final String fullName;
  final String email;
  final String phoneNumber;
  final DashboardRole role;
  final String status;
  final String address;
  final bool hasProfilePhoto;

  factory AuthUser.fromJson(Map<String, Object?> json) => AuthUser(
    id: _requiredString(json, 'id'),
    fullName: _requiredString(json, 'fullName'),
    email: _requiredString(json, 'email'),
    phoneNumber: _requiredString(json, 'phoneNumber'),
    role: switch (_requiredString(json, 'role')) {
      'administrator' => DashboardRole.administrator,
      'volunteer' => DashboardRole.volunteer,
      'community_member' => DashboardRole.communityMember,
      _ => throw const FormatException('Unsupported account role.'),
    },
    status: _requiredString(json, 'status'),
    address: json['address'] is String ? json['address']! as String : '',
    hasProfilePhoto: json['hasProfilePhoto'] == true,
  );
}

final class AuthSession {
  const AuthSession({
    required this.accessToken,
    required this.expiresAt,
    required this.user,
  });

  final String accessToken;
  final DateTime expiresAt;
  final AuthUser user;

  factory AuthSession.fromJson(Map<String, Object?> json) => AuthSession(
    accessToken: _requiredString(json, 'accessToken'),
    expiresAt: DateTime.parse(_requiredString(json, 'expiresAt')).toUtc(),
    user: AuthUser.fromJson(_requiredObject(json, 'user')),
  );
}

String _requiredString(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is String && value.isNotEmpty) return value;
  throw FormatException('Expected a non-empty "$key" value.');
}

Map<String, Object?> _requiredObject(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is Map<String, Object?>) return value;
  throw FormatException('Expected an object in "$key".');
}
