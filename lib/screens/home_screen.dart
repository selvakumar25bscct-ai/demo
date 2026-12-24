import 'package:material_ui/material_ui.dart';
import 'package:strayspark/constants/app_constants.dart';
import 'package:strayspark/routes/app_routes.dart';
import 'package:strayspark/widgets/app_scaffold.dart';
import 'package:strayspark/widgets/brand_mark.dart';

/// Initial placeholder home screen preserving the StraySpark foundation UI.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppScaffold(title: AppConstants.appName, body: _HomeContent());
  }
}

class _HomeContent extends StatelessWidget {
  const _HomeContent();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const BrandMark(subtitle: AppConstants.tagline),
            const SizedBox(height: AppConstants.spacingXl),
            OutlinedButton.icon(
              onPressed: () =>
                  Navigator.of(context).pushNamed(AppRoutes.registration),
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: const Text('Create an account'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pushNamed(AppRoutes.login),
              child: const Text('Sign in'),
            ),
          ],
        ),
      ),
    );
  }
}
