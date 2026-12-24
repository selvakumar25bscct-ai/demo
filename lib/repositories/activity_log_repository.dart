import 'package:strayspark/models/activity_log_model.dart';
import 'package:strayspark/repositories/sqlite_repository.dart';
import 'package:strayspark/services/activity_log_service.dart';

final class ActivityLogRepository extends SqliteRepository<ActivityLogModel> {
  const ActivityLogRepository({required ActivityLogService service})
    : super(service: service);
}
