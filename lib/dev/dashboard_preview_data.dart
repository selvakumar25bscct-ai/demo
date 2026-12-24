import 'package:strayspark/models/dashboard_role.dart';

/// Temporary presentation fixtures for the role dashboards.
///
/// Keep preview-only values here. Replace this adapter with repository-backed
/// state before connecting any dashboard to production data.
final class DashboardPreviewData {
  const DashboardPreviewData({
    required this.metrics,
    required this.chartTitle,
    required this.chartValues,
    required this.chartLabels,
    required this.activities,
    required this.sections,
  });

  static const DashboardPreviewData administrator = DashboardPreviewData(
    metrics: [
      DashboardPreviewMetric(label: 'Total volunteers', value: '128'),
      DashboardPreviewMetric(label: 'Feeding points', value: '24'),
      DashboardPreviewMetric(label: 'Completed duties', value: '86'),
      DashboardPreviewMetric(label: 'Pending duties', value: '12'),
      DashboardPreviewMetric(label: 'Supply requests', value: '5'),
    ],
    chartTitle: 'Duties completed this week',
    chartValues: [12, 16, 14, 22, 18, 26, 30],
    chartLabels: ['M', 'T', 'W', 'T', 'F', 'S', 'S'],
    activities: [
      DashboardPreviewActivity(
        title: 'Feeding duty completed',
        subtitle: 'Maple Street feeding point',
        timeLabel: 'Today · 9:20 AM',
        type: DashboardPreviewActivityType.completed,
      ),
      DashboardPreviewActivity(
        title: 'Supply request received',
        subtitle: 'Riverside Park feeding point',
        timeLabel: 'Today · 8:45 AM',
        type: DashboardPreviewActivityType.request,
      ),
      DashboardPreviewActivity(
        title: 'Volunteer duty scheduled',
        subtitle: 'North Garden feeding point',
        timeLabel: 'Yesterday',
        type: DashboardPreviewActivityType.scheduled,
      ),
    ],
    sections: [
      DashboardPreviewSection(
        navigationLabel: 'Feeding points',
        entries: [
          DashboardPreviewEntry(
            title: 'Maple Street',
            subtitle: '3 volunteers · 2 duties today',
            status: 'Active',
          ),
          DashboardPreviewEntry(
            title: 'Riverside Park',
            subtitle: 'Supply check requested',
            status: 'Attention',
          ),
          DashboardPreviewEntry(
            title: 'North Garden',
            subtitle: 'Next duty at 5:30 PM',
            status: 'Active',
          ),
        ],
      ),
      DashboardPreviewSection(
        navigationLabel: 'Volunteers',
        entries: [
          DashboardPreviewEntry(
            title: 'Morning duty queue',
            subtitle: '4 feeding visits awaiting volunteers',
            status: 'Open',
          ),
          DashboardPreviewEntry(
            title: 'Evening duty queue',
            subtitle: '8 feeding visits awaiting volunteers',
            status: 'Open',
          ),
        ],
      ),
      DashboardPreviewSection(
        navigationLabel: 'Supplies',
        entries: [
          DashboardPreviewEntry(
            title: 'Dry food request',
            subtitle: 'Riverside Park · 2 bags',
            status: 'Open',
          ),
          DashboardPreviewEntry(
            title: 'Water bowls',
            subtitle: 'Maple Street · 3 needed',
            status: 'Review',
          ),
        ],
      ),
    ],
  );

  static const DashboardPreviewData volunteer = DashboardPreviewData(
    metrics: [
      DashboardPreviewMetric(label: 'My assignments', value: '3'),
      DashboardPreviewMetric(label: 'Upcoming feeding duties', value: '2'),
      DashboardPreviewMetric(label: 'Nearby feeding points', value: '6'),
      DashboardPreviewMetric(label: 'Completed tasks', value: '18'),
      DashboardPreviewMetric(label: 'Supply alerts', value: '2'),
    ],
    chartTitle: 'Your completed duties this week',
    chartValues: [1, 2, 1, 3, 2, 3, 4],
    chartLabels: ['M', 'T', 'W', 'T', 'F', 'S', 'S'],
    activities: [
      DashboardPreviewActivity(
        title: 'Upcoming feeding duty',
        subtitle: 'Maple Street feeding point',
        timeLabel: 'Today · 5:30 PM',
        type: DashboardPreviewActivityType.scheduled,
      ),
      DashboardPreviewActivity(
        title: 'Supply alert',
        subtitle: 'Dry food may need a refill',
        timeLabel: 'Today · 11:10 AM',
        type: DashboardPreviewActivityType.alert,
      ),
      DashboardPreviewActivity(
        title: 'Feeding task completed',
        subtitle: 'North Garden feeding point',
        timeLabel: 'Yesterday · 6:05 PM',
        type: DashboardPreviewActivityType.completed,
      ),
    ],
    sections: [
      DashboardPreviewSection(
        navigationLabel: 'Schedule',
        entries: [
          DashboardPreviewEntry(
            title: 'Maple Street morning round',
            subtitle: 'Today · 5:30 PM',
            status: 'Upcoming',
          ),
          DashboardPreviewEntry(
            title: 'North Garden feeding visit',
            subtitle: 'Tomorrow · 7:00 AM',
            status: 'Upcoming',
          ),
        ],
      ),
      DashboardPreviewSection(
        navigationLabel: 'Activities',
        entries: [
          DashboardPreviewEntry(
            title: 'Feeding visit',
            subtitle: 'North Garden · Yesterday',
            status: 'Completed',
          ),
          DashboardPreviewEntry(
            title: 'Water station check',
            subtitle: 'Maple Street · Monday',
            status: 'Completed',
          ),
        ],
      ),
      DashboardPreviewSection(
        navigationLabel: 'Supplies',
        entries: [
          DashboardPreviewEntry(
            title: 'Dry food',
            subtitle: 'Maple Street · Refill suggested',
            status: 'Alert',
          ),
          DashboardPreviewEntry(
            title: 'Water bowls',
            subtitle: 'North Garden · Available',
            status: 'Ready',
          ),
        ],
      ),
    ],
  );

  static const DashboardPreviewData communityMember = DashboardPreviewData(
    metrics: [
      DashboardPreviewMetric(label: 'Registered feeding points', value: '24'),
      DashboardPreviewMetric(label: 'Suggested locations', value: '4'),
      DashboardPreviewMetric(label: 'Locations needing attention', value: '3'),
      DashboardPreviewMetric(
        label: 'Community activity',
        value: '12',
        detail: 'updates this week',
      ),
    ],
    chartTitle: 'Community activities this week',
    chartValues: [12, 18, 14, 23, 21, 28, 30],
    chartLabels: ['M', 'T', 'W', 'T', 'F', 'S', 'S'],
    activities: [
      DashboardPreviewActivity(
        title: 'New feeding point suggested',
        subtitle: 'Willow Lane',
        timeLabel: 'Today · 10:15 AM',
        type: DashboardPreviewActivityType.location,
      ),
      DashboardPreviewActivity(
        title: 'Location needs attention',
        subtitle: 'Riverside Park · supply request',
        timeLabel: 'Today · 9:40 AM',
        type: DashboardPreviewActivityType.alert,
      ),
      DashboardPreviewActivity(
        title: 'Community feeding visit logged',
        subtitle: 'Maple Street',
        timeLabel: 'Yesterday',
        type: DashboardPreviewActivityType.community,
      ),
    ],
    sections: [
      DashboardPreviewSection(
        navigationLabel: 'Nearby',
        entries: [
          DashboardPreviewEntry(
            title: 'Willow Lane',
            subtitle: 'Suggested community feeding location',
            status: 'Suggested',
          ),
          DashboardPreviewEntry(
            title: 'Riverside Park',
            subtitle: 'Food supplies requested',
            status: 'Attention',
          ),
          DashboardPreviewEntry(
            title: 'Maple Street',
            subtitle: 'Community feeding point',
            status: 'Registered',
          ),
        ],
      ),
      DashboardPreviewSection(
        navigationLabel: 'Activities',
        entries: [
          DashboardPreviewEntry(
            title: 'Community feeding visit',
            subtitle: 'Maple Street · Today',
            status: 'Shared',
          ),
          DashboardPreviewEntry(
            title: 'Water station refreshed',
            subtitle: 'North Garden · Yesterday',
            status: 'Shared',
          ),
        ],
      ),
      DashboardPreviewSection(
        navigationLabel: 'Supplies',
        entries: [
          DashboardPreviewEntry(
            title: 'Dry food requested',
            subtitle: 'Riverside Park',
            status: 'Attention',
          ),
          DashboardPreviewEntry(
            title: 'Water bowls available',
            subtitle: 'Maple Street',
            status: 'Ready',
          ),
        ],
      ),
    ],
  );

  final List<DashboardPreviewMetric> metrics;
  final String chartTitle;
  final List<int> chartValues;
  final List<String> chartLabels;
  final List<DashboardPreviewActivity> activities;
  final List<DashboardPreviewSection> sections;

  factory DashboardPreviewData.forRole(DashboardRole role) => switch (role) {
    DashboardRole.administrator => administrator,
    DashboardRole.volunteer => volunteer,
    DashboardRole.communityMember => communityMember,
  };

  DashboardPreviewSection sectionFor(String navigationLabel) => sections
      .firstWhere((section) => section.navigationLabel == navigationLabel);
}

final class DashboardPreviewMetric {
  const DashboardPreviewMetric({
    required this.label,
    required this.value,
    this.detail,
  });

  final String label;
  final String value;
  final String? detail;
}

final class DashboardPreviewActivity {
  const DashboardPreviewActivity({
    required this.title,
    required this.subtitle,
    required this.timeLabel,
    required this.type,
  });

  final String title;
  final String subtitle;
  final String timeLabel;
  final DashboardPreviewActivityType type;
}

enum DashboardPreviewActivityType {
  completed,
  scheduled,
  request,
  alert,
  location,
  community,
}

final class DashboardPreviewSection {
  const DashboardPreviewSection({
    required this.navigationLabel,
    required this.entries,
  });

  final String navigationLabel;
  final List<DashboardPreviewEntry> entries;
}

final class DashboardPreviewEntry {
  const DashboardPreviewEntry({
    required this.title,
    required this.subtitle,
    required this.status,
  });

  final String title;
  final String subtitle;
  final String status;
}
