enum AnalyticsPeriod {
  weekly('Weekly'),
  monthly('Monthly');

  const AnalyticsPeriod(this.label);

  final String label;
}

final class ActivityBucket {
  const ActivityBucket({
    required this.label,
    required this.count,
  });

  final String label;
  final int count;
}

final class CategoryStockSummary {
  const CategoryStockSummary({
    required this.category,
    required this.label,
    required this.itemCount,
    required this.lowStockCount,
    required this.totalQuantity,
  });

  final String category;
  final String label;
  final int itemCount;
  final int lowStockCount;
  final double totalQuantity;
}

final class VolunteerParticipationEntry {
  const VolunteerParticipationEntry({
    required this.volunteerId,
    required this.volunteerName,
    required this.completedDuties,
    required this.pendingDuties,
    required this.missedDuties,
  });

  final String volunteerId;
  final String volunteerName;
  final int completedDuties;
  final int pendingDuties;
  final int missedDuties;
}

final class AdminAnalyticsSnapshot {
  const AdminAnalyticsSnapshot({
    required this.period,
    required this.totalVolunteers,
    required this.activeVolunteers,
    required this.totalApprovedFeedingPoints,
    required this.pendingFeedingPoints,
    required this.rejectedFeedingPoints,
    required this.coveredFeedingPoints,
    required this.completedFeedingDuties,
    required this.pendingFeedingDuties,
    required this.missedFeedingDuties,
    required this.totalSupplyRequests,
    required this.totalSupplyQuantityRequested,
    required this.pendingSupplyRequests,
    required this.approvedSupplyRequests,
    required this.assignedSupplyRequests,
    required this.deliveredSupplyRequests,
    required this.rejectedSupplyRequests,
    required this.totalInventoryItems,
    required this.lowStockItems,
    required this.expiredInventoryItems,
    required this.categoryStock,
    required this.volunteerParticipation,
    required this.weeklyActivity,
    required this.monthlyActivity,
    required this.supplyActivity,
    required this.generatedAt,
  });

  final AnalyticsPeriod period;
  final int totalVolunteers;
  final int activeVolunteers;
  final int totalApprovedFeedingPoints;
  final int pendingFeedingPoints;
  final int rejectedFeedingPoints;
  final int coveredFeedingPoints;
  final int completedFeedingDuties;
  final int pendingFeedingDuties;
  final int missedFeedingDuties;
  final int totalSupplyRequests;
  final double totalSupplyQuantityRequested;
  final int pendingSupplyRequests;
  final int approvedSupplyRequests;
  final int assignedSupplyRequests;
  final int deliveredSupplyRequests;
  final int rejectedSupplyRequests;
  final int totalInventoryItems;
  final int lowStockItems;
  final int expiredInventoryItems;
  final List<CategoryStockSummary> categoryStock;
  final List<VolunteerParticipationEntry> volunteerParticipation;
  final List<ActivityBucket> weeklyActivity;
  final List<ActivityBucket> monthlyActivity;
  final List<ActivityBucket> supplyActivity;
  final DateTime generatedAt;

  /// Percentage (0..100) of approved feeding points with at least one
  /// completed feeding during the selected period.
  double get feedingLocationCoveragePercent => totalApprovedFeedingPoints == 0
      ? 0
      : (coveredFeedingPoints / totalApprovedFeedingPoints) * 100;

  List<ActivityBucket> get activeActivitySeries =>
      period == AnalyticsPeriod.weekly ? weeklyActivity : monthlyActivity;
}
