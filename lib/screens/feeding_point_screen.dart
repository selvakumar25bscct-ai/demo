import 'dart:async';

import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strayspark/constants/app_constants.dart';
import 'package:strayspark/core/result/result.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/models/feeding_point_model.dart';
import 'package:strayspark/providers/auth_provider.dart';
import 'package:strayspark/providers/feeding_point_provider.dart';
import 'package:strayspark/routes/app_routes.dart';
import 'package:strayspark/widgets/app_button.dart';
import 'package:strayspark/widgets/app_card.dart';
import 'package:strayspark/widgets/app_empty_state.dart';
import 'package:strayspark/widgets/app_error_state.dart';
import 'package:strayspark/widgets/app_loading_indicator.dart';

class FeedingPointScreen extends StatefulWidget {
  const FeedingPointScreen({
    super.key,
    required this.authProvider,
    required this.feedingPointProvider,
    this.showScaffold = true,
  });

  final AuthProvider authProvider;
  final FeedingPointProvider feedingPointProvider;
  final bool showScaffold;

  @override
  State<FeedingPointScreen> createState() => _FeedingPointScreenState();
}

class _FeedingPointScreenState extends State<FeedingPointScreen> {
  String _adminFilter = 'all';

  bool get _isAdmin =>
      widget.authProvider.currentUser?.role == DashboardRole.administrator;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final user = widget.authProvider.currentUser;
    if (user == null) return;
    if (_isAdmin) {
      await widget.feedingPointProvider.loadAllForAdmin(user);
    } else {
      await widget.feedingPointProvider.loadForUser(user);
    }
  }

  @override
  Widget build(BuildContext context) {
    final content = AnimatedBuilder(
      animation: widget.feedingPointProvider,
      builder: (context, _) => _buildContent(context),
    );
    if (!widget.showScaffold) {
      return content;
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Feeding point registrations')),
      body: SafeArea(child: content),
    );
  }

  Widget _buildContent(BuildContext context) {
    final user = widget.authProvider.currentUser;
    if (user == null) {
      return const AppEmptyState(
        title: 'Sign in to register a feeding point',
        description:
            'Your submissions and approval status are tied to your account.',
        icon: Icons.lock_outline_rounded,
      );
    }
    if (widget.feedingPointProvider.isLoading &&
        widget.feedingPointProvider.feedingPoints.isEmpty) {
      return const AppLoadingIndicator(message: 'Loading your feeding points');
    }
    if (widget.feedingPointProvider.hasError &&
        widget.feedingPointProvider.feedingPoints.isEmpty) {
      return AppErrorState(
        title: 'Unable to load feeding points',
        message: widget.feedingPointProvider.error!.message,
        onRetry: () => unawaited(_load()),
      );
    }

    final allPoints = widget.feedingPointProvider.feedingPoints;
    final points = _isAdmin && _adminFilter != 'all'
        ? allPoints
              .where((point) => point.registrationStatus == _adminFilter)
              .toList(growable: false)
        : allPoints;
    final pendingCount = allPoints
        .where((point) => point.registrationStatus == 'pending')
        .length;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppConstants.spacingMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Feeding points',
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppConstants.spacingXs),
          Text(
            'Register a location for review and keep its care details up to date.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppConstants.spacingMd),
          AppButton(
            label: 'Add feeding point',
            icon: Icons.add_location_alt_rounded,
            expanded: true,
            onPressed: () => _openForm(user),
          ),
          const SizedBox(height: AppConstants.spacingMd),
          AppButton(
            label: 'Explore approved feeding map',
            icon: Icons.map_rounded,
            expanded: true,
            onPressed: () =>
                Navigator.of(context).pushNamed(AppRoutes.feedingMap),
          ),
          const SizedBox(height: AppConstants.spacingMd),
          AppCard(
            child: Row(
              children: [
                Icon(
                  Icons.pending_actions_rounded,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: AppConstants.spacingSm),
                Expanded(
                  child: Text(
                    '${allPoints.length} registered · $pendingCount awaiting approval',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh registrations',
                  onPressed: () => unawaited(_load()),
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppConstants.spacingMd),
          if (_isAdmin) ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final filter in const [
                    ('all', 'All'),
                    ('pending', 'Pending'),
                    ('approved', 'Approved'),
                    ('rejected', 'Rejected'),
                  ]) ...[
                    FilterChip(
                      label: Text(filter.$2),
                      selected: _adminFilter == filter.$1,
                      onSelected: (_) =>
                          setState(() => _adminFilter = filter.$1),
                    ),
                    const SizedBox(width: AppConstants.spacingSm),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppConstants.spacingMd),
          ],
          if (widget.feedingPointProvider.hasError) ...[
            Text(
              widget.feedingPointProvider.error!.message,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            const SizedBox(height: AppConstants.spacingMd),
          ],
          if (points.isEmpty)
            const AppEmptyState(
              title: 'No feeding points yet',
              description: 'Add a location to submit its animal-care needs for approval.',
              icon: Icons.location_on_outlined,
            )
          else
            for (final point in points) ...[
              _FeedingPointCard(
                point: point,
                isAdmin: _isAdmin,
                onTap: () => _showDetails(point, user),
                onEdit: () => _openForm(user, point),
                onApprove: () => _reviewPoint(user, point, approve: true),
                onReject: () => _openRejectPointDialog(user, point),
              ),
              const SizedBox(height: AppConstants.spacingMd),
            ],
        ],
      ),
    );
  }

  Future<void> _openForm(AuthUser user, [FeedingPointModel? point]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: _FeedingPointForm(
          existing: point,
          onSave: (item) => widget.feedingPointProvider.saveForUser(user, item),
        ),
      ),
    );
    if (!mounted || saved != true) return;
    _showMessage(
      point == null
          ? 'Feeding point submitted for approval.'
          : 'Feeding point updated and submitted for approval.',
    );
  }

  Future<void> _showDetails(FeedingPointModel point, AuthUser user) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => _FeedingPointDetails(
        point: point,
        onEdit: () {
          Navigator.of(context).pop();
          unawaited(_openForm(user, point));
        },
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _reviewPoint(
    AuthUser admin,
    FeedingPointModel point, {
    required bool approve,
    String? reason,
  }) async {
    final result = await widget.feedingPointProvider.reviewFeedingPoint(
      admin: admin,
      feedingPointId: point.id,
      approve: approve,
      reason: reason,
    );
    if (!mounted) return;
    result.fold(
      onSuccess: (_) => _showMessage(
        approve
            ? '"${point.name}" approved and added to the map.'
            : '"${point.name}" rejected.',
      ),
      onFailure: (error) => _showMessage(error.message),
    );
  }

  Future<void> _openRejectPointDialog(
    AuthUser admin,
    FeedingPointModel point,
  ) async {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Reject "${point.name}"'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Rejection reason',
              hintText: 'Explain what needs to be corrected.',
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Please provide a reason.'
                : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.of(dialogContext).pop(true);
              }
            },
            child: const Text('Reject'),
          ),
        ],
      ),
    );
    final reason = controller.text.trim();
    controller.dispose();
    if (confirmed != true || !mounted) return;
    await _reviewPoint(admin, point, approve: false, reason: reason);
  }
}

class _FeedingPointCard extends StatelessWidget {
  const _FeedingPointCard({
    required this.point,
    required this.isAdmin,
    required this.onTap,
    required this.onEdit,
    required this.onApprove,
    required this.onReject,
  });

  final FeedingPointModel point;
  final bool isAdmin;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return AppCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppConstants.radiusLg),
        child: Padding(
          padding: const EdgeInsets.all(AppConstants.spacingMd),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _PhotoThumbnail(bytes: point.locationPhoto, size: 58),
              const SizedBox(width: AppConstants.spacingMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      point.name,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppConstants.spacingXs),
                    Text(
                      point.address,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: AppConstants.spacingXs),
                    Text(
                      '${point.animalType} · about ${point.animalCount} animals',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: AppConstants.spacingSm),
                    _StatusChip(status: point.registrationStatus),
                    if (point.reviewNote != null &&
                        point.reviewNote!.isNotEmpty) ...[
                      const SizedBox(height: AppConstants.spacingXs),
                      Text(
                        'Review note: ${point.reviewNote}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colorScheme.error,
                        ),
                      ),
                    ],
                    if (isAdmin && point.registrationStatus != 'approved') ...[
                      const SizedBox(height: AppConstants.spacingSm),
                      Wrap(
                        spacing: AppConstants.spacingSm,
                        runSpacing: AppConstants.spacingXs,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: onApprove,
                            icon: const Icon(Icons.check_rounded, size: 18),
                            label: const Text('Approve'),
                          ),
                          if (point.registrationStatus != 'rejected')
                            OutlinedButton.icon(
                              onPressed: onReject,
                              icon: const Icon(Icons.close_rounded, size: 18),
                              label: const Text('Reject'),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Edit ${point.name}',
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeedingPointDetails extends StatelessWidget {
  const _FeedingPointDetails({required this.point, required this.onEdit});

  final FeedingPointModel point;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final coordinates = point.latitude == null
        ? 'Not provided'
        : '${point.latitude}, ${point.longitude}';
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppConstants.spacingLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(point.name, style: theme.textTheme.headlineSmall),
          const SizedBox(height: AppConstants.spacingSm),
          _StatusChip(status: point.registrationStatus),
          const SizedBox(height: AppConstants.spacingMd),
          if (point.locationPhoto case final photo?)
            ClipRRect(
              borderRadius: BorderRadius.circular(AppConstants.radiusMd),
              child: Image.memory(
                photo,
                height: 190,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => const SizedBox(
                  height: 100,
                  child: Center(child: Icon(Icons.broken_image_outlined)),
                ),
              ),
            ),
          _DetailLine(label: 'Address', value: point.address),
          _DetailLine(label: 'GPS coordinates', value: coordinates),
          _DetailLine(label: 'Animal type', value: point.animalType),
          _DetailLine(
            label: 'Approximate animal count',
            value: point.animalCount.toString(),
          ),
          _DetailLine(
            label: 'Feeding requirements',
            value: point.feedingRequirements,
          ),
          _DetailLine(
            label: 'Last fed',
            value: point.lastFedAt?.toLocal().toString() ?? 'Not recorded',
          ),
          if (point.description case final description?)
            _DetailLine(label: 'Description', value: description),
          if (point.rejectionReason case final reason?)
            _DetailLine(label: 'Rejection reason', value: reason),
          const SizedBox(height: AppConstants.spacingMd),
          AppButton(
            label: 'Edit and resubmit',
            icon: Icons.edit_outlined,
            expanded: true,
            onPressed: onEdit,
          ),
        ],
      ),
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppConstants.spacingMd),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: AppConstants.spacingXs),
        Text(value, style: Theme.of(context).textTheme.bodyMedium),
      ],
    ),
  );
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final (label, background, foreground) = switch (status) {
      'approved' => (
        'Approved',
        colorScheme.primaryContainer,
        colorScheme.onPrimaryContainer,
      ),
      'rejected' => (
        'Rejected',
        colorScheme.errorContainer,
        colorScheme.onErrorContainer,
      ),
      _ => (
        'Pending approval',
        colorScheme.secondaryContainer,
        colorScheme.onSecondaryContainer,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppConstants.spacingSm,
        vertical: AppConstants.spacingXs,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppConstants.radiusMd),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(color: foreground),
      ),
    );
  }
}

class _PhotoThumbnail extends StatelessWidget {
  const _PhotoThumbnail({required this.bytes, required this.size});

  final Uint8List? bytes;
  final double size;

  @override
  Widget build(BuildContext context) {
    final photo = bytes;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppConstants.radiusMd),
      child: SizedBox(
        width: size,
        height: size,
        child: photo == null
            ? ColoredBox(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: const Icon(Icons.location_on_outlined),
              )
            : Image.memory(photo, fit: BoxFit.cover),
      ),
    );
  }
}

class _FeedingPointForm extends StatefulWidget {
  const _FeedingPointForm({required this.onSave, this.existing});

  final FeedingPointModel? existing;
  final Future<Result<FeedingPointModel>> Function(FeedingPointModel item)
  onSave;

  @override
  State<_FeedingPointForm> createState() => _FeedingPointFormState();
}

class _FeedingPointFormState extends State<_FeedingPointForm> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController = TextEditingController(
    text: widget.existing?.name ?? '',
  );
  late final TextEditingController _addressController = TextEditingController(
    text: widget.existing?.address ?? '',
  );
  late final TextEditingController _latitudeController = TextEditingController(
    text: widget.existing?.latitude?.toString() ?? '',
  );
  late final TextEditingController _longitudeController = TextEditingController(
    text: widget.existing?.longitude?.toString() ?? '',
  );
  late final TextEditingController _countController = TextEditingController(
    text: widget.existing?.animalCount.toString() ?? '',
  );
  late final TextEditingController _requirementsController =
      TextEditingController(
        text: widget.existing?.feedingRequirements == 'Not recorded'
            ? ''
            : widget.existing?.feedingRequirements ?? '',
      );
  late final TextEditingController _descriptionController =
      TextEditingController(text: widget.existing?.description ?? '');

  String _animalType = FeedingPointModel.animalTypes.first;
  Uint8List? _photoBytes;
  bool _isSaving = false;
  bool _isGettingLocation = false;
  bool _isSelectingPhoto = false;

  @override
  void initState() {
    super.initState();
    _animalType =
        widget.existing?.animalType ?? FeedingPointModel.animalTypes.first;
    _photoBytes = widget.existing?.locationPhoto;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    _latitudeController.dispose();
    _longitudeController.dispose();
    _countController.dispose();
    _requirementsController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(
          AppConstants.spacingLg,
          AppConstants.spacingSm,
          AppConstants.spacingLg,
          AppConstants.spacingLg,
        ),
        children: [
          Text(
            widget.existing == null
                ? 'Register a feeding point'
                : 'Edit feeding point',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: AppConstants.spacingMd),
          TextFormField(
            controller: _nameController,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Feeding point name'),
            validator: _requiredValidator,
          ),
          const SizedBox(height: AppConstants.spacingMd),
          TextFormField(
            controller: _addressController,
            textCapitalization: TextCapitalization.sentences,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Address'),
            validator: _requiredValidator,
          ),
          const SizedBox(height: AppConstants.spacingMd),
          Text(
            'GPS coordinates (optional)',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: AppConstants.spacingXs),
          TextFormField(
            controller: _latitudeController,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
              signed: true,
            ),
            decoration: const InputDecoration(labelText: 'Latitude'),
            validator: (value) => _coordinateValidator(
              value,
              counterpart: _longitudeController.text,
              minimum: -90,
              maximum: 90,
            ),
          ),
          const SizedBox(height: AppConstants.spacingSm),
          TextFormField(
            controller: _longitudeController,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
              signed: true,
            ),
            decoration: const InputDecoration(labelText: 'Longitude'),
            validator: (value) => _coordinateValidator(
              value,
              counterpart: _latitudeController.text,
              minimum: -180,
              maximum: 180,
            ),
          ),
          const SizedBox(height: AppConstants.spacingSm),
          OutlinedButton.icon(
            onPressed: _isGettingLocation ? null : _captureLocation,
            icon: _isGettingLocation
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.my_location_rounded),
            label: const Text('Use current location'),
          ),
          const SizedBox(height: AppConstants.spacingMd),
          DropdownButtonFormField<String>(
            initialValue: _animalType,
            decoration: const InputDecoration(labelText: 'Animal type'),
            items: [
              for (final type in FeedingPointModel.animalTypes)
                DropdownMenuItem(value: type, child: Text(type)),
            ],
            onChanged: _isSaving
                ? null
                : (value) {
                    if (value != null) setState(() => _animalType = value);
                  },
          ),
          const SizedBox(height: AppConstants.spacingMd),
          TextFormField(
            controller: _countController,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: 'Approximate animal count',
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Enter an approximate animal count.';
              }
              if (int.tryParse(value.trim()) == null) {
                return 'Enter a whole number.';
              }
              return null;
            },
          ),
          const SizedBox(height: AppConstants.spacingMd),
          TextFormField(
            controller: _requirementsController,
            textCapitalization: TextCapitalization.sentences,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Feeding requirements',
              hintText: 'Food type, quantity, or special care needs',
            ),
            validator: _requiredValidator,
          ),
          const SizedBox(height: AppConstants.spacingMd),
          TextFormField(
            controller: _descriptionController,
            textCapitalization: TextCapitalization.sentences,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Description (optional)',
            ),
          ),
          const SizedBox(height: AppConstants.spacingMd),
          Text(
            'Location photograph (optional)',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: AppConstants.spacingSm),
          if (_photoBytes case final photo?)
            Stack(
              alignment: Alignment.topRight,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppConstants.radiusMd),
                  child: Image.memory(
                    photo,
                    width: double.infinity,
                    height: 180,
                    fit: BoxFit.cover,
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: 'Remove photo',
                  onPressed: _isSaving
                      ? null
                      : () => setState(() => _photoBytes = null),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            )
          else
            OutlinedButton.icon(
              onPressed: _isSelectingPhoto ? null : _selectPhoto,
              icon: _isSelectingPhoto
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.add_a_photo_outlined),
              label: const Text('Add location photograph'),
            ),
          const SizedBox(height: AppConstants.spacingLg),
          AppButton(
            label: widget.existing == null
                ? 'Submit for approval'
                : 'Save and resubmit',
            icon: Icons.send_rounded,
            expanded: true,
            isLoading: _isSaving,
            onPressed: _isSaving ? null : _save,
          ),
        ],
      ),
    );
  }

  String? _requiredValidator(String? value) =>
      value == null || value.trim().isEmpty ? 'This field is required.' : null;

  String? _coordinateValidator(
    String? value, {
    required String counterpart,
    required double minimum,
    required double maximum,
  }) {
    final text = value?.trim() ?? '';
    final otherText = counterpart.trim();
    if (text.isEmpty && otherText.isEmpty) return null;
    if (text.isEmpty) return 'Enter both coordinates.';
    final coordinate = double.tryParse(text);
    if (coordinate == null ||
        !coordinate.isFinite ||
        coordinate < minimum ||
        coordinate > maximum) {
      return 'Enter a value from $minimum to $maximum.';
    }
    return null;
  }

  Future<void> _captureLocation() async {
    setState(() => _isGettingLocation = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _showMessage('Turn on location services to capture GPS coordinates.');
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _showMessage('Location permission is needed to capture coordinates.');
        return;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      if (!mounted) return;
      _latitudeController.text = position.latitude.toStringAsFixed(6);
      _longitudeController.text = position.longitude.toStringAsFixed(6);
    } on LocationServiceDisabledException {
      _showMessage('Turn on location services to capture GPS coordinates.');
    } on PermissionDeniedException {
      _showMessage('Location permission is needed to capture coordinates.');
    } on TimeoutException {
      _showMessage('Unable to get a GPS fix. Please try again.');
    } on PlatformException {
      _showMessage('Unable to access the device location.');
    } finally {
      if (mounted) setState(() => _isGettingLocation = false);
    }
  }

  Future<void> _selectPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;

    setState(() => _isSelectingPhoto = true);
    try {
      final image = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1400,
        maxHeight: 1400,
        imageQuality: 80,
      );
      if (image == null) return;
      final bytes = await image.readAsBytes();
      if (bytes.length > 4 * 1024 * 1024) {
        _showMessage('Location photos must be 4 MB or smaller.');
        return;
      }
      if (mounted) setState(() => _photoBytes = bytes);
    } on PlatformException {
      _showMessage('Unable to open or read the selected photo.');
    } on Exception {
      _showMessage('Unable to read the selected photo.');
    } finally {
      if (mounted) setState(() => _isSelectingPhoto = false);
    }
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final existing = widget.existing;
    final item = FeedingPointModel(
      id: existing?.id ?? '',
      createdByUserId: existing?.createdByUserId ?? '',
      createdByAuthUserId: existing?.createdByAuthUserId,
      name: _nameController.text.trim(),
      address: _addressController.text.trim(),
      description: _descriptionController.text.trim().isEmpty
          ? null
          : _descriptionController.text.trim(),
      latitude: _latitudeController.text.trim().isEmpty
          ? null
          : double.parse(_latitudeController.text.trim()),
      longitude: _longitudeController.text.trim().isEmpty
          ? null
          : double.parse(_longitudeController.text.trim()),
      animalType: _animalType,
      animalCount: int.parse(_countController.text.trim()),
      feedingRequirements: _requirementsController.text.trim(),
      locationPhoto: _photoBytes,
      status: existing?.status ?? 'active',
    );

    setState(() => _isSaving = true);
    final result = await widget.onSave(item);
    if (!mounted) return;
    setState(() => _isSaving = false);
    switch (result) {
      case Success<FeedingPointModel>():
        Navigator.of(context).pop(true);
      case Failure<FeedingPointModel>(:final error):
        _showMessage(error.message);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}
