import 'package:strayspark/models/notification_model.dart';
import 'package:strayspark/services/sqlite_entity_service.dart';

final class NotificationService extends SqliteEntityService<NotificationModel> {
  const NotificationService({required super.databaseService})
    : super(
        tableName: 'notifications',
        fromDatabaseRow: NotificationModel.fromDatabaseRow,
      );
}
