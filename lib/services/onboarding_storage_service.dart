import 'package:shared_preferences/shared_preferences.dart';
import 'package:strayspark/constants/storage_keys.dart';

abstract interface class OnboardingStorageService {
  Future<bool> readCompletion();

  Future<bool> saveCompletion();
}

final class SharedPreferencesOnboardingStorageService
    implements OnboardingStorageService {
  const SharedPreferencesOnboardingStorageService();

  @override
  Future<bool> readCompletion() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getBool(StorageKeys.onboardingCompleted) ?? false;
  }

  @override
  Future<bool> saveCompletion() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.setBool(StorageKeys.onboardingCompleted, true);
  }
}
