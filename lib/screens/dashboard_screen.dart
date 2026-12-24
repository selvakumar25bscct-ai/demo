import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:material_ui/material_ui.dart';
import 'package:strayspark/constants/app_constants.dart';
import 'package:strayspark/dev/dashboard_preview_data.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/providers/auth_provider.dart';
import 'package:strayspark/providers/feeding_point_provider.dart';
import 'package:strayspark/providers/profile_provider.dart';
import 'package:strayspark/routes/app_routes.dart';
import 'package:strayspark/screens/feeding_point_approval_screen.dart';
import 'package:strayspark/screens/feeding_point_screen.dart';
import 'package:strayspark/screens/profile_screen.dart';
import 'package:strayspark/widgets/app_card.dart';
import 'package:strayspark/widgets/app_empty_state.dart';
import 'package:strayspark/widgets/app_scaffold.dart';
import 'package:strayspark/widgets/dashboard_bar_chart.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.role,
    required this.authProvider,
    required this.feedingPointProvider,
    required this.profileProvider,
  });

  final DashboardRole role;
  final AuthProvider authProvider;
  final FeedingPointProvider feedingPointProvider;
  final ProfileProvider profileProvider;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _selectedIndex = 0;
  bool _isSigningOut = false;

  List<_DashboardDestination> get _destinations =>
      _destinationsFor(widget.role);

  @override
  void initState() {
    super.initState();
    widget.authProvider.addListener(_handleSessionChange);
  }

  @override
  void dispose() {
    widget.authProvider.removeListener(_handleSessionChange);
    super.dispose();
  }

  void _handleSessionChange() {
    if (!mounted || _isSigningOut || widget.authProvider.isAuthenticated) {
      return;
    }
    Navigator.of(context)
        .pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  }

  Future<void> _signOut() async {
    _isSigningOut = true;
    final messenger = ScaffoldMessenger.of(context);
    final logout = widget.authProvider.logout();
    Navigator.of(context)
        .pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
    final result = await logout;
    final error = result.errorOrNull;
    if (error != null) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final destinations = _destinations;

    return AppScaffold(
      title: widget.role.label,
      actions: [
        IconButton(
          tooltip: 'Feeding points',
          onPressed: () {
            Navigator.of(context).pushNamed(AppRoutes.feedingPoints);
          },
          icon: const Icon(Icons.add_location_alt_outlined),
        ),
        IconButton(
          tooltip: 'Sign out',
          onPressed: _signOut,
          icon: const Icon(Icons.logout_rounded),
        ),
      ],
      body: _DashboardTab(
        role: widget.role,
        authProvider: widget.authProvider,
        feedingPointProvider: widget.feedingPointProvider,
        profileProvider: widget.profileProvider,
        destination: destinations[_selectedIndex],
        preview: kDebugMode ? DashboardPreviewData.forRole(widget.role) : null,
        onLogout: _signOut,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
        },
        destinations: [
          for (final destination in destinations)
            NavigationDestination(
              icon: Icon(destination.icon),
              selectedIcon: Icon(destination.selectedIcon),
              label: destination.label,
            ),
        ],
      ),
    );
  }
}

class _DashboardTab extends StatelessWidget {
  const _DashboardTab({
    required this.role,
    required this.authProvider,
    required this.feedingPointProvider,
    required this.profileProvider,
    required this.destination,
    required this.preview,
    required this.onLogout,
  });

  final DashboardRole role;
  final AuthProvider authProvider;
  final FeedingPointProvider feedingPointProvider;
  final ProfileProvider profileProvider;
  final _DashboardDestination destination;
  final DashboardPreviewData? preview;
  final Future<void> Function() onLogout;

  bool get _isOverview => destination.label == 'Dashboard';
  bool get _isProfile => destination.label == 'Profile';
  bool get _isFeedingPoints =>
      destination.label == 'Feeding points' || destination.label == 'Nearby';

  @override
  Widget build(BuildContext context) {
    if (_isFeedingPoints) {
      if (role == DashboardRole.administrator) {
        return FeedingPointApprovalScreen(
          authProvider: authProvider,
          feedingPointProvider: feedingPointProvider,
          showScaffold: false,
        );
      }
      return FeedingPointScreen(
        authProvider: authProvider,
        feedingPointProvider: feedingPointProvider,
        showScaffold: false,
      );
    }
    if (_isProfile) {
      return ProfileScreen(
        authProvider: authProvider,
        profileProvider: profileProvider,
        onLogout: onLogout,
      );
    }

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (preview != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppConstants.spacingMd,
                vertical: AppConstants.spacingSm,
              ),
              decoration: BoxDecoration(
                color: colorScheme.secondaryContainer,
                borderRadius: BorderRadius.circular(AppConstants.radiusMd),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.science_outlined,
                    size: AppConstants.iconSizeSm,
                    color: colorScheme.onSecondaryContainer,
                  ),
                  const SizedBox(width: AppConstants.spacingSm),
                  Expanded(
                    child: Text(
                      'UI preview · sample data · not live',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colorScheme.onSecondaryContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppConstants.spacingLg),
          ],
          Text(
            destination.title,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppConstants.spacingSm),
          Text(
            destination.description,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppConstants.spacingLg),
          if (_isOverview) _buildOverview(context) else _buildSection(context),
        ],
      ),
    );
  }

  Widget _buildOverview(BuildContext context) {
    final data = preview;
    if (data == null) {
      return const AppEmptyState(
        title: 'Dashboard data is not connected',
        description:
            'Live metrics and activity will appear here when StraySpark '
            'services are connected.',
        icon: Icons.insights_rounded,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _DashboardMetricGrid(metrics: data.metrics),
        const SizedBox(height: AppConstants.spacingLg),
        DashboardBarChart(
          title: data.chartTitle,
          values: data.chartValues,
          labels: data.chartLabels,
        ),
        const SizedBox(height: AppConstants.spacingLg),
        _ActivityList(activities: data.activities),
      ],
    );
  }

  Widget _buildSection(BuildContext context) {
    final data = preview;
    if (data == null) {
      return const AppEmptyState(
        title: 'Dashboard data is not connected',
        description:
            'Live updates for this area will appear when StraySpark services '
            'are connected.',
        icon: Icons.pets_rounded,
      );
    }

    final section = data.sectionFor(destination.label);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final entry in section.entries) ...[
          _PreviewEntryCard(entry: entry),
          const SizedBox(height: AppConstants.spacingMd),
        ],
      ],
    );
  }
}

class _DashboardMetricGrid extends StatelessWidget {
  const _DashboardMetricGrid({required this.metrics});

  final List<DashboardPreviewMetric> metrics;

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
          itemCount: metrics.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: AppConstants.spacingSm,
            mainAxisSpacing: AppConstants.spacingSm,
            mainAxisExtent: 118,
          ),
          itemBuilder: (context, index) =>
              _DashboardMetricCard(metric: metrics[index]),
        );
      },
    );
  }
}

class _DashboardMetricCard extends StatelessWidget {
  const _DashboardMetricCard({required this.metric});

  final DashboardPreviewMetric metric;

  IconData get _icon {
    final label = metric.label.toLowerCase();
    if (label.contains('volunteer')) return Icons.groups_rounded;
    if (label.contains('feeding point') || label.contains('location')) {
      return Icons.location_on_rounded;
    }
    if (label.contains('duty') || label.contains('task')) {
      return Icons.task_alt_rounded;
    }
    if (label.contains('supply')) return Icons.inventory_2_rounded;
    if (label.contains('assignment')) return Icons.assignment_turned_in_rounded;
    if (label.contains('activity')) return Icons.favorite_rounded;
    return Icons.insights_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return AppCard(
      padding: const EdgeInsets.all(AppConstants.spacingSm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  metric.value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Icon(
                _icon,
                size: AppConstants.iconSizeSm,
                color: colorScheme.primary,
              ),
            ],
          ),
          const SizedBox(height: AppConstants.spacingXs),
          Expanded(
            child: Align(
              alignment: Alignment.topLeft,
              child: Text(
                metric.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium,
              ),
            ),
          ),
          if (metric.detail case final detail?) ...[
            const SizedBox(height: AppConstants.spacingXs),
            Text(
              detail,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ActivityList extends StatelessWidget {
  const _ActivityList({required this.activities});

  final List<DashboardPreviewActivity> activities;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Recent activity', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppConstants.spacingSm),
          for (var index = 0; index < activities.length; index++) ...[
            _ActivityRow(activity: activities[index]),
            if (index < activities.length - 1) const Divider(height: 1),
          ],
        ],
      ),
    );
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({required this.activity});

  final DashboardPreviewActivity activity;

  IconData get _icon => switch (activity.type) {
    DashboardPreviewActivityType.completed => Icons.check_circle_rounded,
    DashboardPreviewActivityType.scheduled => Icons.schedule_rounded,
    DashboardPreviewActivityType.request => Icons.inventory_rounded,
    DashboardPreviewActivityType.alert => Icons.warning_amber_rounded,
    DashboardPreviewActivityType.location => Icons.add_location_alt_rounded,
    DashboardPreviewActivityType.community => Icons.people_alt_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppConstants.spacingMd),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: AppConstants.spacingMd,
            backgroundColor: colorScheme.primaryContainer,
            child: Icon(
              _icon,
              size: AppConstants.iconSizeSm,
              color: colorScheme.primary,
            ),
          ),
          const SizedBox(width: AppConstants.spacingMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(activity.title, style: theme.textTheme.titleSmall),
                const SizedBox(height: AppConstants.spacingXs),
                Text(
                  activity.subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppConstants.spacingXs),
                Text(
                  activity.timeLabel,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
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

class _PreviewEntryCard extends StatelessWidget {
  const _PreviewEntryCard({required this.entry});

  final DashboardPreviewEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return AppCard(
      child: Row(
        children: [
          Icon(
            Icons.pets_rounded,
            color: colorScheme.primary,
            size: AppConstants.iconSizeMd,
          ),
          const SizedBox(width: AppConstants.spacingMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(entry.title, style: theme.textTheme.titleSmall),
                const SizedBox(height: AppConstants.spacingXs),
                Text(
                  entry.subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppConstants.spacingSm),
          Text(
            entry.status,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

List<_DashboardDestination> _destinationsFor(DashboardRole role) =>
    switch (role) {
      DashboardRole.administrator => const [
        _DashboardDestination(
          label: 'Dashboard',
          icon: Icons.dashboard_outlined,
          selectedIcon: Icons.dashboard_rounded,
          title: 'Administrator overview',
          description:
              'Coordinate the tools used to support community animal care.',
        ),
        _DashboardDestination(
          label: 'Feeding points',
          icon: Icons.location_on_outlined,
          selectedIcon: Icons.location_on_rounded,
          title: 'Feeding points',
          description: 'Review and coordinate community feeding locations.',
        ),
        _DashboardDestination(
          label: 'Volunteers',
          icon: Icons.groups_outlined,
          selectedIcon: Icons.groups_rounded,
          title: 'Volunteer coordination',
          description: 'Organize volunteer participation and community care.',
        ),
        _DashboardDestination(
          label: 'Supplies',
          icon: Icons.inventory_2_outlined,
          selectedIcon: Icons.inventory_2_rounded,
          title: 'Shared supplies',
          description: 'Keep community food and supplies organized.',
        ),
        _DashboardDestination(
          label: 'Profile',
          icon: Icons.person_outline_rounded,
          selectedIcon: Icons.person_rounded,
          title: 'Your profile',
          description: 'Manage your personal information and account.',
        ),
      ],
      DashboardRole.volunteer => const [
        _DashboardDestination(
          label: 'Dashboard',
          icon: Icons.dashboard_outlined,
          selectedIcon: Icons.dashboard_rounded,
          title: 'Volunteer overview',
          description:
              'Find the next way to care for animals in your community.',
        ),
        _DashboardDestination(
          label: 'Schedule',
          icon: Icons.calendar_month_outlined,
          selectedIcon: Icons.calendar_month_rounded,
          title: 'Volunteer schedule',
          description: 'Plan feeding visits around your availability.',
        ),
        _DashboardDestination(
          label: 'Activities',
          icon: Icons.volunteer_activism_outlined,
          selectedIcon: Icons.volunteer_activism_rounded,
          title: 'Your activities',
          description: 'Keep track of your community care activities.',
        ),
        _DashboardDestination(
          label: 'Supplies',
          icon: Icons.inventory_2_outlined,
          selectedIcon: Icons.inventory_2_rounded,
          title: 'Food and supplies',
          description: 'Check the supplies available for feeding visits.',
        ),
        _DashboardDestination(
          label: 'Profile',
          icon: Icons.person_outline_rounded,
          selectedIcon: Icons.person_rounded,
          title: 'Your profile',
          description: 'Manage your personal information and account.',
        ),
      ],
      DashboardRole.communityMember => const [
        _DashboardDestination(
          label: 'Dashboard',
          icon: Icons.dashboard_outlined,
          selectedIcon: Icons.dashboard_rounded,
          title: 'Community overview',
          description: 'Discover ways to support animal care close to home.',
        ),
        _DashboardDestination(
          label: 'Nearby',
          icon: Icons.map_outlined,
          selectedIcon: Icons.map_rounded,
          title: 'Nearby care',
          description: 'Explore community feeding points and activities.',
        ),
        _DashboardDestination(
          label: 'Activities',
          icon: Icons.favorite_border_rounded,
          selectedIcon: Icons.favorite_rounded,
          title: 'Community activities',
          description: 'See ways neighbors are caring together.',
        ),
        _DashboardDestination(
          label: 'Supplies',
          icon: Icons.inventory_2_outlined,
          selectedIcon: Icons.inventory_2_rounded,
          title: 'Shared supplies',
          description: 'Learn about food and supplies for local care.',
        ),
        _DashboardDestination(
          label: 'Profile',
          icon: Icons.person_outline_rounded,
          selectedIcon: Icons.person_rounded,
          title: 'Your profile',
          description: 'Manage your personal information and account.',
        ),
      ],
    };

class _DashboardDestination {
  const _DashboardDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.title,
    required this.description,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String title;
  final String description;
}
