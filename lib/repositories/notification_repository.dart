import 'package:strayspark/models/notification_model.dart';
import 'package:strayspark/repositories/sqlite_repository.dart';
import 'package:strayspark/services/notification_service.dart';

final class NotificationRepository extends SqliteRepository<NotificationModel> {
  const NotificationRepository({required NotificationService service})
    : super(service: service);
}
