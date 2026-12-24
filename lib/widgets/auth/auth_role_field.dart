import 'package:material_ui/material_ui.dart';
import 'package:strayspark/constants/app_constants.dart';
import 'package:strayspark/models/user_role.dart';
import 'package:strayspark/routes/app_routes.dart';

/// Registration field that opens the shared role selection screen.
class AuthRoleField extends StatelessWidget {
  const AuthRoleField({super.key, this.fieldKey});

  final GlobalKey<FormFieldState<UserRole>>? fieldKey;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return FormField<UserRole>(
      key: fieldKey,
      validator: (role) => role == null ? 'Choose your role.' : null,
      builder: (field) {
        return Semantics(
          button: true,
          label: field.value?.label ?? 'Choose your role',
          child: InkWell(
            borderRadius: BorderRadius.circular(AppConstants.radiusMd),
            onTap: () async {
              final role = await Navigator.of(context)
                  .pushNamed<UserRole>(AppRoutes.roleSelection);
              if (role != null && field.mounted) field.didChange(role);
            },
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: 'User role',
                errorText: field.errorText,
                prefixIcon: const Icon(Icons.groups_rounded),
                suffixIcon: const Icon(Icons.arrow_drop_down_rounded),
              ),
              isEmpty: field.value == null,
              child: Text(
                field.value?.label ?? 'Choose a role',
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: field.value == null
                      ? colorScheme.onSurfaceVariant
                      : colorScheme.onSurface,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
