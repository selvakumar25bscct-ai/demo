import 'package:sqflite/sqflite.dart';
import 'package:strayspark/core/errors/app_exception.dart';
import 'package:strayspark/models/analytics_model.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/models/supply_inventory_model.dart';
import 'package:strayspark/services/database_service.dart';

final class AnalyticsService {
  const AnalyticsService({required this.databaseService});

  final DatabaseService databaseService;

  Future<AdminAnalyticsSnapshot> getAdminAnalytics({
    required AuthUser admin,
    AnalyticsPeriod period = AnalyticsPeriod.weekly,
    DateTime? referenceTimeUtc,
  }) async {
    if (admin.role != DashboardRole.administrator) {
      throw const AuthorizationException(
        'Analytics dashboard is restricted to administrators.',
      );
    }
    final database = await databaseService.database;
    final now = (referenceTimeUtc ?? DateTime.now()).toUtc();
    final periodStart = period == AnalyticsPeriod.weekly
        ? DateTime.utc(now.year, now.month, now.day).subtract(
            const Duration(days: 6),
          )
        : DateTime.utc(now.year, now.month, now.day).subtract(
            const Duration(days: 29),
          );
    final periodStartIso = periodStart.toIso8601String();
    final nowIso = now.toIso8601String();

    final totalVolunteers = await _count(
      database,
      "SELECT COUNT(*) AS count FROM users WHERE role = 'volunteer'",
    );
    final activeVolunteers = await _count(
      database,
      "SELECT COUNT(*) AS count FROM users "
      "WHERE role = 'volunteer' AND status = 'active'",
    );

    final totalApprovedPoints = await _count(
      database,
      "SELECT COUNT(*) AS count FROM feeding_points "
      "WHERE registration_status = 'approved'",
    );
    final pendingPoints = await _count(
      database,
      "SELECT COUNT(*) AS count FROM feeding_points "
      "WHERE registration_status = 'pending'",
    );
    final rejectedPoints = await _count(
      database,
      "SELECT COUNT(*) AS count FROM feeding_points "
      "WHERE registration_status = 'rejected'",
    );

    final coveredPoints = await _count(
      database,
      '''
      SELECT COUNT(DISTINCT schedules.feeding_point_id) AS count
      FROM feeding_reports AS reports
      JOIN volunteer_assignments AS assignments
        ON assignments.id = reports.assignment_id
      JOIN feeding_schedules AS schedules
        ON schedules.id = assignments.schedule_id
      JOIN feeding_points AS points
        ON points.id = schedules.feeding_point_id
      WHERE points.registration_status = 'approved'
        AND reports.outcome = 'completed'
        AND COALESCE(reports.completed_at, reports.reported_at) >= ?
      ''',
      [periodStartIso],
    );

    final completedDuties = await _count(
      database,
      '''
      SELECT COUNT(*) AS count
      FROM volunteer_assignments AS assignments
      LEFT JOIN feeding_reports AS reports
        ON reports.assignment_id = assignments.id
      WHERE (assignments.task_status = 'completed'
             OR assignments.status = 'completed'
             OR reports.outcome = 'completed')
        AND COALESCE(reports.completed_at, reports.reported_at, assignments.updated_at) >= ?
      ''',
      [periodStartIso],
    );
    final pendingDuties = await _count(
      database,
      '''
      SELECT COUNT(*) AS count
      FROM volunteer_assignments AS assignments
      JOIN feeding_schedules AS schedules
        ON schedules.id = assignments.schedule_id
      WHERE assignments.task_status IN ('assigned', 'accepted', 'in_progress')
        AND schedules.status IN ('scheduled', 'in_progress')
        AND schedules.scheduled_end >= ?
      ''',
      [nowIso],
    );
    final missedDuties = await _count(
      database,
      '''
      SELECT COUNT(*) AS count
      FROM volunteer_assignments AS assignments
      JOIN feeding_schedules AS schedules
        ON schedules.id = assignments.schedule_id
      WHERE (
        assignments.task_status = 'missed'
        OR (
          schedules.status = 'scheduled'
          AND assignments.task_status IN ('assigned', 'accepted')
          AND schedules.scheduled_end < ?
        )
      )
        AND schedules.scheduled_start >= ?
      ''',
      [nowIso, periodStartIso],
    );

    final supplyTotalsRows = await database.rawQuery(
      '''
      SELECT
        COUNT(*) AS total_count,
        COALESCE(SUM(quantity), 0) AS total_quantity,
        SUM(CASE WHEN status = 'pending' THEN 1 ELSE 0 END) AS pending_count,
        SUM(CASE WHEN status = 'approved' THEN 1 ELSE 0 END) AS approved_count,
        SUM(CASE WHEN status = 'assigned' THEN 1 ELSE 0 END) AS assigned_count,
        SUM(CASE WHEN status = 'delivered' THEN 1 ELSE 0 END) AS delivered_count,
        SUM(CASE WHEN status = 'rejected' THEN 1 ELSE 0 END) AS rejected_count
      FROM supply_requests
      WHERE requested_at >= ?
      ''',
      [periodStartIso],
    );
    final supplyRow = supplyTotalsRows.single;

    final totalInventoryItems = await _count(
      database,
      'SELECT COUNT(*) AS count FROM supply_inventory',
    );
    final lowStockItems = await _count(
      database,
      'SELECT COUNT(*) AS count FROM supply_inventory '
      'WHERE quantity <= low_stock_threshold',
    );
    final todayStr =
        '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    final expiredInventoryItems = await _count(
      database,
      'SELECT COUNT(*) AS count FROM supply_inventory '
      'WHERE expires_on IS NOT NULL AND date(expires_on) < date(?)',
      [todayStr],
    );

    final categoryRows = await database.rawQuery('''
      SELECT
        category,
        COUNT(*) AS item_count,
        SUM(CASE WHEN quantity <= low_stock_threshold THEN 1 ELSE 0 END) AS low_count,
        COALESCE(SUM(quantity), 0) AS total_quantity
      FROM supply_inventory
      GROUP BY category
      ORDER BY category ASC
    ''');
    final categoryStock = categoryRows
        .map((row) {
          final key = row['category']! as String;
          return CategoryStockSummary(
            category: key,
            label: SupplyInventoryModel.categories[key] ?? 'Other',
            itemCount: (row['item_count'] as int?) ?? 0,
            lowStockCount: (row['low_count'] as int?) ?? 0,
            totalQuantity: (row['total_quantity'] as num?)?.toDouble() ?? 0,
          );
        })
        .toList(growable: false);

    final participationRows = await database.rawQuery(
      '''
      SELECT
        users.id AS volunteer_id,
        users.full_name AS volunteer_name,
        SUM(CASE WHEN assignments.task_status = 'completed'
                   OR assignments.status = 'completed' THEN 1 ELSE 0 END) AS completed_count,
        SUM(CASE WHEN assignments.task_status IN ('assigned', 'accepted', 'in_progress')
                   AND schedules.status IN ('scheduled', 'in_progress')
                   AND schedules.scheduled_end >= ? THEN 1 ELSE 0 END) AS pending_count,
        SUM(CASE WHEN assignments.task_status = 'missed'
                   OR (schedules.status = 'scheduled'
                       AND assignments.task_status IN ('assigned', 'accepted')
                       AND schedules.scheduled_end < ?) THEN 1 ELSE 0 END) AS missed_count
      FROM users
      LEFT JOIN volunteer_assignments AS assignments
        ON assignments.volunteer_user_id = users.id
      LEFT JOIN feeding_schedules AS schedules
        ON schedules.id = assignments.schedule_id
       AND schedules.scheduled_start >= ?
      WHERE users.role = 'volunteer'
      GROUP BY users.id, users.full_name
      ORDER BY completed_count DESC, users.full_name COLLATE NOCASE ASC
      LIMIT 10
      ''',
      [nowIso, nowIso, periodStartIso],
    );
    final volunteerParticipation = participationRows
        .map(
          (row) => VolunteerParticipationEntry(
            volunteerId: row['volunteer_id'].toString(),
            volunteerName: row['volunteer_name']! as String,
            completedDuties: (row['completed_count'] as int?) ?? 0,
            pendingDuties: (row['pending_count'] as int?) ?? 0,
            missedDuties: (row['missed_count'] as int?) ?? 0,
          ),
        )
        .toList(growable: false);

    final weeklyActivity = await _buildWeeklyActivity(database, now);
    final monthlyActivity = await _buildMonthlyActivity(database, now);
    final supplyActivity = await _buildSupplyBuckets(database, now, period);

    return AdminAnalyticsSnapshot(
      period: period,
      totalVolunteers: totalVolunteers,
      activeVolunteers: activeVolunteers,
      totalApprovedFeedingPoints: totalApprovedPoints,
      pendingFeedingPoints: pendingPoints,
      rejectedFeedingPoints: rejectedPoints,
      coveredFeedingPoints: coveredPoints,
      completedFeedingDuties: completedDuties,
      pendingFeedingDuties: pendingDuties,
      missedFeedingDuties: missedDuties,
      totalSupplyRequests: (supplyRow['total_count'] as int?) ?? 0,
      totalSupplyQuantityRequested:
          (supplyRow['total_quantity'] as num?)?.toDouble() ?? 0,
      pendingSupplyRequests: (supplyRow['pending_count'] as int?) ?? 0,
      approvedSupplyRequests: (supplyRow['approved_count'] as int?) ?? 0,
      assignedSupplyRequests: (supplyRow['assigned_count'] as int?) ?? 0,
      deliveredSupplyRequests: (supplyRow['delivered_count'] as int?) ?? 0,
      rejectedSupplyRequests: (supplyRow['rejected_count'] as int?) ?? 0,
      totalInventoryItems: totalInventoryItems,
      lowStockItems: lowStockItems,
      expiredInventoryItems: expiredInventoryItems,
      categoryStock: categoryStock,
      volunteerParticipation: volunteerParticipation,
      weeklyActivity: weeklyActivity,
      monthlyActivity: monthlyActivity,
      supplyActivity: supplyActivity,
      generatedAt: now,
    );
  }

  Future<List<ActivityBucket>> _buildWeeklyActivity(
    Database database,
    DateTime nowUtc,
  ) async {
    const weekdayLabels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final today = DateTime.utc(nowUtc.year, nowUtc.month, nowUtc.day);
    final start = today.subtract(const Duration(days: 6));
    final rows = await database.rawQuery(
      '''
      SELECT substr(COALESCE(completed_at, reported_at), 1, 10) AS day_key,
             COUNT(*) AS count
      FROM feeding_reports
      WHERE COALESCE(completed_at, reported_at) >= ?
      GROUP BY day_key
      ''',
      [start.toIso8601String()],
    );
    final byDay = <String, int>{
      for (final row in rows)
        row['day_key']! as String: (row['count'] as int?) ?? 0,
    };
    return List.generate(7, (index) {
      final date = start.add(Duration(days: index));
      final key =
          '${date.year.toString().padLeft(4, '0')}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}';
      return ActivityBucket(
        label: weekdayLabels[date.weekday - 1],
        count: byDay[key] ?? 0,
      );
    }, growable: false);
  }

  Future<List<ActivityBucket>> _buildMonthlyActivity(
    Database database,
    DateTime nowUtc,
  ) async {
    final today = DateTime.utc(nowUtc.year, nowUtc.month, nowUtc.day);
    final start = today.subtract(const Duration(days: 27));
    final rows = await database.rawQuery(
      '''
      SELECT COALESCE(completed_at, reported_at) AS ts
      FROM feeding_reports
      WHERE COALESCE(completed_at, reported_at) >= ?
      ''',
      [start.toIso8601String()],
    );
    final counts = List<int>.filled(4, 0);
    for (final row in rows) {
      final ts = DateTime.tryParse(row['ts']! as String);
      if (ts == null) continue;
      final diffDays = ts.toUtc().difference(start).inDays;
      if (diffDays < 0) continue;
      final bucket = (diffDays ~/ 7).clamp(0, 3);
      counts[bucket]++;
    }
    return [
      for (var i = 0; i < 4; i++)
        ActivityBucket(label: 'Wk ${i + 1}', count: counts[i]),
    ];
  }

  Future<List<ActivityBucket>> _buildSupplyBuckets(
    Database database,
    DateTime nowUtc,
    AnalyticsPeriod period,
  ) async {
    final start = DateTime.utc(nowUtc.year, nowUtc.month, nowUtc.day).subtract(
      Duration(days: period == AnalyticsPeriod.weekly ? 6 : 29),
    );
    final rows = await database.rawQuery(
      '''
      SELECT status, COUNT(*) AS count
      FROM supply_requests
      WHERE requested_at >= ?
      GROUP BY status
      ''',
      [start.toIso8601String()],
    );
    final byStatus = <String, int>{
      for (final row in rows)
        row['status']! as String: (row['count'] as int?) ?? 0,
    };
    return [
      ActivityBucket(label: 'Pend', count: byStatus['pending'] ?? 0),
      ActivityBucket(label: 'Appr', count: byStatus['approved'] ?? 0),
      ActivityBucket(label: 'Asgn', count: byStatus['assigned'] ?? 0),
      ActivityBucket(label: 'Delv', count: byStatus['delivered'] ?? 0),
      ActivityBucket(label: 'Rej', count: byStatus['rejected'] ?? 0),
    ];
  }

  Future<int> _count(
    Database database,
    String sql, [
    List<Object?> arguments = const [],
  ]) async {
    final rows = await database.rawQuery(sql, arguments);
    return (rows.single['count'] as int?) ?? 0;
  }
}
