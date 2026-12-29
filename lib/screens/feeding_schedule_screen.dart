import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:strayspark/constants/app_constants.dart';
import 'package:strayspark/core/result/result.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/models/feeding_schedule_model.dart';
import 'package:strayspark/providers/auth_provider.dart';
import 'package:strayspark/providers/schedule_provider.dart';
import 'package:strayspark/services/schedule_service.dart';
import 'package:strayspark/widgets/app_card.dart';
import 'package:strayspark/widgets/app_empty_state.dart';
import 'package:strayspark/widgets/app_error_state.dart';

class FeedingScheduleScreen extends StatefulWidget {
  const FeedingScheduleScreen({
    super.key,
    required this.authProvider,
    required this.scheduleProvider,
    this.showScaffold = true,
  });

  final AuthProvider authProvider;
  final ScheduleProvider scheduleProvider;
  final bool showScaffold;

  @override
  State<FeedingScheduleScreen> createState() => _FeedingScheduleScreenState();
}

class _FeedingScheduleScreenState extends State<FeedingScheduleScreen> {
  DateTime _selectedDay = DateTime.now();
  bool _weeklyView = false;

  bool get _isAdmin =>
      widget.authProvider.currentUser?.role == DashboardRole.administrator;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final user = widget.authProvider.currentUser;
    if (user != null) await widget.scheduleProvider.load(user);
  }

  DateTime _dayOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  DateTime get _weekStart {
    final day = _dayOnly(_selectedDay);
    return day.subtract(Duration(days: day.weekday - DateTime.monday));
  }

  List<FeedingScheduleView> get _visibleSchedules {
    final start = _weeklyView ? _weekStart : _dayOnly(_selectedDay);
    final end = _weeklyView
        ? start.add(const Duration(days: 7))
        : start.add(const Duration(days: 1));
    return widget.scheduleProvider.schedules
        .where((schedule) {
          final scheduled = schedule.scheduledStart;
          return scheduled.isAfter(
                start.subtract(const Duration(seconds: 1)),
              ) &&
              scheduled.isBefore(end) &&
              schedule.status != 'cancelled';
        })
        .toList(growable: false)
      ..sort((a, b) => a.scheduledStart.compareTo(b.scheduledStart));
  }

  Future<void> _openForm([FeedingScheduleView? existing]) async {
    final user = widget.authProvider.currentUser;
    if (user == null) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: _ScheduleForm(
          scheduleProvider: widget.scheduleProvider,
          admin: user,
          existing: existing,
          initialDay: _selectedDay,
          onSaved: () => unawaited(_load()),
        ),
      ),
    );
  }

  Future<void> _cancel(FeedingScheduleView schedule) async {
    final user = widget.authProvider.currentUser;
    if (user == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel schedule'),
        content: Text(
          'Cancel ${schedule.feedingPointName} on '
          '${_formatDate(schedule.scheduledStart)}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cancel schedule'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final result = await widget.scheduleProvider.cancel(
      admin: user,
      scheduleId: schedule.id,
    );
    if (!mounted) return;
    switch (result) {
      case Success<FeedingScheduleView>():
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Schedule cancelled.')));
      case Failure<FeedingScheduleView>(:final error):
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final content = AnimatedBuilder(
      animation: widget.scheduleProvider,
      builder: (context, _) => _buildContent(context),
    );
    if (!widget.showScaffold) return SafeArea(child: content);
    return Scaffold(
      appBar: AppBar(title: const Text('Feeding schedules')),
      body: SafeArea(child: content),
    );
  }

  Widget _buildContent(BuildContext context) {
    final user = widget.authProvider.currentUser;
    if (user == null) {
      return const AppEmptyState(
        title: 'Sign in required',
        description: 'Schedules are available to signed-in users.',
        icon: Icons.lock_outline_rounded,
      );
    }
    if (widget.scheduleProvider.isLoading &&
        widget.scheduleProvider.schedules.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (widget.scheduleProvider.hasError &&
        widget.scheduleProvider.schedules.isEmpty) {
      return AppErrorState(
        title: 'Unable to load schedules',
        message: widget.scheduleProvider.error!.message,
        onRetry: () => unawaited(_load()),
      );
    }
    final visible = _visibleSchedules;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(AppConstants.spacingMd),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _weeklyView
                          ? 'Week of ${_formatDate(_weekStart)}'
                          : _formatDate(_selectedDay),
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (_isAdmin)
                    IconButton.filled(
                      tooltip: 'Create schedule',
                      onPressed: () => _openForm(),
                      icon: const Icon(Icons.add_rounded),
                    ),
                ],
              ),
              const SizedBox(height: AppConstants.spacingSm),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Day')),
                  ButtonSegment(value: true, label: Text('Week')),
                ],
                selected: {_weeklyView},
                onSelectionChanged: (value) =>
                    setState(() => _weeklyView = value.first),
              ),
              const SizedBox(height: AppConstants.spacingSm),
              SizedBox(
                height: 70,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _weeklyView ? 7 : 14,
                  separatorBuilder: (_, _) =>
                      const SizedBox(width: AppConstants.spacingXs),
                  itemBuilder: (context, index) {
                    final start = _weeklyView
                        ? _weekStart
                        : _dayOnly(DateTime.now())
                              .subtract(const Duration(days: 3));
                    final day = start.add(Duration(days: index));
                    final selected = _dayOnly(day) == _dayOnly(_selectedDay);
                    final hasSchedule = widget.scheduleProvider.schedules.any((
                      schedule,
                    ) {
                      final scheduled = _dayOnly(schedule.scheduledStart);
                      return scheduled == _dayOnly(day) &&
                          schedule.status != 'cancelled';
                    });
                    return InkWell(
                      onTap: () => setState(() => _selectedDay = day),
                      borderRadius: BorderRadius.circular(
                        AppConstants.radiusMd,
                      ),
                      child: Container(
                        width: 54,
                        padding: const EdgeInsets.symmetric(
                          vertical: AppConstants.spacingSm,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? Theme.of(context).colorScheme.primaryContainer
                              : Theme.of(context).colorScheme.surface,
                          borderRadius: BorderRadius.circular(
                            AppConstants.radiusMd,
                          ),
                          border: Border.all(
                            color: selected
                                ? Theme.of(context).colorScheme.primary
                                : Theme.of(context).colorScheme.outlineVariant,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              const [
                                'Mon',
                                'Tue',
                                'Wed',
                                'Thu',
                                'Fri',
                                'Sat',
                                'Sun',
                              ][day.weekday - 1],
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                            Text(
                              day.day.toString(),
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            if (hasSchedule)
                              Container(
                                width: 5,
                                height: 5,
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.primary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: visible.isEmpty
              ? const AppEmptyState(
                  title: 'No feeding schedules',
                  description: 'Choose another date or create a schedule.',
                  icon: Icons.event_available_outlined,
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                    AppConstants.spacingMd,
                    0,
                    AppConstants.spacingMd,
                    AppConstants.spacingMd,
                  ),
                  itemCount: visible.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppConstants.spacingSm),
                  itemBuilder: (context, index) => _ScheduleCard(
                    schedule: visible[index],
                    isAdmin: _isAdmin,
                    onEdit: () => _openForm(visible[index]),
                    onCancel: () => _cancel(visible[index]),
                  ),
                ),
        ),
      ],
    );
  }
}

class _ScheduleCard extends StatelessWidget {
  const _ScheduleCard({
    required this.schedule,
    required this.isAdmin,
    required this.onEdit,
    required this.onCancel,
  });

  final FeedingScheduleView schedule;
  final bool isAdmin;
  final VoidCallback onEdit;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            schedule.feedingPointName,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppConstants.spacingXs),
          Text(schedule.feedingPointAddress),
          const SizedBox(height: AppConstants.spacingSm),
          Text(
            '${_formatTime(schedule.scheduledStart)} - '
            '${_formatTime(schedule.scheduledEnd)}',
          ),
          const SizedBox(height: AppConstants.spacingXs),
          Text('Frequency: ${schedule.frequency} · Status: ${schedule.status}'),
          if (schedule.assignedVolunteerNames.isNotEmpty) ...[
            const SizedBox(height: AppConstants.spacingXs),
            Text('Volunteers: ${schedule.assignedVolunteerNames.join(', ')}'),
          ],
          if (schedule.notes case final notes?) ...[
            const SizedBox(height: AppConstants.spacingXs),
            Text(notes),
          ],
          if (isAdmin) ...[
            const SizedBox(height: AppConstants.spacingSm),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit'),
                ),
                const SizedBox(width: AppConstants.spacingSm),
                TextButton.icon(
                  onPressed: onCancel,
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('Cancel'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ScheduleForm extends StatefulWidget {
  const _ScheduleForm({
    required this.scheduleProvider,
    required this.admin,
    required this.initialDay,
    required this.onSaved,
    this.existing,
  });

  final ScheduleProvider scheduleProvider;
  final AuthUser admin;
  final DateTime initialDay;
  final VoidCallback onSaved;
  final FeedingScheduleView? existing;

  @override
  State<_ScheduleForm> createState() => _ScheduleFormState();
}

class _ScheduleFormState extends State<_ScheduleForm> {
  final TextEditingController _notesController = TextEditingController();
  List<FeedingPointScheduleOption> _locations = const [];
  List<VolunteerScheduleOption> _volunteers = const [];
  String? _locationId;
  final Set<String> _selectedVolunteerIds = {};
  late DateTime _selectedDate;
  TimeOfDay _startTime = const TimeOfDay(hour: 8, minute: 0);
  TimeOfDay _endTime = const TimeOfDay(hour: 9, minute: 0);
  String _frequency = 'once';
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _selectedDate = existing == null
        ? widget.initialDay
        : existing.scheduledStart;
    if (existing != null) {
      _locationId = existing.feedingPointId;
      _notesController.text = existing.notes ?? '';
      _frequency = existing.frequency;
      _selectedVolunteerIds.addAll(existing.assignedVolunteerIds);
      _startTime = TimeOfDay.fromDateTime(existing.scheduledStart);
      _endTime = TimeOfDay.fromDateTime(existing.scheduledEnd);
    }
    unawaited(_loadOptions());
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadOptions() async {
    final locationResult = await widget.scheduleProvider.loadLocations(
      widget.admin,
    );
    final volunteerResult = await widget.scheduleProvider.loadActiveVolunteers(
      widget.admin,
    );
    if (!mounted) return;
    switch (locationResult) {
      case Success<List<FeedingPointScheduleOption>>(:final value):
        setState(() => _locations = value);
      case Failure<List<FeedingPointScheduleOption>>(:final error):
        setState(() => _error = error.message);
    }
    switch (volunteerResult) {
      case Success<List<VolunteerScheduleOption>>(:final value):
        setState(() => _volunteers = value);
      case Failure<List<VolunteerScheduleOption>>(:final error):
        setState(() => _error = error.message);
    }
    setState(() => _loading = false);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate.isBefore(DateTime.now())
          ? DateTime.now()
          : _selectedDate,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  Future<void> _pickTime(bool start) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: start ? _startTime : _endTime,
    );
    if (picked == null) return;
    setState(() {
      if (start) {
        _startTime = picked;
      } else {
        _endTime = picked;
      }
    });
  }

  DateTime get _startDateTime => DateTime(
    _selectedDate.year,
    _selectedDate.month,
    _selectedDate.day,
    _startTime.hour,
    _startTime.minute,
  );

  DateTime get _endDateTime => DateTime(
    _selectedDate.year,
    _selectedDate.month,
    _selectedDate.day,
    _endTime.hour,
    _endTime.minute,
  );

  Future<void> _save() async {
    if (_locationId == null) {
      setState(() => _error = 'Select a feeding location.');
      return;
    }
    if (!_endDateTime.isAfter(_startDateTime)) {
      setState(() => _error = 'End time must be after start time.');
      return;
    }
    if (_startDateTime.isBefore(DateTime.now())) {
      setState(() => _error = 'Schedule date and time cannot be in the past.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final existing = widget.existing;
    final result = existing == null
        ? await widget.scheduleProvider.create(
            admin: widget.admin,
            feedingPointId: _locationId!,
            start: _startDateTime,
            end: _endDateTime,
            frequency: _frequency,
            volunteerIds: _selectedVolunteerIds.toList(growable: false),
            notes: _notesController.text,
          )
        : await widget.scheduleProvider.update(
            admin: widget.admin,
            scheduleId: existing.id,
            feedingPointId: _locationId!,
            start: _startDateTime,
            end: _endDateTime,
            frequency: _frequency,
            volunteerIds: _selectedVolunteerIds.toList(growable: false),
            notes: _notesController.text,
          );
    if (!mounted) return;
    setState(() => _saving = false);
    switch (result) {
      case Success():
        widget.onSaved();
        Navigator.pop(context);
      case Failure(:final error):
        setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppConstants.spacingLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.existing == null
                ? 'Create feeding schedule'
                : 'Edit feeding schedule',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: AppConstants.spacingMd),
          if (_loading)
            const Center(child: CircularProgressIndicator())
          else ...[
            DropdownButtonFormField<String>(
              initialValue: _locationId,
              decoration: const InputDecoration(labelText: 'Feeding location'),
              items: [
                for (final location in _locations)
                  DropdownMenuItem(
                    value: location.id,
                    child: Text(location.name),
                  ),
              ],
              onChanged: (value) => setState(() => _locationId = value),
            ),
            const SizedBox(height: AppConstants.spacingMd),
            OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(Icons.calendar_month_outlined),
              label: Text(_formatDate(_selectedDate)),
            ),
            const SizedBox(height: AppConstants.spacingSm),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _pickTime(true),
                    child: Text('Start ${_startTime.format(context)}'),
                  ),
                ),
                const SizedBox(width: AppConstants.spacingSm),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _pickTime(false),
                    child: Text('End ${_endTime.format(context)}'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppConstants.spacingMd),
            DropdownButtonFormField<String>(
              initialValue: _frequency,
              decoration: const InputDecoration(labelText: 'Frequency'),
              items: const [
                DropdownMenuItem(value: 'once', child: Text('One time')),
                DropdownMenuItem(value: 'daily', child: Text('Daily')),
                DropdownMenuItem(value: 'weekly', child: Text('Weekly')),
              ],
              onChanged: (value) =>
                  setState(() => _frequency = value ?? 'once'),
            ),
            const SizedBox(height: AppConstants.spacingMd),
            Text(
              'Assign volunteers',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            if (_volunteers.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: AppConstants.spacingSm),
                child: Text('No active volunteers available.'),
              )
            else
              for (final volunteer in _volunteers)
                CheckboxListTile(
                  value: _selectedVolunteerIds.contains(volunteer.id),
                  contentPadding: EdgeInsets.zero,
                  title: Text(volunteer.name),
                  subtitle: Text(volunteer.email),
                  onChanged: (selected) {
                    setState(() {
                      if (selected == true) {
                        _selectedVolunteerIds.add(volunteer.id);
                      } else {
                        _selectedVolunteerIds.remove(volunteer.id);
                      }
                    });
                  },
                ),
            TextField(
              controller: _notesController,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Notes (optional)'),
            ),
            if (_error != null) ...[
              const SizedBox(height: AppConstants.spacingSm),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: AppConstants.spacingMd),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(
                widget.existing == null ? 'Create schedule' : 'Save changes',
              ),
            ),
          ],
        ],
      ),
    );
  }
}

String _formatDate(DateTime value) {
  final local = value.toLocal();
  const names = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${names[local.month - 1]} ${local.day}, ${local.year}';
}

String _formatTime(DateTime value) {
  final local = value.toLocal();
  final hour = local.hour == 0
      ? 12
      : local.hour > 12
      ? local.hour - 12
      : local.hour;
  final minute = local.minute.toString().padLeft(2, '0');
  final suffix = local.hour >= 12 ? 'PM' : 'AM';
  return '$hour:$minute $suffix';
}
