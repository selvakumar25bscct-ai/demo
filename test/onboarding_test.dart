import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:strayspark/repositories/onboarding_repository.dart';
import 'package:strayspark/services/onboarding_storage_service.dart';

void main() {
  test('onboarding completion is persisted between reads', () async {
    SharedPreferences.setMockInitialValues({});
    const repository = OnboardingRepository(
      storage: SharedPreferencesOnboardingStorageService(),
    );

    final initial = await repository.readCompletion();
    expect(initial.isSuccess, isTrue);
    expect(initial.valueOrNull, isFalse);

    final saved = await repository.markCompleted();
    expect(saved.isSuccess, isTrue);

    final reloaded = await repository.readCompletion();
    expect(reloaded.isSuccess, isTrue);
    expect(reloaded.valueOrNull, isTrue);
  });
}
