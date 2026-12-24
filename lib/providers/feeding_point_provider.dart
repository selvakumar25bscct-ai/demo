import 'package:strayspark/core/result/result.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/feeding_point_model.dart';
import 'package:strayspark/providers/base_provider.dart';
import 'package:strayspark/repositories/feeding_point_repository.dart';

final class FeedingPointProvider extends BaseProvider {
  FeedingPointProvider({required this.repository});

  final FeedingPointRepository repository;
  List<FeedingPointModel> _feedingPoints = const [];

  List<FeedingPointModel> get feedingPoints => _feedingPoints;

  Future<Result<List<FeedingPointModel>>> loadForUser(AuthUser user) async {
    final result = await runGuarded(() => repository.getForUser(user));
    if (result case Success<List<FeedingPointModel>>(:final value)) {
      _feedingPoints = value;
      notifyListeners();
    }
    return result;
  }

  Future<Result<FeedingPointModel>> saveForUser(
    AuthUser user,
    FeedingPointModel item,
  ) async {
    final result = await runGuarded(
      () => item.id.isEmpty
          ? repository.createForUser(user, item)
          : repository.updateForUser(user, item),
    );
    if (result case Success<FeedingPointModel>(:final value)) {
      _feedingPoints =
          [
            for (final existing in _feedingPoints)
              if (existing.id != value.id) existing,
            value,
          ]..sort(
            (first, second) =>
                int.parse(second.id).compareTo(int.parse(first.id)),
          );
      notifyListeners();
    }
    return result;
  }
}
