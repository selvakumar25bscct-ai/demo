import 'package:strayspark/core/errors/app_exception.dart';
import 'package:strayspark/core/result/result.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/notification_model.dart';
import 'package:strayspark/repositories/sqlite_repository.dart';
import 'package:strayspark/services/notification_service.dart';

final class NotificationRepository extends SqliteRepository<NotificationModel> {
  const NotificationRepository({required NotificationService service})
    : _notificationService = service,
      super(service: service);

  final NotificationService _notificationService;

  Future<Result<List<NotificationModel>>> getForUser(
    AuthUser user, {
    bool syncAlerts = true,
  }) => _run(
    () => _notificationService.getForUser(user, syncAlerts: syncAlerts),
  );

  Future<Result<int>> getUnreadCount(AuthUser user) =>
      _run(() => _notificationService.getUnreadCount(user));

  Future<Result<NotificationModel>> markAsRead({
    required AuthUser user,
    required String notificationId,
  }) => _run(
    () => _notificationService.markAsRead(
      user: user,
      notificationId: notificationId,
    ),
  );

  Future<Result<int>> markAllAsRead(AuthUser user) =>
      _run(() => _notificationService.markAllAsRead(user));

  Future<Result<int>> sendAnnouncement({
    required AuthUser admin,
    required String title,
    required String body,
    String? targetRole,
  }) => _run(
    () => _notificationService.sendAnnouncement(
      admin: admin,
      title: title,
      body: body,
      targetRole: targetRole,
    ),
  );

  Future<Result<T>> _run<T>(Future<T> Function() operation) async {
    try {
      return Success(await operation());
    } on AppException catch (error) {
      return Failure(error);
    } on Exception catch (error, stackTrace) {
      return Failure(
        StorageException(
          'Unable to complete the notification operation.',
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }
}
