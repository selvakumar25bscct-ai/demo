import 'package:strayspark/core/result/result.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/notification_model.dart';
import 'package:strayspark/providers/base_provider.dart';
import 'package:strayspark/repositories/notification_repository.dart';

final class NotificationProvider extends BaseProvider {
  NotificationProvider({required this.repository});

  final NotificationRepository repository;
  List<NotificationModel> notifications = const [];
  int unreadCount = 0;

  Future<Result<List<NotificationModel>>> load(
    AuthUser user, {
    bool syncAlerts = true,
  }) async {
    final result = await runGuarded(
      () => repository.getForUser(user, syncAlerts: syncAlerts),
    );
    if (result case Success<List<NotificationModel>>(:final value)) {
      notifications = value;
      unreadCount = value.where((item) => !item.isRead).length;
      notifyListeners();
    }
    return result;
  }

  Future<void> refreshUnreadCount(AuthUser user) async {
    final result = await repository.getUnreadCount(user);
    if (result case Success<int>(:final value)) {
      if (unreadCount != value) {
        unreadCount = value;
        notifyListeners();
      }
    }
  }

  Future<Result<NotificationModel>> markAsRead({
    required AuthUser user,
    required String notificationId,
  }) async {
    final result = await repository.markAsRead(
      user: user,
      notificationId: notificationId,
    );
    if (result case Success<NotificationModel>(:final value)) {
      notifications = [
        for (final item in notifications)
          if (item.id == value.id) value else item,
      ];
      unreadCount = notifications.where((item) => !item.isRead).length;
      notifyListeners();
    }
    return result;
  }

  Future<Result<int>> markAllAsRead(AuthUser user) async {
    final result = await repository.markAllAsRead(user);
    if (result case Success<int>()) {
      final now = DateTime.now().toUtc();
      notifications = [
        for (final item in notifications)
          item.isRead
              ? item
              : NotificationModel(
                  id: item.id,
                  userId: item.userId,
                  category: item.category,
                  title: item.title,
                  body: item.body,
                  relatedEntityType: item.relatedEntityType,
                  relatedEntityId: item.relatedEntityId,
                  readAt: now,
                  createdAt: item.createdAt,
                ),
      ];
      unreadCount = 0;
      notifyListeners();
    }
    return result;
  }

  Future<Result<int>> sendAnnouncement({
    required AuthUser admin,
    required String title,
    required String body,
    String? targetRole,
  }) async {
    final result = await runGuarded(
      () => repository.sendAnnouncement(
        admin: admin,
        title: title,
        body: body,
        targetRole: targetRole,
      ),
    );
    if (result case Success<int>()) {
      await load(admin, syncAlerts: false);
    }
    return result;
  }
}
