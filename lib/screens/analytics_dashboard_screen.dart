import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:strayspark/constants/app_constants.dart';
import 'package:strayspark/models/analytics_model.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/providers/analytics_provider.dart';
import 'package:strayspark/providers/auth_provider.dart';
import 'package:strayspark/widgets/app_card.dart';
import 'package:strayspark/widgets/app_empty_state.dart';
import 'package:strayspark/widgets/app_error_state.dart';
import 'package:strayspark/widgets/app_loading_indicator.dart';
import 'package:strayspark/widgets/dashboard_bar_chart.dart';

class AnalyticsDashboardScreen extends StatefulWidget {
  const AnalyticsDashboardScreen({
    super.key,
    required this.authProvider,
    required this.analyticsProvider,
    this.showScaffold = true,
  });

  final AuthProvider authProvider;
  final AnalyticsProvider analyticsProvider;
  final bool showScaffold;

  @override
  State<AnalyticsDashboardScreen> createState() =>
      _AnalyticsDashboardScreenState();
}

class _AnalyticsDashboardScreenState extends State<AnalyticsDashboardScreen> {
  AuthUser? get _user => widget.authProvider.currentUser;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load([AnalyticsPeriod? period]) async {
    final user = _user;
    if (user == null || user.role != DashboardRole.administrator) return;
    await widget.analyticsProvider.load(admin: user, selectedPeriod: period);
  }

  @override
  Widget build(BuildContext context) {
    final content = AnimatedBuilder(
      animation: widget.analyticsProvider,
      builder: (context, _) => _buildBody(context),
    );
    if (!widget.showScaffold) return content;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Analytics & reports'),
        actions: [
          IconButton(
            tooltip: 'Refresh analytics',
            onPressed: () => unawaited(_load()),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(child: content),
    );
  }

  Widget _buildBody(BuildContext context) {
    final user = _user;
    if (user == null || user.role != DashboardRole.administrator) {
      return const AppEmptyState(
        title: 'Administrator access required',
        description:
            'Operational analytics and reports are restricted to administrators.',
        icon: Icons.admin_panel_settings_outlined,
      );
    }

    final provider = widget.analyticsProvider;
    final snapshot = provider.snapshot;
    if (provider.isLoading && snapshot == null) {
      return const AppLoadingIndicator(message: 'Calculating live analytics');
    }
    if (provider.hasError && snapshot == null) {
      return AppErrorState(
        title: 'Unable to load analytics',
        message: provider.error!.message,
        onRetry: () => unawaited(_load()),
      );
    }
    if (snapshot == null) {
      return const AppEmptyState(
        title: 'No analytics available',
        description: 'Pull to refresh to generate live statistics.',
        icon: Icons.insights_rounded,
      );
    }

    final theme = Theme.of(context);
    final activitySeries = snapshot.activeActivitySeries;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(AppConstants.spacingMd),
        children: [
          Text(
            'Analytics & insights',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppConstants.spacingXs),
          Text(
            'All metrics are calculated directly from live StraySpark database records.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppConstants.spacingMd),
          SegmentedButton<AnalyticsPeriod>(
            segments: const [
              ButtonSegment(
                value: AnalyticsPeriod.weekly,
                label: Text('Weekly'),
                icon: Icon(Icons.view_week_outlined),
              ),
              ButtonSegment(
                value: AnalyticsPeriod.monthly,
                label: Text('Monthly'),
                icon: Icon(Icons.calendar_month_outlined),
              ),
            ],
            selected: {provider.period},
            onSelectionChanged: (selection) {
              unawaited(_load(selection.first));
            },
          ),
          const SizedBox(height: AppConstants.spacingMd),
          _MetricGrid(
            items: [
              _MetricEntry(
                label: 'Total volunteers',
                value: '${snapshot.totalVolunteers}',
                detail: '${snapshot.activeVolunteers} active',
                icon: Icons.groups_rounded,
              ),
              _MetricEntry(
                label: 'Approved points',
                value: '${snapshot.totalApprovedFeedingPoints}',
                detail: '${snapshot.pendingFeedingPoints} pending review',
                icon: Icons.location_on_rounded,
              ),
              _MetricEntry(
                label: 'Completed duties',
                value: '${snapshot.completedFeedingDuties}',
                detail: '${snapshot.pendingFeedingDuties} pending',
                icon: Icons.task_alt_rounded,
              ),
              _MetricEntry(
                label: 'Missed duties',
                value: '${snapshot.missedFeedingDuties}',
                detail: snapshot.period.label,
                icon: Icons.event_busy_rounded,
              ),
              _MetricEntry(
                label: 'Location coverage',
                value:
                    '${snapshot.feedingLocationCoveragePercent.toStringAsFixed(0)}%',
                detail:
                    '${snapshot.coveredFeedingPoints} of ${snapshot.totalApprovedFeedingPoints} fed',
                icon: Icons.map_rounded,
              ),
              _MetricEntry(
                label: 'Supply requests',
                value: '${snapshot.totalSupplyRequests}',
                detail:
                    '${snapshot.pendingSupplyRequests} pending · '
                    '${snapshot.deliveredSupplyRequests} delivered',
                icon: Icons.inventory_2_rounded,
              ),
              _MetricEntry(
                label: 'Total supply qty',
                value: _fmt(snapshot.totalSupplyQuantityRequested),
                detail: 'Requested in period',
                icon: Icons.scale_rounded,
              ),
              _MetricEntry(
                label: 'Inventory health',
                value: '${snapshot.totalInventoryItems}',
                detail:
                    '${snapshot.lowStockItems} low · '
                    '${snapshot.expiredInventoryItems} expired',
                icon: Icons.warehouse_rounded,
              ),
            ],
          ),
          const SizedBox(height: AppConstants.spacingMd),
          if (activitySeries.isNotEmpty)
            DashboardBarChart(
              title: snapshot.period == AnalyticsPeriod.weekly
                  ? 'Weekly feeding activity'
                  : 'Monthly feeding activity',
              values: activitySeries.map((b) => b.count).toList(growable: false),
              labels: activitySeries.map((b) => b.label).toList(growable: false),
            ),
          const SizedBox(height: AppConstants.spacingMd),
          if (snapshot.supplyActivity.isNotEmpty)
            DashboardBarChart(
              title: 'Supply requests by status (${snapshot.period.label})',
              values: snapshot.supplyActivity
                  .map((b) => b.count)
                  .toList(growable: false),
              labels: snapshot.supplyActivity
                  .map((b) => b.label)
                  .toList(growable: false),
            ),
          const SizedBox(height: AppConstants.spacingMd),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Food inventory levels by category',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: AppConstants.spacingSm),
                if (snapshot.categoryStock.isEmpty)
                  Text(
                    'No inventory items recorded yet.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  )
                else
                  for (final entry in snapshot.categoryStock) ...[
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(entry.label),
                      subtitle: Text(
                        '${entry.itemCount} item${entry.itemCount == 1 ? '' : 's'}'
                        ' · ${entry.lowStockCount} low stock',
                      ),
                      trailing: Text(
                        _fmt(entry.totalQuantity),
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
              ],
            ),
          ),
          const SizedBox(height: AppConstants.spacingMd),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Volunteer participation (${snapshot.period.label})',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: AppConstants.spacingSm),
                if (snapshot.volunteerParticipation.isEmpty)
                  Text(
                    'No volunteers registered yet.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  )
                else
                  for (final entry in snapshot.volunteerParticipation) ...[
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        child: Text(
                          entry.volunteerName.isEmpty
                              ? 'V'
                              : entry.volunteerName[0].toUpperCase(),
                        ),
                      ),
                      title: Text(entry.volunteerName),
                      subtitle: Text(
                        '${entry.pendingDuties} pending · '
                        '${entry.missedDuties} missed',
                      ),
                      trailing: Text(
                        '${entry.completedDuties} done',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricEntry {
  const _MetricEntry({
    required this.label,
    required this.value,
    required this.detail,
    required this.icon,
  });

  final String label;
  final String value;
  final String detail;
  final IconData icon;
}

class _MetricGrid extends StatelessWidget {
  const _MetricGrid({required this.items});

  final List<_MetricEntry> items;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 900
            ? 4
            : constraints.maxWidth >= 600
            ? 3
            : 2;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: AppConstants.spacingSm,
            mainAxisSpacing: AppConstants.spacingSm,
            mainAxisExtent: 112,
          ),
          itemBuilder: (context, index) {
            final item = items[index];
            final theme = Theme.of(context);
            final colors = theme.colorScheme;
            return AppCard(
              padding: const EdgeInsets.all(AppConstants.spacingSm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Icon(
                        item.icon,
                        size: AppConstants.iconSizeSm,
                        color: colors.primary,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppConstants.spacingXs),
                  Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium,
                  ),
                  const Spacer(),
                  Text(
                    item.detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

String _fmt(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toStringAsFixed(1);
