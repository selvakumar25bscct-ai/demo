import 'package:strayspark/models/feeding_schedule_model.dart';
import 'package:strayspark/services/sqlite_entity_service.dart';

final class ScheduleService extends SqliteEntityService<FeedingScheduleModel> {
  const ScheduleService({required super.databaseService})
    : super(
        tableName: 'feeding_schedules',
        fromDatabaseRow: FeedingScheduleModel.fromDatabaseRow,
      );
}
