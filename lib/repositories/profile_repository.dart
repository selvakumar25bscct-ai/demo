import 'dart:typed_data';

import 'package:strayspark/core/errors/app_exception.dart';
import 'package:strayspark/core/result/result.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/models/profile_activity.dart';
import 'package:strayspark/services/auth_api_client.dart';
import 'package:strayspark/services/profile_activity_service.dart';

final class ProfileRepository {
  const ProfileRepository({
    required this.gateway,
    required this.activitySource,
  });

  final AuthGateway gateway;
  final ProfileActivitySource activitySource;

  Future<Result<ProfileOverview>> loadProfile({required String token}) =>
      _execute(() async {
        final user = await gateway.getProfile(token);
        VolunteerActivitySummary? activity;
        if (user.role == DashboardRole.volunteer) {
          try {
            activity = await activitySource.load(
              authUserId: user.id,
              email: user.email,
            );
          } on AppException {
            rethrow;
          } on Exception catch (error, stackTrace) {
            throw StorageException(
              'Unable to load volunteer activity from this device.',
              cause: error,
              stackTrace: stackTrace,
            );
          }
        }
        return ProfileOverview(user: user, volunteerActivity: activity);
      });

  Future<Result<AuthUser>> updateProfile({
    required String token,
    required String fullName,
    required String phoneNumber,
    required String address,
  }) => _execute(
    () => gateway.updateProfile(
      token: token,
      fullName: fullName,
      phoneNumber: phoneNumber,
      address: address,
    ),
  );

  Future<Result<AuthUser>> uploadProfilePhoto({
    required String token,
    required Uint8List bytes,
    required String contentType,
  }) => _execute(
    () => gateway.uploadProfilePhoto(
      token: token,
      bytes: bytes,
      contentType: contentType,
    ),
  );

  Future<Result<Uint8List?>> loadProfilePhoto({required String token}) =>
      _execute(() => gateway.getProfilePhoto(token));

  Future<Result<T>> _execute<T>(Future<T> Function() operation) async {
    try {
      return Success(await operation());
    } on AppException catch (error) {
      return Failure(error);
    } on Exception catch (error, stackTrace) {
      return Failure(
        UnexpectedException(
          'The profile operation could not be completed.',
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }
}
