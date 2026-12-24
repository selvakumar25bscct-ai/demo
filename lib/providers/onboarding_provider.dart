import 'package:strayspark/core/result/result.dart';
import 'package:strayspark/providers/base_provider.dart';
import 'package:strayspark/repositories/onboarding_repository.dart';

final class OnboardingProvider extends BaseProvider {
  OnboardingProvider({required this.repository});

  final OnboardingRepository repository;
  bool? _hasCompleted;

  bool? get hasCompleted => _hasCompleted;

  Future<Result<bool>> loadCompletion() async {
    final result = await runGuarded(repository.readCompletion);
    if (result case Success<bool>(:final value)) {
      _hasCompleted = value;
    }
    return result;
  }

  Future<Result<void>> markCompleted() async {
    final result = await runGuarded(repository.markCompleted);
    if (result case Success<void>()) {
      _hasCompleted = true;
    }
    return result;
  }
}
