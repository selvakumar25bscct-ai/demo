import 'package:material_ui/material_ui.dart';
import 'package:strayspark/constants/app_constants.dart';
import 'package:strayspark/routes/app_routes.dart';
import 'package:strayspark/widgets/brand_mark.dart';
import 'package:strayspark/widgets/onboarding_illustration.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final horizontalPadding = MediaQuery.sizeOf(context).width < 360
        ? AppConstants.spacingMd
        : AppConstants.spacingLg;

    return Scaffold(
      backgroundColor: theme.colorScheme.surfaceContainerLow,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            AppConstants.spacingMd,
            horizontalPadding,
            AppConstants.spacingLg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const CompactBrandMark(),
              const SizedBox(height: AppConstants.spacingLg),
              const OnboardingIllustration(
                type: OnboardingIllustrationType.welcome,
              ),
              const SizedBox(height: AppConstants.spacingXl),
              Text(
                'Care for the animals who share our streets.',
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppConstants.spacingMd),
              Text(
                AppConstants.tagline,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppConstants.spacingSm),
              Text(
                'Find local feeding spots, bring neighbors together, '
                'and make every act of care count.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppConstants.spacingXl),
              FilledButton.icon(
                onPressed: () {
                  Navigator.of(context)
                      .pushReplacementNamed(AppRoutes.onboarding);
                },
                icon: const Icon(Icons.arrow_forward_rounded),
                label: const Text("Let's get started"),
              ),
              const SizedBox(height: AppConstants.spacingSm),
              OutlinedButton.icon(
                onPressed: () =>
                    Navigator.of(context).pushNamed(AppRoutes.registration),
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: const Text('Create an account'),
              ),
              const SizedBox(height: AppConstants.spacingSm),
              Center(
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text('Already have an account?'),
                    TextButton(
                      onPressed: () =>
                          Navigator.of(context).pushNamed(AppRoutes.login),
                      child: const Text('Sign in'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
