import 'package:strayspark/core/errors/app_exception.dart';
import 'package:strayspark/core/result/result.dart';
import 'package:strayspark/services/onboarding_storage_service.dart';

final class OnboardingRepository {
  const OnboardingRepository({required this.storage});

  final OnboardingStorageService storage;

  Future<Result<bool>> readCompletion() async {
    try {
      return Success(await storage.readCompletion());
    } on Exception catch (error, stackTrace) {
      return Failure(
        StorageException(
          'Unable to load onboarding status.',
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  Future<Result<void>> markCompleted() async {
    try {
      final saved = await storage.saveCompletion();
      if (!saved) {
        return const Failure(
          StorageException('Unable to save onboarding completion.'),
        );
      }
      return const Success(null);
    } on Exception catch (error, stackTrace) {
      return Failure(
        StorageException(
          'Unable to save onboarding completion.',
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }
}
