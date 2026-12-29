import 'package:strayspark/core/result/result.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/feeding_schedule_model.dart';
import 'package:strayspark/providers/base_provider.dart';
import 'package:strayspark/repositories/schedule_repository.dart';
import 'package:strayspark/services/schedule_service.dart';

final class ScheduleProvider extends BaseProvider {
  ScheduleProvider({required this.repository});

  final ScheduleRepository repository;
  List<FeedingScheduleView> schedules = const [];

  Future<Result<List<FeedingScheduleView>>> load(AuthUser user) async {
    final result = await runGuarded(() => repository.getForViewer(user));
    if (result case Success<List<FeedingScheduleView>>(:final value)) {
      schedules = value;
      notifyListeners();
    }
    return result;
  }

  Future<Result<List<FeedingPointScheduleOption>>> loadLocations(
    AuthUser admin,
  ) => repository.getLocations(admin);

  Future<Result<List<VolunteerScheduleOption>>> loadActiveVolunteers(
    AuthUser admin,
  ) => repository.getActiveVolunteers(admin);

  Future<Result<List<FeedingScheduleView>>> create({
    required AuthUser admin,
    required String feedingPointId,
    required DateTime start,
    required DateTime end,
    required String frequency,
    required List<String> volunteerIds,
    String? notes,
  }) async {
    final result = await runGuarded(
      () => repository.createSchedule(
        admin: admin,
        feedingPointId: feedingPointId,
        start: start,
        end: end,
        frequency: frequency,
        volunteerIds: volunteerIds,
        notes: notes,
      ),
    );
    if (result case Success<List<FeedingScheduleView>>()) {
      await load(admin);
    }
    return result;
  }

  Future<Result<FeedingScheduleView>> update({
    required AuthUser admin,
    required String scheduleId,
    required String feedingPointId,
    required DateTime start,
    required DateTime end,
    required String frequency,
    required List<String> volunteerIds,
    String? notes,
  }) async {
    final result = await runGuarded(
      () => repository.update(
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
    if (result case Success<FeedingScheduleView>()) {
      await load(admin);
    }
    return result;
  }

  Future<Result<FeedingScheduleView>> cancel({
    required AuthUser admin,
    required String scheduleId,
  }) async {
    final result = await runGuarded(
      () => repository.cancel(admin: admin, scheduleId: scheduleId),
    );
    if (result case Success<FeedingScheduleView>()) {
      await load(admin);
    }
    return result;
  }
}
