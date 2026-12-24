import 'package:material_ui/material_ui.dart';
import 'package:strayspark/constants/app_constants.dart';
import 'package:strayspark/models/user_role.dart';
import 'package:strayspark/widgets/auth/auth_page.dart';
import 'package:strayspark/widgets/auth/auth_submit_button.dart';
import 'package:strayspark/widgets/app_card.dart';

class RoleSelectionScreen extends StatefulWidget {
  const RoleSelectionScreen({super.key});

  @override
  State<RoleSelectionScreen> createState() => _RoleSelectionScreenState();
}

class _RoleSelectionScreenState extends State<RoleSelectionScreen> {
  UserRole? _selectedRole;

  @override
  Widget build(BuildContext context) {
    return AuthPage(
      title: 'How would you like to help?',
      description: 'Choose the role that best describes how you’ll take part.',
      children: [
        for (final role in UserRole.values) ...[
          _RoleOption(
            role: role,
            selected: role == _selectedRole,
            onTap: () => setState(() => _selectedRole = role),
          ),
          const SizedBox(height: AppConstants.spacingSm),
        ],
        const SizedBox(height: AppConstants.spacingMd),
        AuthSubmitButton(
          label: 'Continue',
          icon: Icons.arrow_forward_rounded,
          onPressed: _selectedRole == null
              ? null
              : () => Navigator.of(context).pop(_selectedRole),
        ),
      ],
    );
  }
}

class _RoleOption extends StatelessWidget {
  const _RoleOption({
    required this.role,
    required this.selected,
    required this.onTap,
  });

  final UserRole role;
  final bool selected;
  final VoidCallback onTap;

  IconData get _icon => switch (role) {
    UserRole.volunteer => Icons.volunteer_activism_rounded,
    UserRole.communityMember => Icons.people_alt_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Semantics(
      button: true,
      selected: selected,
      label: '${role.label}. ${role.description}',
      child: AppCard(
        padding: const EdgeInsets.all(AppConstants.spacingMd),
        color: selected ? colorScheme.primaryContainer : null,
        borderSide: BorderSide(
          color: selected ? colorScheme.primary : colorScheme.outlineVariant,
          width: selected ? 1.5 : 1,
        ),
        onTap: onTap,
        child: Row(
          children: [
            Icon(
              _icon,
              color: selected
                  ? colorScheme.primary
                  : colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: AppConstants.spacingMd),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    role.label,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: AppConstants.spacingXs),
                  Text(
                    role.description,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppConstants.spacingSm),
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: selected
                  ? colorScheme.primary
                  : colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
