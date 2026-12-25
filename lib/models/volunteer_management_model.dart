final class VolunteerProfileSummary {
  const VolunteerProfileSummary({
    required this.id,
    required this.fullName,
    required this.email,
    required this.phoneNumber,
    required this.status,
  });

  final String id;
  final String fullName;
  final String email;
  final String phoneNumber;
  final String status;

  bool get isActive => status == 'active';
}

final class VolunteerTaskView {
  const VolunteerTaskView({
    required this.assignmentId,
    required this.volunteerUserId,
    required this.volunteerName,
    required this.scheduleId,
    required this.feedingPointName,
    required this.feedingPointAddress,
    required this.scheduledStart,
    required this.scheduledEnd,
    required this.assignmentStatus,
    required this.scheduleStatus,
    this.isAvailable = false,
    this.notes,
  });

  final String assignmentId;
  final String volunteerUserId;
  final String volunteerName;
  final String scheduleId;
  final String feedingPointName;
  final String feedingPointAddress;
  final DateTime scheduledStart;
  final DateTime scheduledEnd;
  final String assignmentStatus;
  final String scheduleStatus;
  final bool isAvailable;
  final String? notes;
}

final class VolunteerActivityView {
  const VolunteerActivityView({
    required this.title,
    required this.details,
    required this.occurredAt,
  });

  final String title;
  final String details;
  final DateTime occurredAt;
}
