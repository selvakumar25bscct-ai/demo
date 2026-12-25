import 'dart:typed_data';

final class FeedingCompletionPhoto {
  const FeedingCompletionPhoto({
    required this.fileName,
    required this.mimeType,
    required this.bytes,
  });

  final String fileName;
  final String mimeType;
  final Uint8List bytes;
}

final class FeedingCompletionView {
  const FeedingCompletionView({
    required this.reportId,
    required this.assignmentId,
    required this.feedingPointName,
    required this.startedAt,
    required this.completedAt,
    required this.notes,
    required this.photos,
    this.photoCount = 0,
    this.reportedByName = '',
    this.verificationStatus = 'pending',
    this.verificationNote,
    this.reviewedAt,
    this.reviewerName,
  });

  final String reportId;
  final String assignmentId;
  final String feedingPointName;
  final DateTime startedAt;
  final DateTime completedAt;
  final String? notes;
  final List<FeedingCompletionPhoto> photos;
  final int photoCount;
  final String reportedByName;
  final String verificationStatus;
  final String? verificationNote;
  final DateTime? reviewedAt;
  final String? reviewerName;
}

final class FeedingDashboardStatistics {
  const FeedingDashboardStatistics({
    required this.completedFeedings,
    required this.activeDuties,
    required this.activeFeedingPoints,
    required this.activeVolunteers,
  });

  final int completedFeedings;
  final int activeDuties;
  final int activeFeedingPoints;
  final int activeVolunteers;
}
