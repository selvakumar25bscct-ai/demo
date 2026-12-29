import 'package:strayspark/core/errors/app_exception.dart';
import 'package:strayspark/core/result/result.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/feeding_completion_model.dart';
import 'package:strayspark/models/volunteer_management_model.dart';
import 'package:strayspark/services/volunteer_management_service.dart';

final class VolunteerManagementRepository {
  const VolunteerManagementRepository({required this.service});

  final VolunteerManagementService service;

  Future<Result<List<VolunteerProfileSummary>>> getAllVolunteers(
    AuthUser admin,
  ) => _run(() => service.getAllVolunteers(admin));

  Future<Result<VolunteerProfileSummary>> setVolunteerStatus({
    required AuthUser admin,
    required String volunteerId,
    required bool active,
  }) => _run(
    () => service.setVolunteerStatus(
      admin: admin,
      volunteerId: volunteerId,
      active: active,
    ),
  );

  Future<Result<List<VolunteerTaskView>>> getAllAssignments(AuthUser admin) =>
      _run(() => service.getAllAssignments(admin));

  Future<Result<List<VolunteerTaskView>>> getMyAssignments(
    AuthUser volunteer,
  ) => _run(() => service.getMyAssignments(volunteer));

  Future<Result<List<VolunteerTaskView>>> getAvailableDuties(
    AuthUser volunteer,
  ) => _run(() => service.getAvailableDuties(volunteer));

  Future<Result<VolunteerTaskView>> acceptAvailableDuty({
    required AuthUser volunteer,
    required String scheduleId,
  }) => _run(
    () => service.acceptAvailableDuty(
      volunteer: volunteer,
      scheduleId: scheduleId,
    ),
  );

  Future<Result<VolunteerTaskView>> assignVolunteer({
    required AuthUser admin,
    required String scheduleId,
    required String volunteerId,
  }) => _run(
    () => service.assignVolunteer(
      admin: admin,
      scheduleId: scheduleId,
      volunteerId: volunteerId,
    ),
  );

  Future<Result<VolunteerTaskView>> cancelAssignment({
    required AuthUser requester,
    required String assignmentId,
  }) => _run(
    () => service.cancelAssignment(
      requester: requester,
      assignmentId: assignmentId,
    ),
  );

  Future<Result<VolunteerTaskView>> updateAssignmentStatus({
    required AuthUser volunteer,
    required String assignmentId,
    required String status,
  }) => _run(
    () => service.updateAssignmentStatus(
      volunteer: volunteer,
      assignmentId: assignmentId,
      status: status,
    ),
  );

  Future<Result<VolunteerTaskView>> startFeedingActivity({
    required AuthUser volunteer,
    required String assignmentId,
  }) => _run(
    () => service.startFeedingActivity(
      volunteer: volunteer,
      assignmentId: assignmentId,
    ),
  );

  Future<Result<FeedingCompletionView>> completeFeedingActivity({
    required AuthUser volunteer,
    required String assignmentId,
    required String notes,
    required List<FeedingCompletionPhoto> photos,
  }) => _run(
    () => service.completeFeedingActivity(
      volunteer: volunteer,
      assignmentId: assignmentId,
      notes: notes,
      photos: photos,
    ),
  );

  Future<Result<List<FeedingCompletionView>>> getCompletionHistory(
    AuthUser requester,
  ) => _run(() => service.getCompletionHistory(requester));

  Future<Result<List<FeedingCompletionPhoto>>> getCompletionPhotos({
    required AuthUser requester,
    required String reportId,
  }) => _run(
    () => service.getCompletionPhotos(requester: requester, reportId: reportId),
  );

  Future<Result<FeedingCompletionView>> reviewFeedingReport({
    required AuthUser admin,
    required String reportId,
    required String verificationStatus,
    String? note,
  }) => _run(
    () => service.reviewFeedingReport(
      admin: admin,
      reportId: reportId,
      verificationStatus: verificationStatus,
      note: note,
    ),
  );

  Future<Result<FeedingDashboardStatistics>> getDashboardStatistics(
    AuthUser requester,
  ) => _run(() => service.getDashboardStatistics(requester));

  Future<Result<VolunteerProfileSummary?>> getVolunteerProfile(
    AuthUser admin,
    String volunteerId,
  ) => _run(() => service.getVolunteerProfile(admin, volunteerId));

  Future<Result<List<VolunteerActivityView>>> getVolunteerActivity({
    required AuthUser requester,
    required String volunteerId,
  }) => _run(
    () => service.getVolunteerActivity(
      requester: requester,
      volunteerId: volunteerId,
    ),
  );

  Future<Result<T>> _run<T>(Future<T> Function() operation) async {
    try {
      return Success(await operation());
    } on AppException catch (error) {
      return Failure(error);
    } on Exception catch (error, stackTrace) {
      return Failure(
        StorageException(
          'Unable to complete the volunteer management operation.',
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }
}
