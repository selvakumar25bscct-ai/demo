import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:strayspark/constants/app_constants.dart';
import 'package:strayspark/core/result/result.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/models/feeding_completion_model.dart';
import 'package:strayspark/models/volunteer_management_model.dart';
import 'package:strayspark/providers/auth_provider.dart';
import 'package:strayspark/providers/volunteer_management_provider.dart';
import 'package:strayspark/routes/app_routes.dart';
import 'package:strayspark/screens/feeding_completion_form.dart';
import 'package:strayspark/widgets/app_button.dart';
import 'package:strayspark/widgets/app_card.dart';
import 'package:strayspark/widgets/app_empty_state.dart';
import 'package:strayspark/widgets/app_error_state.dart';

class VolunteerManagementScreen extends StatefulWidget {
  const VolunteerManagementScreen({
    super.key,
    required this.authProvider,
    required this.volunteerManagementProvider,
    this.showScaffold = true,
  });

  final AuthProvider authProvider;
  final VolunteerManagementProvider volunteerManagementProvider;
  final bool showScaffold;

  @override
  State<VolunteerManagementScreen> createState() =>
      _VolunteerManagementScreenState();
}

enum _VolunteerViewFilter {
  duties,
  completed,
  upcoming,
  history,
  completionHistory,
}

enum _AdminVolunteerView { volunteers, assignments, reports }

class _VolunteerManagementScreenState extends State<VolunteerManagementScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _search = '';
  _VolunteerViewFilter _filter = _VolunteerViewFilter.duties;
  bool _browseAvailable = false;
  _AdminVolunteerView _adminView = _AdminVolunteerView.volunteers;

  bool get _isAdmin =>
      widget.authProvider.currentUser?.role == DashboardRole.administrator;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final user = widget.authProvider.currentUser;
    if (user == null) return;
    if (_isAdmin) {
      await widget.volunteerManagementProvider.loadAllVolunteers(user);
      await widget.volunteerManagementProvider.loadAllAssignments(user);
      await widget.volunteerManagementProvider.loadCompletionHistory(user);
    } else {
      await widget.volunteerManagementProvider.loadMyAssignments(user);
      await widget.volunteerManagementProvider.loadAvailableDuties(user);
      await widget.volunteerManagementProvider.loadCompletionHistory(user);
    }
  }

  List<VolunteerTaskView> get _filteredVolunteerTasks {
    final now = DateTime.now();
    final tasks = widget.volunteerManagementProvider.assignments
        .where((task) {
          switch (_filter) {
            case _VolunteerViewFilter.duties:
              return !{
                'completed',
                'missed',
                'cancelled',
              }.contains(task.assignmentStatus);
            case _VolunteerViewFilter.completed:
              return task.assignmentStatus == 'completed' ||
                  task.scheduleStatus == 'completed';
            case _VolunteerViewFilter.upcoming:
              return task.scheduledStart.isAfter(now) &&
                  !{
                    'completed',
                    'missed',
                    'cancelled',
                  }.contains(task.assignmentStatus);
            case _VolunteerViewFilter.history:
              return task.assignmentStatus == 'completed' ||
                  task.assignmentStatus == 'missed' ||
                  task.assignmentStatus == 'cancelled' ||
                  task.scheduleStatus == 'completed';
            case _VolunteerViewFilter.completionHistory:
              return false;
          }
        })
        .toList(growable: false);
    tasks.sort((a, b) => b.scheduledStart.compareTo(a.scheduledStart));
    return tasks;
  }

  @override
  Widget build(BuildContext context) {
    final content = AnimatedBuilder(
      animation: widget.volunteerManagementProvider,
      builder: (context, _) => _buildContent(context),
    );
    if (!widget.showScaffold) return SafeArea(child: content);
    return Scaffold(
      appBar: AppBar(
        title: Text(_isAdmin ? 'Volunteer management' : 'My volunteer work'),
      ),
      body: SafeArea(child: content),
    );
  }

  Widget _buildContent(BuildContext context) {
    final user = widget.authProvider.currentUser;
    if (user == null) {
      return const AppEmptyState(
        title: 'Sign in required',
        description: 'Volunteer information is available to signed-in users.',
        icon: Icons.lock_outline_rounded,
      );
    }
    if (widget.volunteerManagementProvider.isLoading &&
        widget.volunteerManagementProvider.volunteers.isEmpty &&
        widget.volunteerManagementProvider.assignments.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (widget.volunteerManagementProvider.hasError &&
        widget.volunteerManagementProvider.volunteers.isEmpty &&
        widget.volunteerManagementProvider.assignments.isEmpty) {
      return AppErrorState(
        title: 'Unable to load volunteer management',
        message: widget.volunteerManagementProvider.error!.message,
        onRetry: () => unawaited(_load()),
      );
    }
    if (_isAdmin) return _buildAdminContent(context, user);
    return _buildVolunteerContent(context, user);
  }

  Widget _buildAdminContent(BuildContext context, AuthUser admin) {
    if (_adminView == _AdminVolunteerView.assignments) {
      return _buildAdminAssignments(context, admin);
    }
    if (_adminView == _AdminVolunteerView.reports) {
      return _buildAdminReportReview(context, admin);
    }
    final query = _search.trim().toLowerCase();
    final volunteers = widget.volunteerManagementProvider.volunteers
        .where(
          (volunteer) =>
              query.isEmpty ||
              volunteer.fullName.toLowerCase().contains(query) ||
              volunteer.email.toLowerCase().contains(query),
        )
        .toList(growable: false);
    final assignments = widget.volunteerManagementProvider.assignments;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(AppConstants.spacingMd),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Volunteer coordination',
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: AppConstants.spacingSm),
              Text(
                '${volunteers.length} volunteer accounts · ${assignments.length} assigned tasks',
              ),
              const SizedBox(height: AppConstants.spacingMd),
              TextField(
                controller: _searchController,
                decoration: const InputDecoration(
                  labelText: 'Search volunteers',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
                onChanged: (value) => setState(() => _search = value),
              ),
              const SizedBox(height: AppConstants.spacingSm),
              SegmentedButton<_AdminVolunteerView>(
                segments: const [
                  ButtonSegment(
                    value: _AdminVolunteerView.volunteers,
                    label: Text('Volunteers'),
                  ),
                  ButtonSegment(
                    value: _AdminVolunteerView.assignments,
                    label: Text('Assignments'),
                  ),
                  ButtonSegment(
                    value: _AdminVolunteerView.reports,
                    label: Text('Reports'),
                  ),
                ],
                selected: {_adminView},
                onSelectionChanged: (value) =>
                    setState(() => _adminView = value.first),
              ),
            ],
          ),
        ),
        Expanded(
          child: volunteers.isEmpty
              ? const AppEmptyState(
                  title: 'No volunteers found',
                  description:
                      'Volunteer accounts in the database will appear here.',
                  icon: Icons.groups_outlined,
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                    AppConstants.spacingMd,
                    0,
                    AppConstants.spacingMd,
                    AppConstants.spacingMd,
                  ),
                  itemCount: volunteers.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppConstants.spacingSm),
                  itemBuilder: (context, index) {
                    final volunteer = volunteers[index];
                    final taskCount = assignments
                        .where((task) => task.volunteerUserId == volunteer.id)
                        .length;
                    return AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            volunteer.fullName,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: AppConstants.spacingXs),
                          Text(volunteer.email),
                          Text(volunteer.phoneNumber),
                          const SizedBox(height: AppConstants.spacingSm),
                          Text(
                            '${volunteer.isActive ? 'Active' : 'Deactivated'} · $taskCount assigned tasks',
                          ),
                          Row(
                            children: [
                              TextButton.icon(
                                onPressed: () => _showAdminVolunteerDetails(
                                  admin,
                                  volunteer,
                                ),
                                icon: const Icon(Icons.person_outline_rounded),
                                label: const Text('Profile & activity'),
                              ),
                              const Spacer(),
                              Switch(
                                value: volunteer.isActive,
                                onChanged: (active) => unawaited(
                                  _setVolunteerStatus(admin, volunteer, active),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildAdminAssignments(BuildContext context, AuthUser admin) {
    final assignments = widget.volunteerManagementProvider.assignments;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(AppConstants.spacingMd),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Back to volunteers',
                onPressed: () =>
                    setState(() => _adminView = _AdminVolunteerView.volunteers),
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              Expanded(
                child: Text(
                  'Assignment history',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              TextButton.icon(
                onPressed: () =>
                    Navigator.of(context).pushNamed(AppRoutes.feedingSchedules),
                icon: const Icon(Icons.add_task_rounded),
                label: const Text('Assign'),
              ),
            ],
          ),
        ),
        Expanded(
          child: assignments.isEmpty
              ? const AppEmptyState(
                  title: 'No task assignments',
                  description:
                      'Assignments created from feeding schedules appear here.',
                  icon: Icons.assignment_outlined,
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                    AppConstants.spacingMd,
                    0,
                    AppConstants.spacingMd,
                    AppConstants.spacingMd,
                  ),
                  itemCount: assignments.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppConstants.spacingSm),
                  itemBuilder: (context, index) => _VolunteerTaskCard(
                    task: assignments[index],
                    isAdmin: true,
                    onUpdate: (_) {},
                    onCancel: () =>
                        unawaited(_cancelAssignment(admin, assignments[index])),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildAdminReportReview(BuildContext context, AuthUser admin) {
    final reports = widget.volunteerManagementProvider.completionHistory;
    final pendingCount = reports
        .where((report) => report.verificationStatus == 'pending')
        .length;
    final error = widget.volunteerManagementProvider.completionHistoryError;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(AppConstants.spacingMd),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Back to volunteers',
                onPressed: () =>
                    setState(() => _adminView = _AdminVolunteerView.volunteers),
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Feeding report review',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text('$pendingCount pending · ${reports.length} reports'),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: error != null
              ? AppErrorState(
                  title: 'Unable to load feeding reports',
                  message: error.message,
                  onRetry: () => unawaited(_load()),
                )
              : reports.isEmpty
              ? const AppEmptyState(
                  title: 'No submitted feeding reports',
                  description: 'Volunteer reports and submitted photographs will appear here.',
                  icon: Icons.fact_check_outlined,
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                    AppConstants.spacingMd,
                    0,
                    AppConstants.spacingMd,
                    AppConstants.spacingMd,
                  ),
                  itemCount: reports.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppConstants.spacingSm),
                  itemBuilder: (context, index) => _CompletionHistoryCard(
                    completion: reports[index],
                    isAdmin: true,
                    onViewPhotos: () =>
                        unawaited(_viewCompletionPhotos(admin, reports[index])),
                    onApprove: () => unawaited(
                      _reviewReport(admin, reports[index], 'approved'),
                    ),
                    onFlag: () =>
                        unawaited(_requestFlagReason(admin, reports[index])),
                  ),
                ),
        ),
      ],
    );
  }

  Future<void> _requestFlagReason(
    AuthUser admin,
    FeedingCompletionView report,
  ) async {
    final controller = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Flag feeding report'),
        content: TextField(
          controller: controller,
          autofocus: true,
          minLines: 2,
          maxLines: 5,
          maxLength: 1000,
          decoration: const InputDecoration(
            labelText: 'Reason',
            hintText: 'Explain what needs review or correction.',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Flag report'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (note == null || !mounted) return;
    await _reviewReport(admin, report, 'flagged', note: note);
  }

  Future<void> _reviewReport(
    AuthUser admin,
    FeedingCompletionView report,
    String status, {
    String? note,
  }) async {
    final result = await widget.volunteerManagementProvider.reviewFeedingReport(
      admin: admin,
      reportId: report.reportId,
      verificationStatus: status,
      note: note,
    );
    if (!mounted) return;
    switch (result) {
      case Success<FeedingCompletionView>():
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Feeding report $status.')));
      case Failure<FeedingCompletionView>(:final error):
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _setVolunteerStatus(
    AuthUser admin,
    VolunteerProfileSummary volunteer,
    bool active,
  ) async {
    final result = await widget.volunteerManagementProvider.setVolunteerStatus(
      admin: admin,
      volunteerId: volunteer.id,
      active: active,
    );
    if (!mounted) return;
    switch (result) {
      case Success<VolunteerProfileSummary>():
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${volunteer.fullName} ${active ? 'activated' : 'deactivated'}.',
            ),
          ),
        );
      case Failure<VolunteerProfileSummary>(:final error):
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _showAdminVolunteerDetails(
    AuthUser admin,
    VolunteerProfileSummary volunteer,
  ) async {
    final activityResult = await widget.volunteerManagementProvider.repository
        .getVolunteerActivity(requester: admin, volunteerId: volunteer.id);
    final tasks = widget.volunteerManagementProvider.assignments
        .where((task) => task.volunteerUserId == volunteer.id)
        .toList(growable: false);
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => _VolunteerDetailsSheet(
        volunteer: volunteer,
        tasks: tasks,
        activityResult: activityResult,
      ),
    );
  }

  Widget _buildVolunteerContent(BuildContext context, AuthUser volunteer) {
    final tasks = _browseAvailable
        ? widget.volunteerManagementProvider.availableDuties
        : _filteredVolunteerTasks;
    final showCompletionHistory =
        !_browseAvailable && _filter == _VolunteerViewFilter.completionHistory;
    final completionHistory =
        widget.volunteerManagementProvider.completionHistory;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(AppConstants.spacingMd),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'My volunteer work',
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: AppConstants.spacingSm),
              AppButton(
                label: 'Manage personal information',
                icon: Icons.person_outline_rounded,
                expanded: true,
                onPressed: () =>
                    Navigator.of(context).pushNamed(AppRoutes.profile),
              ),
              const SizedBox(height: AppConstants.spacingSm),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('My duties')),
                  ButtonSegment(value: true, label: Text('Browse available')),
                ],
                selected: {_browseAvailable},
                onSelectionChanged: (value) =>
                    setState(() => _browseAvailable = value.first),
              ),
              if (!_browseAvailable) ...[
                const SizedBox(height: AppConstants.spacingSm),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final filter in _VolunteerViewFilter.values)
                        Padding(
                          padding: const EdgeInsets.only(
                            right: AppConstants.spacingXs,
                          ),
                          child: ChoiceChip(
                            label: Text(switch (filter) {
                              _VolunteerViewFilter.duties => 'Duties',
                              _VolunteerViewFilter.completed => 'Completed',
                              _VolunteerViewFilter.upcoming => 'Upcoming',
                              _VolunteerViewFilter.history => 'History',
                              _VolunteerViewFilter.completionHistory =>
                                'Feeding reports',
                            }),
                            selected: _filter == filter,
                            onSelected: (_) => setState(() => _filter = filter),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: showCompletionHistory
              ? _buildCompletionHistory(completionHistory, volunteer)
              : tasks.isEmpty
              ? AppEmptyState(
                  title: _browseAvailable
                      ? 'No available duties'
                      : switch (_filter) {
                          _VolunteerViewFilter.duties => 'No assigned duties',
                          _VolunteerViewFilter.completed =>
                            'No completed tasks',
                          _VolunteerViewFilter.upcoming =>
                            'No upcoming schedules',
                          _VolunteerViewFilter.history =>
                            'No participation history',
                          _VolunteerViewFilter.completionHistory =>
                            'No completion reports',
                        },
                  description: _browseAvailable
                      ? 'Future, unassigned duties at approved feeding locations will appear here.'
                      : 'Database assignments and schedules will appear here.',
                  icon: Icons.task_alt_outlined,
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                    AppConstants.spacingMd,
                    0,
                    AppConstants.spacingMd,
                    AppConstants.spacingMd,
                  ),
                  itemCount: tasks.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppConstants.spacingSm),
                  itemBuilder: (context, index) => _VolunteerTaskCard(
                    task: tasks[index],
                    isAvailable: _browseAvailable,
                    onCancel: () =>
                        unawaited(_cancelAssignment(volunteer, tasks[index])),
                    onUpdate: (status) => unawaited(
                      _browseAvailable
                          ? _acceptDuty(volunteer, tasks[index])
                          : status == 'completed'
                          ? _completeFeeding(volunteer, tasks[index])
                          : _updateAssignment(volunteer, tasks[index], status),
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildCompletionHistory(
    List<FeedingCompletionView> history,
    AuthUser volunteer,
  ) {
    final error = widget.volunteerManagementProvider.completionHistoryError;
    if (error != null) {
      return AppErrorState(
        title: 'Unable to load feeding reports',
        message: error.message,
        onRetry: () => unawaited(_load()),
      );
    }
    if (history.isEmpty) {
      return const AppEmptyState(
        title: 'No completed feeding reports',
        description:
            'Your submitted feeding reports and photos will appear here.',
        icon: Icons.receipt_long_outlined,
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(
        AppConstants.spacingMd,
        0,
        AppConstants.spacingMd,
        AppConstants.spacingMd,
      ),
      itemCount: history.length,
      separatorBuilder: (_, _) =>
          const SizedBox(height: AppConstants.spacingSm),
      itemBuilder: (context, index) => _CompletionHistoryCard(
        completion: history[index],
        onViewPhotos: () =>
            unawaited(_viewCompletionPhotos(volunteer, history[index])),
      ),
    );
  }

  Future<void> _viewCompletionPhotos(
    AuthUser requester,
    FeedingCompletionView report,
  ) async {
    final result = await widget.volunteerManagementProvider
        .loadCompletionPhotos(requester: requester, reportId: report.reportId);
    if (!mounted) return;
    switch (result) {
      case Success<List<FeedingCompletionPhoto>>(:final value):
        if (value.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('This report has no photographs.')),
          );
          return;
        }
        await showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          showDragHandle: true,
          builder: (context) => _FeedingPhotoGallery(photos: value),
        );
      case Failure<List<FeedingCompletionPhoto>>(:final error):
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _acceptDuty(AuthUser volunteer, VolunteerTaskView task) async {
    final result = await widget.volunteerManagementProvider.acceptAvailableDuty(
      volunteer: volunteer,
      scheduleId: task.scheduleId,
    );
    if (!mounted) return;
    switch (result) {
      case Success<VolunteerTaskView>():
        setState(() => _browseAvailable = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Duty accepted and added to your tasks.'),
          ),
        );
        unawaited(_load());
      case Failure<VolunteerTaskView>(:final error):
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _cancelAssignment(
    AuthUser requester,
    VolunteerTaskView task,
  ) async {
    final result = await widget.volunteerManagementProvider.cancelAssignment(
      requester: requester,
      assignmentId: task.assignmentId,
    );
    if (!mounted) return;
    switch (result) {
      case Success<VolunteerTaskView>():
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Assignment cancelled.')));
      case Failure<VolunteerTaskView>(:final error):
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _updateAssignment(
    AuthUser volunteer,
    VolunteerTaskView task,
    String status,
  ) async {
    final result = status == 'in_progress'
        ? await widget.volunteerManagementProvider.startFeedingActivity(
            volunteer: volunteer,
            assignmentId: task.assignmentId,
          )
        : await widget.volunteerManagementProvider.updateAssignmentStatus(
            volunteer: volunteer,
            assignmentId: task.assignmentId,
            status: status,
          );
    if (!mounted) return;
    switch (result) {
      case Success<VolunteerTaskView>():
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              status == 'in_progress'
                  ? 'Feeding activity started.'
                  : 'Assignment marked $status.',
            ),
          ),
        );
      case Failure<VolunteerTaskView>(:final error):
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _completeFeeding(
    AuthUser volunteer,
    VolunteerTaskView task,
  ) async {
    final submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => FeedingCompletionForm(
        onSubmit: (notes, photos) =>
            widget.volunteerManagementProvider.completeFeedingActivity(
              volunteer: volunteer,
              assignmentId: task.assignmentId,
              notes: notes,
              photos: photos,
            ),
      ),
    );
    if (submitted != true || !mounted) return;
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Feeding activity completed and recorded.')),
    );
  }
}

class _VolunteerTaskCard extends StatelessWidget {
  const _VolunteerTaskCard({
    required this.task,
    required this.onUpdate,
    required this.onCancel,
    this.isAvailable = false,
    this.isAdmin = false,
  });

  final VolunteerTaskView task;
  final ValueChanged<String> onUpdate;
  final VoidCallback onCancel;
  final bool isAvailable;
  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    final canRespond =
        isAvailable ||
        task.assignmentStatus == 'assigned' ||
        task.assignmentStatus == 'accepted' ||
        task.assignmentStatus == 'in_progress';
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            task.feedingPointName,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppConstants.spacingXs),
          Text(task.feedingPointAddress),
          const SizedBox(height: AppConstants.spacingSm),
          Text(
            '${_formatDateTime(task.scheduledStart)} - '
            '${_formatDateTime(task.scheduledEnd)}',
          ),
          const SizedBox(height: AppConstants.spacingXs),
          Text(
            '${isAvailable ? 'Duty status: Available' : 'Assignment: ${task.assignmentStatus}'} · Schedule: ${task.scheduleStatus}',
          ),
          if (!isAvailable && task.volunteerName.isNotEmpty) ...[
            const SizedBox(height: AppConstants.spacingXs),
            Text('Assigned volunteer: ${task.volunteerName}'),
          ],
          if (task.notes case final notes?)
            Padding(
              padding: const EdgeInsets.only(top: AppConstants.spacingXs),
              child: Text(notes),
            ),
          if (canRespond) ...[
            const SizedBox(height: AppConstants.spacingSm),
            Wrap(
              spacing: AppConstants.spacingSm,
              children: [
                if (isAvailable)
                  OutlinedButton(
                    onPressed: () => onUpdate('accept'),
                    child: const Text('Accept duty'),
                  ),
                if (!isAvailable &&
                    !isAdmin &&
                    {'assigned', 'accepted'}.contains(task.assignmentStatus))
                  OutlinedButton(
                    onPressed: () => onUpdate('in_progress'),
                    child: const Text('Start feeding'),
                  ),
                if (!isAvailable &&
                    !isAdmin &&
                    task.assignmentStatus == 'in_progress')
                  FilledButton(
                    onPressed: () => onUpdate('completed'),
                    child: const Text('Complete feeding'),
                  ),
                if (!isAvailable &&
                    task.assignmentStatus != 'completed' &&
                    task.assignmentStatus != 'missed' &&
                    task.assignmentStatus != 'cancelled')
                  TextButton(
                    onPressed: onCancel,
                    child: const Text('Cancel assignment'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _CompletionHistoryCard extends StatelessWidget {
  const _CompletionHistoryCard({
    required this.completion,
    this.isAdmin = false,
    this.onViewPhotos,
    this.onApprove,
    this.onFlag,
  });

  final FeedingCompletionView completion;
  final bool isAdmin;
  final VoidCallback? onViewPhotos;
  final VoidCallback? onApprove;
  final VoidCallback? onFlag;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          completion.feedingPointName,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: AppConstants.spacingXs),
        Text('Started: ${_formatDateTime(completion.startedAt)}'),
        Text('Completed: ${_formatDateTime(completion.completedAt)}'),
        if (isAdmin && completion.reportedByName.isNotEmpty)
          Text('Submitted by: ${completion.reportedByName}'),
        const SizedBox(height: AppConstants.spacingXs),
        Text(
          'Verification: ${_verificationLabel(completion.verificationStatus)}',
        ),
        if (completion.verificationNote case final verificationNote?
            when verificationNote.isNotEmpty) ...[
          const SizedBox(height: AppConstants.spacingXs),
          Text('Review note: $verificationNote'),
        ],
        if (isAdmin && completion.reviewerName != null) ...[
          const SizedBox(height: AppConstants.spacingXs),
          Text(
            'Reviewed by ${completion.reviewerName}'
            '${completion.reviewedAt == null ? '' : ' · ${_formatDateTime(completion.reviewedAt!)}'}',
          ),
        ],
        if (completion.notes case final notes? when notes.isNotEmpty) ...[
          const SizedBox(height: AppConstants.spacingSm),
          Text(notes),
        ],
        if (completion.photoCount > 0) ...[
          const SizedBox(height: AppConstants.spacingSm),
          OutlinedButton.icon(
            onPressed: onViewPhotos,
            icon: const Icon(Icons.photo_library_outlined),
            label: Text('View photographs (${completion.photoCount})'),
          ),
        ],
        if (isAdmin &&
            (onApprove != null || onFlag != null) &&
            completion.verificationStatus != 'pending') ...[
          const SizedBox(height: AppConstants.spacingSm),
          Text(
            'You can change this verification decision.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        if (isAdmin && (onApprove != null || onFlag != null)) ...[
          const SizedBox(height: AppConstants.spacingSm),
          Wrap(
            spacing: AppConstants.spacingSm,
            children: [
              if (completion.verificationStatus != 'approved')
                FilledButton.tonalIcon(
                  onPressed: onApprove,
                  icon: const Icon(Icons.check_circle_outline_rounded),
                  label: const Text('Approve'),
                ),
              if (completion.verificationStatus != 'flagged')
                OutlinedButton.icon(
                  onPressed: onFlag,
                  icon: const Icon(Icons.flag_outlined),
                  label: const Text('Flag'),
                ),
            ],
          ),
        ],
      ],
    ),
  );
}

class _FeedingPhotoGallery extends StatelessWidget {
  const _FeedingPhotoGallery({required this.photos});

  final List<FeedingCompletionPhoto> photos;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: MediaQuery.sizeOf(context).height * 0.72,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppConstants.spacingMd,
            vertical: AppConstants.spacingSm,
          ),
          child: Text(
            'Submitted photographs',
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(AppConstants.spacingMd),
            itemCount: photos.length,
            separatorBuilder: (_, _) =>
                const SizedBox(height: AppConstants.spacingSm),
            itemBuilder: (context, index) => AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppConstants.radiusSm),
                    child: Image.memory(
                      photos[index].bytes,
                      width: double.infinity,
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) =>
                          const SizedBox(
                            height: 120,
                            child: Center(
                              child: Icon(Icons.broken_image_outlined),
                            ),
                          ),
                    ),
                  ),
                  const SizedBox(height: AppConstants.spacingXs),
                  Text(photos[index].fileName),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

String _verificationLabel(String status) => switch (status) {
  'approved' => 'Approved',
  'flagged' => 'Flagged',
  _ => 'Pending review',
};

class _VolunteerDetailsSheet extends StatelessWidget {
  const _VolunteerDetailsSheet({
    required this.volunteer,
    required this.tasks,
    required this.activityResult,
  });

  final VolunteerProfileSummary volunteer;
  final List<VolunteerTaskView> tasks;
  final Result<List<VolunteerActivityView>> activityResult;

  @override
  Widget build(BuildContext context) {
    final activity = switch (activityResult) {
      Success<List<VolunteerActivityView>>(:final value) => value,
      Failure<List<VolunteerActivityView>>() => const <VolunteerActivityView>[],
    };
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppConstants.spacingLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            volunteer.fullName,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: AppConstants.spacingXs),
          Text(volunteer.email),
          Text(volunteer.phoneNumber),
          Text(volunteer.isActive ? 'Active account' : 'Deactivated account'),
          const SizedBox(height: AppConstants.spacingMd),
          Text(
            'Assigned tasks',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (tasks.isEmpty)
            const Text('No assigned tasks.')
          else
            for (final task in tasks)
              Padding(
                padding: const EdgeInsets.only(top: AppConstants.spacingSm),
                child: Text(
                  '${task.feedingPointName} · ${task.assignmentStatus}\n'
                  '${_formatDateTime(task.scheduledStart)}',
                ),
              ),
          const SizedBox(height: AppConstants.spacingMd),
          Text('Activity', style: Theme.of(context).textTheme.titleMedium),
          if (activity.isEmpty)
            const Text('No recorded activity.')
          else
            for (final entry in activity)
              Padding(
                padding: const EdgeInsets.only(top: AppConstants.spacingSm),
                child: Text(
                  '${entry.title}\n${entry.details}\n'
                  '${_formatDateTime(entry.occurredAt)}',
                ),
              ),
        ],
      ),
    );
  }
}

String _formatDateTime(DateTime value) {
  final local = value.toLocal();
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '${local.year}-$month-$day $hour:$minute';
}
