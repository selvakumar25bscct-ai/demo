import 'dart:typed_data';

import 'package:strayspark/core/result/result.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/profile_activity.dart';
import 'package:strayspark/providers/base_provider.dart';
import 'package:strayspark/repositories/profile_repository.dart';

final class ProfileProvider extends BaseProvider {
  ProfileProvider({required this.repository});

  final ProfileRepository repository;
  ProfileOverview? _overview;
  Uint8List? _photoBytes;

  ProfileOverview? get overview => _overview;
  Uint8List? get photoBytes => _photoBytes;

  Future<Result<ProfileOverview>> loadProfile(AuthSession session) async {
    _overview = null;
    _photoBytes = null;
    notifyListeners();
    final result = await runGuarded(
      () => repository.loadProfile(token: session.accessToken),
    );
    if (result case Success<ProfileOverview>(:final value)) {
      _overview = value;
      notifyListeners();
    }
    return result;
  }

  Future<Result<Uint8List?>> loadProfilePhoto(String token) async {
    final result = await runGuarded(
      () => repository.loadProfilePhoto(token: token),
    );
    if (result case Success<Uint8List?>(:final value)) {
      _photoBytes = value;
      notifyListeners();
    }
    return result;
  }

  Future<Result<AuthUser>> updateProfile({
    required String token,
    required String fullName,
    required String phoneNumber,
    required String address,
  }) async {
    final result = await runGuarded(
      () => repository.updateProfile(
        token: token,
        fullName: fullName,
        phoneNumber: phoneNumber,
        address: address,
      ),
    );
    if (result case Success<AuthUser>(:final value)) {
      _overview = _overview?.withUser(value);
      notifyListeners();
    }
    return result;
  }

  Future<Result<AuthUser>> uploadProfilePhoto({
    required String token,
    required Uint8List bytes,
    required String contentType,
  }) async {
    final result = await runGuarded(
      () => repository.uploadProfilePhoto(
        token: token,
        bytes: bytes,
        contentType: contentType,
      ),
    );
    if (result case Success<AuthUser>(:final value)) {
      _overview = _overview?.withUser(value);
      _photoBytes = bytes;
      notifyListeners();
    }
    return result;
  }
}
