import 'package:strayspark/core/result/result.dart';
import 'package:strayspark/models/analytics_model.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/providers/base_provider.dart';
import 'package:strayspark/repositories/analytics_repository.dart';

final class AnalyticsProvider extends BaseProvider {
  AnalyticsProvider({required this.repository});

  final AnalyticsRepository repository;
  AnalyticsPeriod period = AnalyticsPeriod.weekly;
  AdminAnalyticsSnapshot? snapshot;

  Future<Result<AdminAnalyticsSnapshot>> load({
    required AuthUser admin,
    AnalyticsPeriod? selectedPeriod,
  }) async {
    final activePeriod = selectedPeriod ?? period;
    period = activePeriod;
    final result = await runGuarded(
      () => repository.getAdminAnalytics(admin: admin, period: activePeriod),
    );
    if (result case Success<AdminAnalyticsSnapshot>(:final value)) {
      snapshot = value;
      notifyListeners();
    }
    return result;
  }
}
