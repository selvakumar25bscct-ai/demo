import 'package:strayspark/core/errors/app_exception.dart';
import 'package:strayspark/core/result/result.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/feeding_schedule_model.dart';
import 'package:strayspark/services/schedule_service.dart';

final class ScheduleRepository {
  const ScheduleRepository({required this.service});

  final ScheduleService service;

  Future<Result<List<FeedingScheduleView>>> getForViewer(AuthUser user) =>
      _run(() => service.getForViewer(user));

  Future<Result<List<FeedingPointScheduleOption>>> getLocations(
    AuthUser admin,
  ) => _run(() => service.getLocations(admin));

  Future<Result<List<VolunteerScheduleOption>>> getActiveVolunteers(
    AuthUser admin,
  ) => _run(() => service.getActiveVolunteers(admin));

  Future<Result<FeedingScheduleView>> createLegacy(FeedingScheduleModel item) =>
      _run(() => service.createLegacy(item));

  Future<Result<FeedingScheduleView>> create(FeedingScheduleModel item) =>
      createLegacy(item);

  Future<Result<FeedingScheduleModel>> getById(String id) =>
      _run(() => service.getByIdLegacy(id));

  Future<Result<List<FeedingScheduleView>>> createSchedule({
    required AuthUser admin,
    required String feedingPointId,
    required DateTime start,
    required DateTime end,
    required String frequency,
    required List<String> volunteerIds,
    String? notes,
  }) => _run(
    () => service.createSchedule(
      admin: admin,
      feedingPointId: feedingPointId,
      start: start,
      end: end,
      frequency: frequency,
      volunteerIds: volunteerIds,
      notes: notes,
    ),
  );

  Future<Result<FeedingScheduleView>> update({
    required AuthUser admin,
    required String scheduleId,
    required String feedingPointId,
    required DateTime start,
    required DateTime end,
    required String frequency,
    required List<String> volunteerIds,
    String? notes,
  }) => _run(
    () => service.updateSchedule(
      admin: admin,
      scheduleId: scheduleId,
      feedingPointId: feedingPointId,
      start: start,
      end: end,
      frequency: frequency,
      volunteerIds: volunteerIds,
      notes: notes,
    ),
  );

  Future<Result<FeedingScheduleView>> cancel({
    required AuthUser admin,
    required String scheduleId,
  }) =>
      _run(() => service.cancelSchedule(admin: admin, scheduleId: scheduleId));

  Future<Result<T>> _run<T>(Future<T> Function() operation) async {
    try {
      return Success(await operation());
    } on AppException catch (error) {
      return Failure(error);
    } on Exception catch (error, stackTrace) {
      return Failure(
        StorageException(
          'Unable to complete the feeding schedule operation.',
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }
}
