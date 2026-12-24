import 'package:strayspark/models/auth_session.dart';

final class ProfileOverview {
  const ProfileOverview({required this.user, this.volunteerActivity});

  final AuthUser user;
  final VolunteerActivitySummary? volunteerActivity;

  ProfileOverview withUser(AuthUser value) =>
      ProfileOverview(user: value, volunteerActivity: volunteerActivity);
}

final class VolunteerActivitySummary {
  const VolunteerActivitySummary({
    required this.isLinkedToLocalData,
    required this.totalAssignments,
    required this.completedDuties,
    required this.recentActivity,
  });

  final bool isLinkedToLocalData;
  final int totalAssignments;
  final int completedDuties;
  final List<VolunteerActivityEntry> recentActivity;
}

final class VolunteerActivityEntry {
  const VolunteerActivityEntry({
    required this.feedingPointName,
    required this.activityAt,
    required this.status,
    required this.isCompleted,
  });

  final String feedingPointName;
  final DateTime activityAt;
  final String status;
  final bool isCompleted;
}
