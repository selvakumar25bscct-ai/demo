import 'package:strayspark/models/activity_log_model.dart';
import 'package:strayspark/services/sqlite_entity_service.dart';

final class ActivityLogService extends SqliteEntityService<ActivityLogModel> {
  const ActivityLogService({required super.databaseService})
    : super(
        tableName: 'activity_logs',
        fromDatabaseRow: ActivityLogModel.fromDatabaseRow,
      );
}
