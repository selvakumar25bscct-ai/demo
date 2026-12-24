import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:strayspark/constants/app_constants.dart';
import 'package:strayspark/core/result/result.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/feeding_point_model.dart';
import 'package:strayspark/providers/auth_provider.dart';
import 'package:strayspark/providers/feeding_point_provider.dart';
import 'package:strayspark/widgets/app_card.dart';
import 'package:strayspark/widgets/app_empty_state.dart';
import 'package:strayspark/widgets/app_error_state.dart';
import 'package:strayspark/widgets/app_loading_indicator.dart';

class FeedingPointApprovalScreen extends StatefulWidget {
  const FeedingPointApprovalScreen({
    super.key,
    required this.authProvider,
    required this.feedingPointProvider,
    this.showScaffold = true,
  });

  final AuthProvider authProvider;
  final FeedingPointProvider feedingPointProvider;
  final bool showScaffold;

  @override
  State<FeedingPointApprovalScreen> createState() =>
      _FeedingPointApprovalScreenState();
}

class _FeedingPointApprovalScreenState
    extends State<FeedingPointApprovalScreen> {
  String _filter = 'all';

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final user = widget.authProvider.currentUser;
    if (user != null) {
      await widget.feedingPointProvider.loadForAdministrator(user);
    }
  }

  @override
  Widget build(BuildContext context) {
    final content = AnimatedBuilder(
      animation: widget.feedingPointProvider,
      builder: (context, _) => _buildContent(context),
    );
    if (!widget.showScaffold) return content;
    return Scaffold(
      appBar: AppBar(title: const Text('Feeding point approvals')),
      body: SafeArea(child: content),
    );
  }

  Widget _buildContent(BuildContext context) {
    final user = widget.authProvider.currentUser;
    if (user == null) {
      return const AppEmptyState(
        title: 'Administrator sign-in required',
        description:
            'Sign in with an administrator account to review locations.',
        icon: Icons.lock_outline_rounded,
      );
    }
    final provider = widget.feedingPointProvider;
    if (provider.isLoading && provider.feedingPoints.isEmpty) {
      return const AppLoadingIndicator(
        message: 'Loading submitted feeding points',
      );
    }
    if (provider.hasError && provider.feedingPoints.isEmpty) {
      return AppErrorState(
        title: 'Unable to load submitted locations',
        message: provider.error!.message,
        onRetry: () => unawaited(_load()),
      );
    }
    final points = provider.feedingPoints
        .where(
          (point) => _filter == 'all' || point.registrationStatus == _filter,
        )
        .toList(growable: false);
    final pendingCount = provider.feedingPoints
        .where((point) => point.registrationStatus == 'pending')
        .length;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppConstants.spacingMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Feeding point approvals',
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppConstants.spacingXs),
          Text(
            '$pendingCount location${pendingCount == 1 ? '' : 's'} awaiting review',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppConstants.spacingMd),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _filter,
                  decoration: const InputDecoration(labelText: 'Show'),
                  items: const [
                    DropdownMenuItem(
                      value: 'all',
                      child: Text('All locations'),
                    ),
                    DropdownMenuItem(value: 'pending', child: Text('Pending')),
                    DropdownMenuItem(
                      value: 'approved',
                      child: Text('Approved'),
                    ),
                    DropdownMenuItem(
                      value: 'rejected',
                      child: Text('Rejected'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _filter = value);
                  },
                ),
              ),
              const SizedBox(width: AppConstants.spacingSm),
              IconButton(
                tooltip: 'Refresh submitted locations',
                onPressed: () => unawaited(_load()),
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          const SizedBox(height: AppConstants.spacingMd),
          if (provider.hasError) ...[
            Text(
              provider.error!.message,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            const SizedBox(height: AppConstants.spacingMd),
          ],
          if (points.isEmpty)
            AppEmptyState(
              title: _filter == 'all'
                  ? 'No feeding locations submitted'
                  : 'No $_filter locations',
              description: 'Submitted feeding locations will appear here.',
              icon: Icons.location_on_outlined,
            )
          else
            for (final point in points) ...[
              _ApprovalPointCard(
                point: point,
                onReview: () => _showDetails(point, user),
                onStatusChanged: (status) => _updateStatus(user, point, status),
              ),
              const SizedBox(height: AppConstants.spacingMd),
            ],
        ],
      ),
    );
  }

  Future<void> _showDetails(FeedingPointModel point, AuthUser user) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) => _ApprovalDetails(
        point: point,
        user: user,
        provider: widget.feedingPointProvider,
        onDecision: (decision, reason) =>
            _review(user, point, decision, reason, closeDetails: true),
      ),
    );
  }

  Future<void> _review(
    AuthUser user,
    FeedingPointModel point,
    String decision,
    String? rejectionReason, {
    bool closeDetails = false,
  }) async {
    final result = await widget.feedingPointProvider.reviewForAdministrator(
      user,
      point.id,
      registrationStatus: decision,
      rejectionReason: rejectionReason,
    );
    if (!mounted) return;
    final error = result.errorOrNull;
    if (error != null) {
      _showMessage(error.message);
      return;
    }
    if (closeDetails) Navigator.of(context).pop();
    _showMessage(
      decision == 'approved'
          ? 'Feeding point approved and activated.'
          : 'Feeding point rejected.',
    );
  }

  Future<void> _updateStatus(
    AuthUser user,
    FeedingPointModel point,
    String status,
  ) async {
    final result = await widget.feedingPointProvider
        .updateStatusForAdministrator(user, point.id, status: status);
    if (!mounted) return;
    _showMessage(
      result.errorOrNull?.message ??
          'Feeding point ${status == 'active' ? 'activated' : 'deactivated'}.',
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}

class _ApprovalPointCard extends StatelessWidget {
  const _ApprovalPointCard({
    required this.point,
    required this.onReview,
    required this.onStatusChanged,
  });

  final FeedingPointModel point;
  final VoidCallback onReview;
  final ValueChanged<String> onStatusChanged;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onReview,
            borderRadius: BorderRadius.circular(AppConstants.radiusLg),
            child: Padding(
              padding: const EdgeInsets.all(AppConstants.spacingMd),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _LocationPhoto(bytes: point.locationPhoto, size: 64),
                  const SizedBox(width: AppConstants.spacingMd),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          point.name,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: AppConstants.spacingXs),
                        Text(
                          point.address,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: AppConstants.spacingSm),
                        _StatusPill(status: point.registrationStatus),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
            ),
          ),
          if (point.registrationStatus == 'approved')
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppConstants.spacingMd,
                0,
                AppConstants.spacingMd,
                AppConstants.spacingSm,
              ),
              child: Row(
                children: [
                  const Expanded(child: Text('Scheduling availability')),
                  DropdownButton<String>(
                    value: point.status == 'inactive' ? 'inactive' : 'active',
                    items: const [
                      DropdownMenuItem(value: 'active', child: Text('Active')),
                      DropdownMenuItem(
                        value: 'inactive',
                        child: Text('Inactive'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null && value != point.status) {
                        onStatusChanged(value);
                      }
                    },
                  ),
                ],
              ),
            ),
          if (point.registrationStatus == 'rejected' &&
              point.rejectionReason != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppConstants.spacingMd,
                0,
                AppConstants.spacingMd,
                AppConstants.spacingMd,
              ),
              child: Text(
                'Reason: ${point.rejectionReason}',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      ),
    );
  }
}

class _ApprovalDetails extends StatelessWidget {
  const _ApprovalDetails({
    required this.point,
    required this.user,
    required this.provider,
    required this.onDecision,
  });

  final FeedingPointModel point;
  final AuthUser user;
  final FeedingPointProvider provider;
  final Future<void> Function(String decision, String? reason) onDecision;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppConstants.spacingLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(point.name, style: theme.textTheme.headlineSmall),
          const SizedBox(height: AppConstants.spacingSm),
          Wrap(
            spacing: AppConstants.spacingSm,
            runSpacing: AppConstants.spacingSm,
            children: [
              _StatusPill(status: point.registrationStatus),
              _StatusPill(status: point.status),
            ],
          ),
          const SizedBox(height: AppConstants.spacingMd),
          if (point.locationPhoto case final photo?)
            ClipRRect(
              borderRadius: BorderRadius.circular(AppConstants.radiusMd),
              child: Image.memory(
                photo,
                width: double.infinity,
                height: 210,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => const SizedBox(
                  height: 100,
                  child: Center(child: Icon(Icons.broken_image_outlined)),
                ),
              ),
            )
          else
            const _NoPhoto(),
          _Detail(label: 'Address', value: point.address),
          _Detail(
            label: 'GPS coordinates',
            value: point.latitude == null
                ? 'Not provided'
                : '${point.latitude}, ${point.longitude}',
          ),
          _Detail(label: 'Animal type', value: point.animalType),
          _Detail(
            label: 'Approximate animal count',
            value: point.animalCount.toString(),
          ),
          _Detail(
            label: 'Feeding requirements',
            value: point.feedingRequirements,
          ),
          if (point.description?.isNotEmpty == true)
            _Detail(label: 'Description', value: point.description!),
          if (point.rejectionReason?.isNotEmpty == true)
            _Detail(label: 'Rejection reason', value: point.rejectionReason!),
          const SizedBox(height: AppConstants.spacingLg),
          Text('Approval history', style: theme.textTheme.titleLarge),
          const SizedBox(height: AppConstants.spacingSm),
          FutureBuilder<Result<List<FeedingPointApprovalHistory>>>(
            future: provider.loadApprovalHistory(user, point.id),
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const Padding(
                  padding: EdgeInsets.all(AppConstants.spacingMd),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final result = snapshot.data!;
              if (result.errorOrNull case final error?) {
                return Text(
                  error.message,
                  style: TextStyle(color: theme.colorScheme.error),
                );
              }
              final history = result.valueOrNull!;
              if (history.isEmpty) {
                return Text(
                  'No review decisions have been recorded.',
                  style: theme.textTheme.bodyMedium,
                );
              }
              return Column(
                children: [
                  for (final entry in history)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        entry.registrationStatus == 'approved'
                            ? Icons.check_circle_outline_rounded
                            : entry.registrationStatus == 'rejected'
                            ? Icons.cancel_outlined
                            : Icons.swap_horiz_rounded,
                      ),
                      title: Text(
                        '${_label(entry.registrationStatus)} · ${_label(entry.status)}',
                      ),
                      subtitle: Text(
                        [
                          if (entry.actorName case final actor?) 'By $actor',
                          entry.createdAt.toLocal().toString(),
                          if (entry.rejectionReason case final reason?)
                            'Reason: $reason',
                        ].join('\n'),
                      ),
                      isThreeLine: entry.rejectionReason != null,
                    ),
                ],
              );
            },
          ),
          if (point.registrationStatus == 'pending') ...[
            const SizedBox(height: AppConstants.spacingMd),
            FilledButton.icon(
              onPressed: () => onDecision('approved', null),
              icon: const Icon(Icons.check_rounded),
              label: const Text('Approve location'),
            ),
            const SizedBox(height: AppConstants.spacingSm),
            OutlinedButton.icon(
              onPressed: () => _askRejectionReason(context),
              icon: const Icon(Icons.close_rounded),
              label: const Text('Reject location'),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _askRejectionReason(BuildContext context) async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => _RejectionReasonDialog(controller: controller),
    );
    controller.dispose();
    if (reason != null) await onDecision('rejected', reason);
  }
}

class _RejectionReasonDialog extends StatefulWidget {
  const _RejectionReasonDialog({required this.controller});

  final TextEditingController controller;

  @override
  State<_RejectionReasonDialog> createState() => _RejectionReasonDialogState();
}

class _RejectionReasonDialogState extends State<_RejectionReasonDialog> {
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Reject feeding point'),
    content: TextField(
      controller: widget.controller,
      autofocus: true,
      minLines: 2,
      maxLines: 4,
      textCapitalization: TextCapitalization.sentences,
      decoration: const InputDecoration(
        labelText: 'Reason for rejection',
        hintText: 'Tell the submitter what needs to change',
      ),
      onChanged: (_) => setState(() {}),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: widget.controller.text.trim().isEmpty
            ? null
            : () => Navigator.of(context).pop(widget.controller.text.trim()),
        child: const Text('Reject'),
      ),
    ],
  );
}

class _Detail extends StatelessWidget {
  const _Detail({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppConstants.spacingMd),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: AppConstants.spacingXs),
        Text(value, style: Theme.of(context).textTheme.bodyMedium),
      ],
    ),
  );
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (label, background, foreground) = switch (status) {
      'approved' => (
        'Approved',
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
      ),
      'active' => (
        'Active',
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
      ),
      'inactive' => (
        'Inactive',
        scheme.surfaceContainerHighest,
        scheme.onSurfaceVariant,
      ),
      'rejected' => (
        'Rejected',
        scheme.errorContainer,
        scheme.onErrorContainer,
      ),
      _ => ('Pending', scheme.secondaryContainer, scheme.onSecondaryContainer),
    };
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppConstants.spacingSm,
        vertical: AppConstants.spacingXs,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppConstants.radiusMd),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: foreground),
      ),
    );
  }
}

class _LocationPhoto extends StatelessWidget {
  const _LocationPhoto({required this.bytes, required this.size});

  final Uint8List? bytes;
  final double size;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(AppConstants.radiusMd),
    child: SizedBox(
      width: size,
      height: size,
      child: bytes == null
          ? ColoredBox(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: const Icon(Icons.location_on_outlined),
            )
          : Image.memory(bytes!, fit: BoxFit.cover),
    ),
  );
}

class _NoPhoto extends StatelessWidget {
  const _NoPhoto();

  @override
  Widget build(BuildContext context) => Container(
    height: 100,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(AppConstants.radiusMd),
    ),
    child: const Text('No location photograph submitted'),
  );
}

String _label(String value) => switch (value) {
  'approved' => 'Approved',
  'rejected' => 'Rejected',
  'pending' => 'Pending',
  'active' => 'Active',
  'inactive' => 'Inactive',
  'needs_attention' => 'Needs attention',
  _ => value,
};
