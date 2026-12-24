import 'package:strayspark/core/errors/app_exception.dart';
import 'package:strayspark/core/result/result.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/feeding_point_model.dart';
import 'package:strayspark/repositories/sqlite_repository.dart';
import 'package:strayspark/services/feeding_point_service.dart';

final class FeedingPointRepository extends SqliteRepository<FeedingPointModel> {
  const FeedingPointRepository({required FeedingPointService service})
    : _feedingPointService = service,
      super(service: service);

  final FeedingPointService _feedingPointService;

  Future<Result<List<FeedingPointModel>>> getForUser(AuthUser user) => _run(
    () => _feedingPointService.getForUser(user),
    'Unable to load feeding point registrations.',
  );

  Future<Result<List<FeedingPointModel>>> getForAdministrator(AuthUser user) =>
      _run(
        () => _feedingPointService.getForAdministrator(user),
        'Unable to load submitted feeding points.',
      );

  Future<Result<List<FeedingPointApprovalHistory>>> getApprovalHistory(
    AuthUser user,
    String feedingPointId,
  ) => _run(
    () => _feedingPointService.getApprovalHistory(user, feedingPointId),
    'Unable to load feeding point approval history.',
  );

  Future<Result<FeedingPointModel>> createForUser(
    AuthUser user,
    FeedingPointModel item,
  ) => _run(
    () => _feedingPointService.createForUser(user, item),
    'Unable to submit the feeding point.',
  );

  Future<Result<FeedingPointModel>> updateForUser(
    AuthUser user,
    FeedingPointModel item,
  ) => _run(
    () => _feedingPointService.updateForUser(user, item),
    'Unable to update the feeding point.',
  );

  Future<Result<FeedingPointModel>> reviewForAdministrator(
    AuthUser user,
    String feedingPointId, {
    required String registrationStatus,
    String? rejectionReason,
  }) => _run(
    () => _feedingPointService.reviewForAdministrator(
      user,
      feedingPointId,
      registrationStatus: registrationStatus,
      rejectionReason: rejectionReason,
    ),
    'Unable to save the feeding point review.',
  );

  Future<Result<FeedingPointModel>> updateStatusForAdministrator(
    AuthUser user,
    String feedingPointId, {
    required String status,
  }) => _run(
    () => _feedingPointService.updateStatusForAdministrator(
      user,
      feedingPointId,
      status: status,
    ),
    'Unable to update the feeding point status.',
  );

  Future<Result<T>> _run<T>(
    Future<T> Function() operation,
    String storageMessage,
  ) async {
    try {
      return Success(await operation());
    } on AppException catch (error) {
      return Failure(error);
    } on Exception catch (error, stackTrace) {
      return Failure(
        StorageException(storageMessage, cause: error, stackTrace: stackTrace),
      );
    }
  }
}
