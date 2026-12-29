import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:strayspark/constants/app_constants.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/models/notification_model.dart';
import 'package:strayspark/providers/auth_provider.dart';
import 'package:strayspark/providers/notification_provider.dart';
import 'package:strayspark/widgets/app_card.dart';
import 'package:strayspark/widgets/app_empty_state.dart';
import 'package:strayspark/widgets/app_error_state.dart';
import 'package:strayspark/widgets/app_loading_indicator.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({
    super.key,
    required this.authProvider,
    required this.notificationProvider,
    this.showScaffold = true,
  });

  final AuthProvider authProvider;
  final NotificationProvider notificationProvider;
  final bool showScaffold;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _unreadOnly = false;

  AuthUser? get _user => widget.authProvider.currentUser;
  bool get _isAdmin => _user?.role == DashboardRole.administrator;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final user = _user;
    if (user == null) return;
    await widget.notificationProvider.load(user);
  }

  @override
  Widget build(BuildContext context) {
    final content = AnimatedBuilder(
      animation: widget.notificationProvider,
      builder: (context, _) => _buildBody(context),
    );
    if (!widget.showScaffold) return content;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          AnimatedBuilder(
            animation: widget.notificationProvider,
            builder: (context, _) => widget.notificationProvider.unreadCount > 0
                ? TextButton(
                    onPressed: _markAllRead,
                    child: const Text('Mark all read'),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
      floatingActionButton: _isAdmin
          ? FloatingActionButton.extended(
              onPressed: _openAnnouncementDialog,
              icon: const Icon(Icons.campaign_rounded),
              label: const Text('Announce'),
            )
          : null,
      body: SafeArea(child: content),
    );
  }

  Widget _buildBody(BuildContext context) {
    final user = _user;
    if (user == null) {
      return const AppEmptyState(
        title: 'Sign in to view notifications',
        description: 'Your alerts and updates appear here after signing in.',
        icon: Icons.notifications_off_outlined,
      );
    }
    final provider = widget.notificationProvider;
    if (provider.isLoading && provider.notifications.isEmpty) {
      return const AppLoadingIndicator(message: 'Loading notifications');
    }
    if (provider.hasError && provider.notifications.isEmpty) {
      return AppErrorState(
        title: 'Unable to load notifications',
        message: provider.error!.message,
        onRetry: () => unawaited(_load()),
      );
    }

    final items = _unreadOnly
        ? provider.notifications
              .where((item) => !item.isRead)
              .toList(growable: false)
        : provider.notifications;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppConstants.spacingMd,
          AppConstants.spacingMd,
          AppConstants.spacingMd,
          96,
        ),
        children: [
          Row(
            children: [
              FilterChip(
                label: Text('All (${provider.notifications.length})'),
                selected: !_unreadOnly,
                onSelected: (_) => setState(() => _unreadOnly = false),
              ),
              const SizedBox(width: AppConstants.spacingSm),
              FilterChip(
                label: Text('Unread (${provider.unreadCount})'),
                selected: _unreadOnly,
                onSelected: (_) => setState(() => _unreadOnly = true),
              ),
            ],
          ),
          const SizedBox(height: AppConstants.spacingMd),
          if (items.isEmpty)
            AppEmptyState(
              title: _unreadOnly ? 'All caught up' : 'No notifications yet',
              description: _unreadOnly
                  ? 'You have no unread notifications.'
                  : 'Alerts for duties, feeding points, supplies, and announcements will appear here.',
              icon: Icons.notifications_none_rounded,
            )
          else
            for (final notification in items) ...[
              _NotificationCard(
                notification: notification,
                onTap: () => _openNotification(notification),
              ),
              const SizedBox(height: AppConstants.spacingSm),
            ],
        ],
      ),
    );
  }

  Future<void> _markAllRead() async {
    final user = _user;
    if (user == null) return;
    final result = await widget.notificationProvider.markAllAsRead(user);
    if (!mounted) return;
    result.fold(
      onSuccess: (count) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            count == 0
                ? 'No unread notifications.'
                : 'Marked $count notification${count == 1 ? '' : 's'} as read.',
          ),
        ),
      ),
      onFailure: (error) => ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message))),
    );
  }

  Future<void> _openNotification(NotificationModel notification) async {
    final user = _user;
    if (user != null && !notification.isRead) {
      unawaited(
        widget.notificationProvider.markAsRead(
          user: user,
          notificationId: notification.id,
        ),
      );
    }
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        final time = notification.createdAt?.toLocal();
        final timestamp = time == null
            ? ''
            : '${time.year}-${time.month.toString().padLeft(2, '0')}-'
                  '${time.day.toString().padLeft(2, '0')} '
                  '${time.hour.toString().padLeft(2, '0')}:'
                  '${time.minute.toString().padLeft(2, '0')}';
        return Padding(
          padding: const EdgeInsets.all(AppConstants.spacingLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                notification.categoryLabel.toUpperCase(),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppConstants.spacingXs),
              Text(
                notification.title,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (timestamp.isNotEmpty) ...[
                const SizedBox(height: AppConstants.spacingXs),
                Text(
                  timestamp,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: AppConstants.spacingMd),
              Text(notification.body, style: theme.textTheme.bodyLarge),
              const SizedBox(height: AppConstants.spacingLg),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openAnnouncementDialog() async {
    final admin = _user;
    if (admin == null) return;
    final titleController = TextEditingController();
    final bodyController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    String audience = 'all';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Send announcement'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: audience,
                    decoration: const InputDecoration(labelText: 'Audience'),
                    items: const [
                      DropdownMenuItem(value: 'all', child: Text('All users')),
                      DropdownMenuItem(
                        value: 'volunteer',
                        child: Text('Volunteers only'),
                      ),
                      DropdownMenuItem(
                        value: 'community_member',
                        child: Text('Community members only'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() => audience = value);
                      }
                    },
                  ),
                  const SizedBox(height: AppConstants.spacingMd),
                  TextFormField(
                    controller: titleController,
                    decoration: const InputDecoration(labelText: 'Title'),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Title is required.'
                        : null,
                  ),
                  const SizedBox(height: AppConstants.spacingMd),
                  TextFormField(
                    controller: bodyController,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Message'),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Message is required.'
                        : null,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.of(dialogContext).pop(true);
                }
              },
              child: const Text('Send'),
            ),
          ],
        ),
      ),
    );
    final title = titleController.text.trim();
    final body = bodyController.text.trim();
    titleController.dispose();
    bodyController.dispose();
    if (confirmed != true || !mounted) return;

    final result = await widget.notificationProvider.sendAnnouncement(
      admin: admin,
      title: title,
      body: body,
      targetRole: audience == 'all' ? null : audience,
    );
    if (!mounted) return;
    result.fold(
      onSuccess: (count) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Announcement sent to $count active user${count == 1 ? '' : 's'}.',
          ),
        ),
      ),
      onFailure: (error) => ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message))),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({required this.notification, required this.onTap});

  final NotificationModel notification;
  final VoidCallback onTap;

  IconData get _icon => switch (notification.category) {
    'assignment' => Icons.assignment_ind_rounded,
    'schedule' => Icons.schedule_rounded,
    'supply_request' => Icons.inventory_2_rounded,
    'feeding_report' => Icons.fact_check_rounded,
    _ => Icons.campaign_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final unread = !notification.isRead;
    final created = notification.createdAt?.toLocal();
    final dateLabel = created == null
        ? ''
        : '${created.year}-${created.month.toString().padLeft(2, '0')}-'
              '${created.day.toString().padLeft(2, '0')} '
              '${created.hour.toString().padLeft(2, '0')}:'
              '${created.minute.toString().padLeft(2, '0')}';

    return AppCard(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            backgroundColor: unread
                ? colors.primaryContainer
                : colors.surfaceContainerHighest,
            child: Icon(
              _icon,
              size: AppConstants.iconSizeSm,
              color: unread ? colors.primary : colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: AppConstants.spacingMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        notification.title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: unread ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ),
                    if (unread)
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: colors.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppConstants.spacingXs),
                Text(
                  notification.body,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppConstants.spacingXs),
                Text(
                  '${notification.categoryLabel} · $dateLabel',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
