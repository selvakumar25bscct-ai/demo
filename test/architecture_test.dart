import 'package:flutter_test/flutter_test.dart';
import 'package:strayspark/config/app_config.dart';
import 'package:strayspark/core/errors/app_exception.dart';
import 'package:strayspark/core/result/result.dart';
import 'package:strayspark/providers/base_provider.dart';
import 'package:strayspark/utils/validators.dart';

final class _TestProvider extends BaseProvider {
  Future<Result<int>> loadValue(Result<int> outcome) {
    return runGuarded(() async => outcome);
  }
}

void main() {
  group('Result', () {
    test('Success exposes value and folds via onSuccess', () {
      const Result<int> result = Success<int>(42);
      expect(result.isSuccess, isTrue);
      expect(result.valueOrNull, 42);
      expect(result.errorOrNull, isNull);
      expect(
        result.fold(onSuccess: (value) => value * 2, onFailure: (_) => -1),
        84,
      );
    });

    test('Failure exposes error and folds via onFailure', () {
      const error = StorageException('disk full');
      const Result<int> result = Failure<int>(error);
      expect(result.isFailure, isTrue);
      expect(result.valueOrNull, isNull);
      expect(result.errorOrNull, error);
      expect(
        result.fold(onSuccess: (_) => 'ok', onFailure: (e) => e.message),
        'disk full',
      );
    });
  });

  group('BaseProvider', () {
    test('transitions through loading to ready on success', () async {
      final provider = _TestProvider();
      final states = <ViewState>[];
      provider.addListener(() => states.add(provider.state));

      await provider.loadValue(const Success<int>(1));

      expect(states, <ViewState>[.loading, .ready]);
      expect(provider.isReady, isTrue);
      expect(provider.error, isNull);
      provider.dispose();
    });

    test('transitions through loading to error on failure', () async {
      final provider = _TestProvider();
      final states = <ViewState>[];
      provider.addListener(() => states.add(provider.state));

      const failure = NetworkException('offline');
      await provider.loadValue(const Failure<int>(failure));

      expect(states, <ViewState>[.loading, .error]);
      expect(provider.hasError, isTrue);
      expect(provider.error, failure);
      provider.dispose();
    });
  });

  group('Validators', () {
    test('isNotBlank rejects null, empty, and whitespace-only strings', () {
      expect(Validators.isNotBlank(null), isFalse);
      expect(Validators.isNotBlank(''), isFalse);
      expect(Validators.isNotBlank('   '), isFalse);
      expect(Validators.isNotBlank('StraySpark'), isTrue);
    });
  });

  group('AppConfig', () {
    test('parses environment names safely and defaults to development', () {
      expect(AppEnvironment.fromName('staging'), AppEnvironment.staging);
      expect(AppEnvironment.fromName('prod'), AppEnvironment.production);
      expect(AppEnvironment.fromName('production'), AppEnvironment.production);
      expect(AppEnvironment.fromName(''), AppEnvironment.development);
      expect(AppEnvironment.fromName('unknown'), AppEnvironment.development);
    });

    test('fromEnvironment uses safe defaults without dummy URLs', () {
      final config = AppConfig.fromEnvironment();
      expect(config.isDevelopment, isTrue);
      expect(config.hasApiBaseUrl, isFalse);
      expect(config.enableLogging, isTrue);
    });
  });
}
