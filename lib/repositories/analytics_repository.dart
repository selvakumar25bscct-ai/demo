import 'package:strayspark/core/errors/app_exception.dart';
import 'package:strayspark/core/result/result.dart';
import 'package:strayspark/models/analytics_model.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/services/analytics_service.dart';

final class AnalyticsRepository {
  const AnalyticsRepository({required this.service});

  final AnalyticsService service;

  Future<Result<AdminAnalyticsSnapshot>> getAdminAnalytics({
    required AuthUser admin,
    AnalyticsPeriod period = AnalyticsPeriod.weekly,
  }) async {
    try {
      return Success(
        await service.getAdminAnalytics(admin: admin, period: period),
      );
    } on AppException catch (error) {
      return Failure(error);
    } on Exception catch (error, stackTrace) {
      return Failure(
        StorageException(
          'Unable to load analytics from the database.',
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }
}
