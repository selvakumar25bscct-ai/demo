import 'package:strayspark/core/result/result.dart';
import 'package:strayspark/core/errors/app_exception.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/feeding_completion_model.dart';
import 'package:strayspark/models/volunteer_management_model.dart';
import 'package:strayspark/providers/base_provider.dart';
import 'package:strayspark/repositories/volunteer_management_repository.dart';

final class VolunteerManagementProvider extends BaseProvider {
  VolunteerManagementProvider({required this.repository});

  final VolunteerManagementRepository repository;
  List<VolunteerProfileSummary> volunteers = const [];
  List<VolunteerTaskView> assignments = const [];
  List<VolunteerTaskView> availableDuties = const [];
  List<FeedingCompletionView> completionHistory = const [];
  AppException? completionHistoryError;
  FeedingDashboardStatistics? dashboardStatistics;
  AppException? dashboardStatisticsError;
  bool isLoadingDashboardStatistics = false;

  Future<Result<List<VolunteerProfileSummary>>> loadAllVolunteers(
    AuthUser admin,
  ) async {
    final result = await runGuarded(() => repository.getAllVolunteers(admin));
    if (result case Success<List<VolunteerProfileSummary>>(:final value)) {
      volunteers = value;
      notifyListeners();
    }
    return result;
  }

  Future<Result<List<VolunteerTaskView>>> loadAllAssignments(
    AuthUser admin,
  ) async {
    final result = await runGuarded(() => repository.getAllAssignments(admin));
    if (result case Success<List<VolunteerTaskView>>(:final value)) {
      assignments = value;
      notifyListeners();
    }
    return result;
  }

  Future<Result<List<VolunteerTaskView>>> loadMyAssignments(
    AuthUser volunteer,
  ) async {
    final result = await runGuarded(
      () => repository.getMyAssignments(volunteer),
    );
    if (result case Success<List<VolunteerTaskView>>(:final value)) {
      assignments = value;
      notifyListeners();
    }
    return result;
  }

  Future<Result<List<VolunteerTaskView>>> loadAvailableDuties(
    AuthUser volunteer,
  ) async {
    final result = await runGuarded(
      () => repository.getAvailableDuties(volunteer),
    );
    if (result case Success<List<VolunteerTaskView>>(:final value)) {
      availableDuties = value;
      notifyListeners();
    }
    return result;
  }

  Future<Result<VolunteerTaskView>> acceptAvailableDuty({
    required AuthUser volunteer,
    required String scheduleId,
  }) async {
    final result = await runGuarded(
      () => repository.acceptAvailableDuty(
        volunteer: volunteer,
        scheduleId: scheduleId,
      ),
    );
    if (result case Success<VolunteerTaskView>(:final value)) {
      assignments = [
        ...assignments.where((task) => task.assignmentId != value.assignmentId),
        value,
      ];
      availableDuties = [
        for (final duty in availableDuties)
          if (duty.scheduleId != scheduleId) duty,
      ];
      notifyListeners();
    }
    return result;
  }

  Future<Result<VolunteerTaskView>> assignVolunteer({
    required AuthUser admin,
    required String scheduleId,
    required String volunteerId,
  }) async {
    final result = await runGuarded(
      () => repository.assignVolunteer(
        admin: admin,
        scheduleId: scheduleId,
        volunteerId: volunteerId,
      ),
    );
    if (result case Success<VolunteerTaskView>(:final value)) {
      assignments = [...assignments, value];
      notifyListeners();
    }
    return result;
  }

  Future<Result<VolunteerTaskView>> cancelAssignment({
    required AuthUser requester,
    required String assignmentId,
  }) async {
    final result = await runGuarded(
      () => repository.cancelAssignment(
        requester: requester,
        assignmentId: assignmentId,
      ),
    );
    if (result case Success<VolunteerTaskView>(:final value)) {
      assignments = [
        for (final task in assignments)
          if (task.assignmentId == value.assignmentId) value else task,
      ];
      notifyListeners();
    }
    return result;
  }

  Future<Result<VolunteerProfileSummary>> setVolunteerStatus({
    required AuthUser admin,
    required String volunteerId,
    required bool active,
  }) async {
    final result = await runGuarded(
      () => repository.setVolunteerStatus(
        admin: admin,
        volunteerId: volunteerId,
        active: active,
      ),
    );
    if (result case Success<VolunteerProfileSummary>(:final value)) {
      volunteers = [
        for (final volunteer in volunteers)
          if (volunteer.id == value.id) value else volunteer,
      ];
      notifyListeners();
    }
    return result;
  }

  Future<Result<VolunteerTaskView>> updateAssignmentStatus({
    required AuthUser volunteer,
    required String assignmentId,
    required String status,
  }) async {
    final result = await runGuarded(
      () => repository.updateAssignmentStatus(
        volunteer: volunteer,
        assignmentId: assignmentId,
        status: status,
      ),
    );
    if (result case Success<VolunteerTaskView>(:final value)) {
      assignments = [
        for (final assignment in assignments)
          if (assignment.assignmentId == value.assignmentId)
            value
          else
            assignment,
      ];
      notifyListeners();
    }
    return result;
  }

  Future<Result<VolunteerTaskView>> startFeedingActivity({
    required AuthUser volunteer,
    required String assignmentId,
  }) async {
    final result = await runGuarded(
      () => repository.startFeedingActivity(
        volunteer: volunteer,
        assignmentId: assignmentId,
      ),
    );
    if (result case Success<VolunteerTaskView>(:final value)) {
      assignments = [
        for (final assignment in assignments)
          if (assignment.assignmentId == value.assignmentId)
            value
          else
            assignment,
      ];
      notifyListeners();
    }
    return result;
  }

  Future<Result<FeedingCompletionView>> completeFeedingActivity({
    required AuthUser volunteer,
    required String assignmentId,
    required String notes,
    required List<FeedingCompletionPhoto> photos,
  }) async {
    final result = await runGuarded(
      () => repository.completeFeedingActivity(
        volunteer: volunteer,
        assignmentId: assignmentId,
        notes: notes,
        photos: photos,
      ),
    );
    if (result case Success<FeedingCompletionView>(:final value)) {
      completionHistory = [
        value,
        ...completionHistory.where(
          (entry) => entry.assignmentId != value.assignmentId,
        ),
      ];
      notifyListeners();
      await _refreshDashboardStatistics(volunteer);
    }
    return result;
  }

  Future<Result<List<FeedingCompletionView>>> loadCompletionHistory(
    AuthUser requester,
  ) async {
    final result = await runGuarded(
      () => repository.getCompletionHistory(requester),
    );
    if (result case Success<List<FeedingCompletionView>>(:final value)) {
      completionHistory = value;
      completionHistoryError = null;
    } else if (result case Failure<List<FeedingCompletionView>>(:final error)) {
      completionHistoryError = error;
    }
    notifyListeners();
    return result;
  }

  Future<Result<List<FeedingCompletionPhoto>>> loadCompletionPhotos({
    required AuthUser requester,
    required String reportId,
  }) =>
      repository.getCompletionPhotos(requester: requester, reportId: reportId);

  Future<Result<FeedingCompletionView>> reviewFeedingReport({
    required AuthUser admin,
    required String reportId,
    required String verificationStatus,
    String? note,
  }) async {
    final result = await runGuarded(
      () => repository.reviewFeedingReport(
        admin: admin,
        reportId: reportId,
        verificationStatus: verificationStatus,
        note: note,
      ),
    );
    if (result case Success<FeedingCompletionView>(:final value)) {
      completionHistory = [
        for (final report in completionHistory)
          if (report.reportId == value.reportId) value else report,
      ];
      completionHistoryError = null;
      notifyListeners();
    }
    return result;
  }

  Future<Result<FeedingDashboardStatistics>> loadDashboardStatistics(
    AuthUser requester,
  ) async {
    isLoadingDashboardStatistics = true;
    dashboardStatisticsError = null;
    notifyListeners();
    final result = await repository.getDashboardStatistics(requester);
    switch (result) {
      case Success<FeedingDashboardStatistics>(:final value):
        dashboardStatistics = value;
      case Failure<FeedingDashboardStatistics>(:final error):
        dashboardStatisticsError = error;
    }
    isLoadingDashboardStatistics = false;
    notifyListeners();
    return result;
  }

  Future<void> _refreshDashboardStatistics(AuthUser requester) async {
    final result = await repository.getDashboardStatistics(requester);
    switch (result) {
      case Success<FeedingDashboardStatistics>(:final value):
        dashboardStatistics = value;
        dashboardStatisticsError = null;
      case Failure<FeedingDashboardStatistics>(:final error):
        dashboardStatisticsError = error;
    }
    notifyListeners();
  }
}
