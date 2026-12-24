import 'package:material_ui/material_ui.dart';
import 'package:strayspark/constants/app_constants.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/routes/app_routes.dart';
import 'package:strayspark/widgets/app_card.dart';
import 'package:strayspark/widgets/app_scaffold.dart';

class DashboardRoleSelectionScreen extends StatelessWidget {
  const DashboardRoleSelectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return AppScaffold(
      title: 'Dashboard interfaces',
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Choose an interface',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppConstants.spacingSm),
            Text(
              'Preview navigation for each community role. Account permissions '
              'and live services are not connected yet.',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppConstants.spacingLg),
            for (final role in DashboardRole.values) ...[
              AppCard(
                onTap: () =>
                    Navigator.of(context)
                        .pushReplacementNamed(AppRoutes.dashboardFor(role)),
                child: Row(
                  children: [
                    Icon(
                      _iconFor(role),
                      size: AppConstants.iconSizeLg,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: AppConstants.spacingMd),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(role.label, style: theme.textTheme.titleMedium),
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
                      Icons.arrow_forward_rounded,
                      color: colorScheme.primary,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppConstants.spacingMd),
            ],
          ],
        ),
      ),
    );
  }

  IconData _iconFor(DashboardRole role) => switch (role) {
    DashboardRole.administrator => Icons.admin_panel_settings_rounded,
    DashboardRole.volunteer => Icons.volunteer_activism_rounded,
    DashboardRole.communityMember => Icons.people_alt_rounded,
  };
}
