import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as path;
import 'package:strayspark/constants/app_constants.dart';
import 'package:strayspark/core/result/result.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/profile_activity.dart';
import 'package:strayspark/providers/auth_provider.dart';
import 'package:strayspark/providers/profile_provider.dart';
import 'package:strayspark/utils/validators.dart';
import 'package:strayspark/widgets/app_button.dart';
import 'package:strayspark/widgets/app_card.dart';
import 'package:strayspark/widgets/app_error_state.dart';
import 'package:strayspark/widgets/app_loading_indicator.dart';
import 'package:strayspark/widgets/auth/auth_text_field.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.authProvider,
    required this.profileProvider,
    required this.onLogout,
    this.imagePicker,
  });

  final AuthProvider authProvider;
  final ProfileProvider profileProvider;
  final Future<void> Function() onLogout;
  final ImagePicker? imagePicker;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  bool _isEditing = false;
  bool _isSaving = false;
  bool _isUploadingPhoto = false;
  String? _photoError;

  @override
  void initState() {
    super.initState();
    unawaited(_loadProfile());
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    final session = widget.authProvider.session;
    if (session == null) return;
    final result = await widget.profileProvider.loadProfile(session);
    if (!mounted) return;
    switch (result) {
      case Success<ProfileOverview>(:final value):
        _nameController.text = value.user.fullName;
        _phoneController.text = value.user.phoneNumber;
        _addressController.text = value.user.address;
        if (value.user.hasProfilePhoto) {
          final photoResult = await widget.profileProvider.loadProfilePhoto(
            session.accessToken,
          );
          if (!mounted) return;
          if (photoResult case Failure<Uint8List?>(:final error)) {
            setState(() => _photoError = error.message);
          }
        }
      case Failure<ProfileOverview>():
        break;
    }
  }

  Future<void> _saveProfile() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final session = widget.authProvider.session;
    if (session == null) return;

    setState(() => _isSaving = true);
    final result = await widget.profileProvider.updateProfile(
      token: session.accessToken,
      fullName: _nameController.text.trim(),
      phoneNumber: _phoneController.text.trim(),
      address: _addressController.text.trim(),
    );
    if (!mounted) return;
    setState(() => _isSaving = false);
    switch (result) {
      case Success<AuthUser>(:final value):
        widget.authProvider.updateCurrentUser(value);
        setState(() => _isEditing = false);
        _showMessage('Profile updated.');
      case Failure<AuthUser>(:final error):
        _showMessage(error.message);
    }
  }

  Future<void> _selectProfilePhoto() async {
    final session = widget.authProvider.session;
    if (session == null) return;
    XFile? image;
    try {
      image = await (widget.imagePicker ?? ImagePicker()).pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
    } on PlatformException {
      if (mounted) _showMessage('Unable to open the photo picker.');
      return;
    }
    if (image == null || !mounted) return;

    final contentType = _imageContentType(image);
    if (contentType == null) {
      _showMessage('Choose a JPEG, PNG, or WebP image.');
      return;
    }

    late final Uint8List bytes;
    try {
      bytes = await image.readAsBytes();
    } on FileSystemException {
      if (mounted) _showMessage('Unable to read the selected photo.');
      return;
    } on PlatformException {
      if (mounted) _showMessage('Unable to read the selected photo.');
      return;
    }
    if (bytes.length > 4 * 1024 * 1024) {
      _showMessage('Profile photos must be 4 MB or smaller.');
      return;
    }

    setState(() {
      _isUploadingPhoto = true;
      _photoError = null;
    });
    final result = await widget.profileProvider.uploadProfilePhoto(
      token: session.accessToken,
      bytes: bytes,
      contentType: contentType,
    );
    if (!mounted) return;
    setState(() => _isUploadingPhoto = false);
    switch (result) {
      case Success<AuthUser>(:final value):
        widget.authProvider.updateCurrentUser(value);
        _showMessage('Profile photo updated.');
      case Failure<AuthUser>(:final error):
        _showMessage(error.message);
    }
  }

  String? _imageContentType(XFile image) {
    final type = image.mimeType?.split(';').first.toLowerCase();
    if (type == 'image/jpeg' || type == 'image/png' || type == 'image/webp') {
      return type;
    }
    return switch (path.extension(image.path).toLowerCase()) {
      '.jpg' || '.jpeg' => 'image/jpeg',
      '.png' => 'image/png',
      '.webp' => 'image/webp',
      _ => null,
    };
  }

  void _startEditing(AuthUser user) {
    _nameController.text = user.fullName;
    _phoneController.text = user.phoneNumber;
    _addressController.text = user.address;
    setState(() => _isEditing = true);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.profileProvider,
      builder: (context, _) {
        final overview = widget.profileProvider.overview;
        if (overview == null) {
          if (widget.profileProvider.hasError) {
            return AppErrorState(
              title: 'Unable to load your profile',
              message: widget.profileProvider.error!.message,
              onRetry: () => unawaited(_loadProfile()),
            );
          }
          return const AppLoadingIndicator(message: 'Loading your profile');
        }
        return _buildProfile(context, overview);
      },
    );
  }

  Widget _buildProfile(BuildContext context, ProfileOverview overview) {
    final theme = Theme.of(context);
    final user = overview.user;
    final photo = widget.profileProvider.photoBytes;

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: AppConstants.spacingLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Your profile', style: theme.textTheme.headlineSmall),
          const SizedBox(height: AppConstants.spacingMd),
          AppCard(
            child: Row(
              children: [
                CircleAvatar(
                  radius: 38,
                  backgroundColor: Theme.of(context)
                      .colorScheme
                      .primaryContainer,
                  foregroundImage: photo == null ? null : MemoryImage(photo),
                  child: photo == null
                      ? Text(
                          _initials(user.fullName),
                          style: theme.textTheme.titleLarge,
                        )
                      : null,
                ),
                const SizedBox(width: AppConstants.spacingMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user.fullName, style: theme.textTheme.titleLarge),
                      const SizedBox(height: AppConstants.spacingXs),
                      Text(user.role.label),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Change profile photo',
                  onPressed: _isUploadingPhoto ? null : _selectProfilePhoto,
                  icon: _isUploadingPhoto
                      ? const SizedBox.square(
                          dimension: AppConstants.iconSizeSm,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.photo_camera_outlined),
                ),
              ],
            ),
          ),
          if (_photoError case final error?) ...[
            const SizedBox(height: AppConstants.spacingXs),
            Text(
              error,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ],
          const SizedBox(height: AppConstants.spacingMd),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Personal information',
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    if (!_isEditing)
                      TextButton.icon(
                        onPressed: () => _startEditing(user),
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Edit'),
                      ),
                  ],
                ),
                const SizedBox(height: AppConstants.spacingSm),
                Text('Email', style: theme.textTheme.labelMedium),
                Text(user.email, style: theme.textTheme.bodyLarge),
                const SizedBox(height: AppConstants.spacingMd),
                if (_isEditing)
                  Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AuthTextField(
                          label: 'Full name',
                          icon: Icons.person_outline_rounded,
                          controller: _nameController,
                          validator: (value) =>
                              Validators.isNotBlank(value) &&
                                  value!.trim().length <= 120
                              ? null
                              : 'Enter a name of no more than 120 characters.',
                        ),
                        const SizedBox(height: AppConstants.spacingMd),
                        AuthTextField(
                          label: 'Phone number',
                          icon: Icons.phone_outlined,
                          keyboardType: TextInputType.phone,
                          controller: _phoneController,
                          validator: (value) =>
                              Validators.isValidPhoneNumber(value)
                              ? null
                              : 'Enter a valid phone number.',
                        ),
                        const SizedBox(height: AppConstants.spacingMd),
                        AuthTextField(
                          label: 'Address',
                          icon: Icons.location_on_outlined,
                          controller: _addressController,
                          maxLines: 3,
                          validator: (value) => (value?.length ?? 0) <= 500
                              ? null
                              : 'Address must be no more than 500 characters.',
                        ),
                        const SizedBox(height: AppConstants.spacingMd),
                        Wrap(
                          alignment: WrapAlignment.end,
                          spacing: AppConstants.spacingSm,
                          children: [
                            AppButton(
                              label: 'Cancel',
                              variant: AppButtonVariant.outlined,
                              onPressed: _isSaving
                                  ? null
                                  : () => setState(() => _isEditing = false),
                            ),
                            AppButton(
                              label: 'Save changes',
                              icon: Icons.check_rounded,
                              isLoading: _isSaving,
                              onPressed: _isSaving ? null : _saveProfile,
                            ),
                          ],
                        ),
                      ],
                    ),
                  )
                else ...[
                  Text('Phone number', style: theme.textTheme.labelMedium),
                  Text(user.phoneNumber, style: theme.textTheme.bodyLarge),
                  const SizedBox(height: AppConstants.spacingMd),
                  Text('Address', style: theme.textTheme.labelMedium),
                  Text(
                    user.address.isEmpty ? 'No address added' : user.address,
                    style: theme.textTheme.bodyLarge,
                  ),
                ],
              ],
            ),
          ),
          if (overview.volunteerActivity case final activity?) ...[
            const SizedBox(height: AppConstants.spacingMd),
            _VolunteerActivityCard(activity: activity),
          ],
          const SizedBox(height: AppConstants.spacingMd),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Account settings', style: theme.textTheme.titleMedium),
                const SizedBox(height: AppConstants.spacingSm),
                _AccountSettingRow(
                  icon: Icons.badge_outlined,
                  label: 'Assigned role',
                  value: user.role.label,
                ),
                const Divider(height: AppConstants.spacingLg),
                _AccountSettingRow(
                  icon: Icons.verified_user_outlined,
                  label: 'Account status',
                  value: _formatStatus(user.status),
                ),
                const SizedBox(height: AppConstants.spacingMd),
                AppButton(
                  label: 'Sign out',
                  icon: Icons.logout_rounded,
                  variant: AppButtonVariant.outlined,
                  onPressed: () => unawaited(widget.onLogout()),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VolunteerActivityCard extends StatelessWidget {
  const _VolunteerActivityCard({required this.activity});

  final VolunteerActivitySummary activity;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Volunteer activity', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppConstants.spacingMd),
          Row(
            children: [
              Expanded(
                child: _ActivityMetric(
                  label: 'Assigned duties',
                  value: activity.totalAssignments,
                ),
              ),
              const SizedBox(width: AppConstants.spacingSm),
              Expanded(
                child: _ActivityMetric(
                  label: 'Completed duties',
                  value: activity.completedDuties,
                ),
              ),
            ],
          ),
          if (!activity.isLinkedToLocalData) ...[
            const SizedBox(height: AppConstants.spacingMd),
            Text(
              'No matching volunteer record is stored on this device yet. '
              'Activity will appear when local duties are linked to your '
              'account email.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ] else if (activity.recentActivity.isNotEmpty) ...[
            const SizedBox(height: AppConstants.spacingLg),
            Text('Recent duties', style: theme.textTheme.titleSmall),
            const SizedBox(height: AppConstants.spacingSm),
            for (var index = 0; index < activity.recentActivity.length; index++)
              _ActivityEntry(
                entry: activity.recentActivity[index],
                showDivider: index < activity.recentActivity.length - 1,
              ),
          ] else ...[
            const SizedBox(height: AppConstants.spacingMd),
            const Text('No feeding duties have been recorded yet.'),
          ],
        ],
      ),
    );
  }
}

class _ActivityMetric extends StatelessWidget {
  const _ActivityMetric({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppConstants.spacingMd),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppConstants.radiusMd),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$value',
            style: theme.textTheme.headlineSmall?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(label, style: theme.textTheme.labelMedium),
        ],
      ),
    );
  }
}

class _ActivityEntry extends StatelessWidget {
  const _ActivityEntry({required this.entry, required this.showDivider});

  final VolunteerActivityEntry entry;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppConstants.spacingSm),
          child: Row(
            children: [
              Icon(
                entry.isCompleted
                    ? Icons.check_circle_outline_rounded
                    : Icons.schedule_rounded,
                color: entry.isCompleted
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: AppConstants.spacingSm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(entry.feedingPointName),
                    Text(
                      MaterialLocalizations.of(context)
                          .formatMediumDate(entry.activityAt.toLocal()),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                _formatStatus(entry.status),
                style: theme.textTheme.labelSmall,
              ),
            ],
          ),
        ),
        if (showDivider) const Divider(height: 1),
      ],
    );
  }
}

class _AccountSettingRow extends StatelessWidget {
  const _AccountSettingRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, color: theme.colorScheme.primary),
        const SizedBox(width: AppConstants.spacingSm),
        Expanded(child: Text(label)),
        Text(value, style: theme.textTheme.labelLarge),
      ],
    );
  }
}

String _initials(String fullName) {
  final words = fullName.trim().split(RegExp(r'\s+'));
  return words
      .take(2)
      .map((word) => word.characters.first)
      .join()
      .toUpperCase();
}

String _formatStatus(String status) {
  final words = status.replaceAll('_', ' ').split(' ');
  return words
      .map(
        (word) => word.isEmpty
            ? word
            : '${word[0].toUpperCase()}${word.substring(1)}',
      )
      .join(' ');
}
