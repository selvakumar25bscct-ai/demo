import 'package:strayspark/models/feeding_schedule_model.dart';
import 'package:strayspark/repositories/sqlite_repository.dart';
import 'package:strayspark/services/schedule_service.dart';

final class ScheduleRepository extends SqliteRepository<FeedingScheduleModel> {
  const ScheduleRepository({required ScheduleService service})
    : super(service: service);
}
