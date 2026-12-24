import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strayspark/config/app_theme.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/providers/auth_provider.dart';
import 'package:strayspark/providers/feeding_point_provider.dart';
import 'package:strayspark/providers/onboarding_provider.dart';
import 'package:strayspark/repositories/feeding_point_repository.dart';
import 'package:strayspark/repositories/onboarding_repository.dart';
import 'package:strayspark/routes/app_router.dart';
import 'package:strayspark/routes/app_routes.dart';
import 'package:strayspark/screens/dashboard_screen.dart';
import 'package:strayspark/screens/login_screen.dart';
import 'package:strayspark/services/onboarding_storage_service.dart';
import 'package:strayspark/services/feeding_point_service.dart';
import 'package:strayspark/services/sqlite_database_service.dart';
import 'package:strayspark/widgets/app_button.dart';
import 'package:strayspark/widgets/app_card.dart';
import 'package:strayspark/widgets/app_confirmation_dialog.dart';
import 'package:strayspark/widgets/app_empty_state.dart';
import 'package:strayspark/widgets/app_error_state.dart';
import 'package:strayspark/widgets/app_loading_indicator.dart';
import 'package:strayspark/widgets/auth/auth_text_field.dart';

import 'support/auth_test_doubles.dart';

void main() {
  testWidgets('dashboard deep links enforce the authenticated role', (
    tester,
  ) async {
    _usePhoneSize(tester);

    final unauthenticated = AuthProvider(
      repository: createFakeAuthRepository(),
    );
    addTearDown(unauthenticated.dispose);
    await tester.pumpWidget(
      _app(
        const _RouteLauncher(routeName: AppRoutes.administratorDashboard),
        unauthenticated,
      ),
    );
    await tester.tap(find.text('Open protected route'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    final gateway = FakeAuthGateway()
      ..addAccount(
        email: 'volunteer@example.org',
        password: 'safePass8',
        role: DashboardRole.volunteer,
      );
    final authProvider = AuthProvider(
      repository: createFakeAuthRepository(gateway: gateway),
    );
    addTearDown(authProvider.dispose);
    await authProvider.login(
      email: 'volunteer@example.org',
      password: 'safePass8',
    );
    await tester.pumpWidget(
      _app(
        const _RouteLauncher(routeName: AppRoutes.administratorDashboard),
        authProvider,
      ),
    );
    await tester.tap(find.text('Open protected route'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsNothing);
    expect(_currentRole(tester), DashboardRole.volunteer);
    expect(_destinationLabels(tester), [
      'Dashboard',
      'Schedule',
      'Activities',
      'Supplies',
      'Profile',
    ]);

    await tester.tap(find.byTooltip('Sign out'));
    await tester.pumpAndSettle();
    expect(authProvider.isAuthenticated, isFalse);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('each signed-in role can only open its own dashboard route', (
    tester,
  ) async {
    for (final role in DashboardRole.values) {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      final gateway = FakeAuthGateway()
        ..addAccount(
          email: '${role.name}@example.org',
          password: 'safePass8',
          role: role,
        );
      final authProvider = AuthProvider(
        repository: createFakeAuthRepository(gateway: gateway),
      );
      await authProvider.login(
        email: '${role.name}@example.org',
        password: 'safePass8',
      );
      await tester.pumpWidget(
        _app(
          _RouteLauncher(routeName: AppRoutes.dashboardFor(role)),
          authProvider,
        ),
      );
      await tester.tap(find.text('Open protected route'));
      await tester.pumpAndSettle();
      expect(_currentRole(tester), role);
      expect(find.byTooltip('Sign out'), findsOneWidget);
      authProvider.dispose();
    }
  });

  testWidgets('an expired session leaves the protected dashboard', (
    tester,
  ) async {
    final gateway = FakeAuthGateway()
      ..addAccount(
        email: 'expiring@example.org',
        password: 'safePass8',
        role: DashboardRole.volunteer,
      )
      ..sessionExpiresAt = DateTime.now().toUtc().add(
        const Duration(seconds: 2),
      );
    final authProvider = AuthProvider(
      repository: createFakeAuthRepository(gateway: gateway),
    );
    addTearDown(authProvider.dispose);
    await authProvider.login(
      email: 'expiring@example.org',
      password: 'safePass8',
    );

    await tester.pumpWidget(
      _app(
        const _RouteLauncher(routeName: AppRoutes.volunteerDashboard),
        authProvider,
      ),
    );
    await tester.tap(find.text('Open protected route'));
    await tester.pumpAndSettle();
    expect(find.byType(DashboardScreen), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.byType(DashboardScreen), findsNothing);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shared controls render, retry, and confirm safely', (
    tester,
  ) async {
    var retried = false;
    var confirmed = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AppCard(child: Text('Shared card')),
                AuthTextField(
                  label: 'Shared input',
                  icon: Icons.search_rounded,
                  validator: (_) => null,
                ),
                const AppEmptyState(
                  title: 'Nothing here',
                  description: 'Content will appear when available.',
                ),
                AppErrorState(
                  title: 'Unable to load',
                  message: 'Check your connection and try again.',
                  onRetry: () => retried = true,
                ),
                AppButton(
                  label: 'Open confirmation',
                  onPressed: () async {
                    confirmed = await AppConfirmationDialog.show(
                      tester.element(find.byType(Scaffold)),
                      title: 'Confirm action',
                      message: 'Continue with this action?',
                      confirmLabel: 'Continue',
                    );
                  },
                ),
                const AppLoadingIndicator(message: 'Loading preview'),
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.text('Shared card'), findsOneWidget);
    expect(find.byType(TextFormField), findsOneWidget);
    expect(find.text('Nothing here'), findsOneWidget);
    await tester.ensureVisible(find.text('Loading preview'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.ensureVisible(find.text('Try again'));
    await tester.tap(find.text('Try again'));
    expect(retried, isTrue);

    await tester.ensureVisible(find.text('Open confirmation'));
    await tester.tap(find.text('Open confirmation'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(confirmed, isTrue);
  });
}

DashboardRole _currentRole(WidgetTester tester) =>
    tester.widget<DashboardScreen>(find.byType(DashboardScreen)).role;

List<String> _destinationLabels(WidgetTester tester) {
  final navigationBar = tester.widget<NavigationBar>(
    find.byType(NavigationBar),
  );
  return navigationBar.destinations
      .cast<NavigationDestination>()
      .map((destination) => destination.label)
      .toList();
}

Widget _app(Widget home, AuthProvider authProvider) {
  final provider = OnboardingProvider(
    repository: OnboardingRepository(
      storage: const SharedPreferencesOnboardingStorageService(),
    ),
  );
  addTearDown(provider.dispose);
  final profileProvider = createFakeProfileProvider(
    gateway: authProvider.repository.gateway,
  );
  addTearDown(profileProvider.dispose);
  final feedingPointProvider = FeedingPointProvider(
    repository: FeedingPointRepository(
      service: FeedingPointService(databaseService: SqliteDatabaseService()),
    ),
  );
  addTearDown(feedingPointProvider.dispose);

  return MaterialApp(
    theme: AppTheme.light(),
    home: home,
    onGenerateRoute: (settings) => AppRouter.onGenerateRoute(
      settings,
      onboardingProvider: provider,
      authProvider: authProvider,
      feedingPointProvider: feedingPointProvider,
      profileProvider: profileProvider,
    ),
  );
}

class _RouteLauncher extends StatelessWidget {
  const _RouteLauncher({required this.routeName});

  final String routeName;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: ElevatedButton(
        onPressed: () => Navigator.of(context).pushNamed(routeName),
        child: const Text('Open protected route'),
      ),
    ),
  );
}

void _usePhoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}
