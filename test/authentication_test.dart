import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strayspark/config/app_theme.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/models/user_role.dart';
import 'package:strayspark/providers/auth_provider.dart';
import 'package:strayspark/providers/feeding_point_provider.dart';
import 'package:strayspark/providers/onboarding_provider.dart';
import 'package:strayspark/repositories/feeding_point_repository.dart';
import 'package:strayspark/repositories/onboarding_repository.dart';
import 'package:strayspark/routes/app_router.dart';
import 'package:strayspark/screens/dashboard_screen.dart';
import 'package:strayspark/screens/forgot_password_screen.dart';
import 'package:strayspark/screens/home_screen.dart';
import 'package:strayspark/screens/login_screen.dart';
import 'package:strayspark/screens/registration_screen.dart';
import 'package:strayspark/screens/reset_password_screen.dart';
import 'package:strayspark/screens/role_selection_screen.dart';
import 'package:strayspark/screens/welcome_screen.dart';
import 'package:strayspark/services/onboarding_storage_service.dart';
import 'package:strayspark/services/feeding_point_service.dart';
import 'package:strayspark/services/sqlite_database_service.dart';
import 'package:strayspark/utils/validators.dart';

import 'support/auth_test_doubles.dart';

void main() {
  test('authentication validators reject malformed contact details', () {
    expect(Validators.isValidEmail('care@example.org'), isTrue);
    expect(Validators.isValidEmail('care@'), isFalse);
    expect(Validators.isValidPhoneNumber('+1 (555) 123-4567'), isTrue);
    expect(Validators.isValidPhoneNumber('---'), isFalse);
    expect(Validators.isValidPassword('safePass8'), isTrue);
    expect(Validators.isValidPassword('short'), isFalse);
  });

  test('saved sessions restore and logout clears secure storage', () async {
    final gateway = FakeAuthGateway()
      ..addAccount(
        email: 'returning@example.org',
        password: 'safePass8',
        role: DashboardRole.communityMember,
      );
    final session = await gateway.login(
      email: 'returning@example.org',
      password: 'safePass8',
    );
    final store = MemoryAuthSessionStore()..token = session.accessToken;
    final authProvider = AuthProvider(
      repository: createFakeAuthRepository(
        gateway: gateway,
        sessionStore: store,
      ),
    );
    addTearDown(authProvider.dispose);

    final restored = await authProvider.restoreSession();
    expect(restored.isSuccess, isTrue);
    expect(authProvider.currentUser?.role, DashboardRole.communityMember);
    expect(authProvider.isAuthenticated, isTrue);

    final loggedOut = await authProvider.logout();
    expect(loggedOut.isSuccess, isTrue);
    expect(authProvider.isAuthenticated, isFalse);
    expect(store.token, isNull);
  });

  test('expired sessions are not treated as authenticated', () async {
    final gateway = FakeAuthGateway()
      ..addAccount(
        email: 'expired@example.org',
        password: 'safePass8',
        role: DashboardRole.volunteer,
      )
      ..sessionExpiresAt = DateTime.now().toUtc().subtract(
        const Duration(seconds: 1),
      );
    final authProvider = AuthProvider(
      repository: createFakeAuthRepository(gateway: gateway),
    );
    addTearDown(authProvider.dispose);

    final result = await authProvider.login(
      email: 'expired@example.org',
      password: 'safePass8',
    );

    expect(result.isSuccess, isTrue);
    expect(authProvider.isAuthenticated, isFalse);
    expect(authProvider.currentUser, isNull);
  });

  test(
    'an active session is cleared when its expiry time is reached',
    () async {
      final gateway = FakeAuthGateway()
        ..addAccount(
          email: 'soon-expired@example.org',
          password: 'safePass8',
          role: DashboardRole.volunteer,
        )
        ..sessionExpiresAt = DateTime.now().toUtc().add(
          const Duration(milliseconds: 30),
        );
      final sessionStore = MemoryAuthSessionStore();
      final authProvider = AuthProvider(
        repository: createFakeAuthRepository(
          gateway: gateway,
          sessionStore: sessionStore,
        ),
      );
      addTearDown(authProvider.dispose);

      await authProvider.login(
        email: 'soon-expired@example.org',
        password: 'safePass8',
      );
      expect(authProvider.isAuthenticated, isTrue);

      await Future<void>.delayed(const Duration(milliseconds: 60));
      await Future<void>.delayed(Duration.zero);

      expect(authProvider.isAuthenticated, isFalse);
      expect(sessionStore.token, isNull);
    },
  );

  testWidgets('login validates fields and exposes its password', (
    tester,
  ) async {
    _usePhoneSize(tester);
    await tester.pumpWidget(
      _app((authProvider) => LoginScreen(authProvider: authProvider)),
    );

    await tester.tap(find.text('Sign in').first);
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);

    final passwordField = find.byType(TextFormField).last;
    final passwordTextField = find.descendant(
      of: passwordField,
      matching: find.byType(TextField),
    );
    expect(tester.widget<TextField>(passwordTextField).obscureText, isTrue);
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(tester.widget<TextField>(passwordTextField).obscureText, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('login authenticates and persists its session', (tester) async {
    final gateway = FakeAuthGateway()
      ..addAccount(
        email: 'care@example.org',
        password: 'safePass8',
        role: DashboardRole.volunteer,
      );
    final sessionStore = MemoryAuthSessionStore();
    await tester.pumpWidget(
      _app(
        (authProvider) => LoginScreen(authProvider: authProvider),
        gateway: gateway,
        sessionStore: sessionStore,
      ),
    );
    await tester.enterText(
      find.byType(TextFormField).first,
      'care@example.org',
    );
    await tester.enterText(find.byType(TextFormField).last, 'safePass8');
    await tester.tap(find.text('Sign in').first);
    await tester.pumpAndSettle();
    expect(find.byType(DashboardScreen), findsOneWidget);
    expect(
      tester.widget<DashboardScreen>(find.byType(DashboardScreen)).role,
      DashboardRole.volunteer,
    );
    expect(sessionStore.token, isNotNull);
  });

  testWidgets('registration validates fields and can select a role', (
    tester,
  ) async {
    _usePhoneSize(tester);
    final gateway = FakeAuthGateway();
    final sessionStore = MemoryAuthSessionStore();
    await tester.pumpWidget(
      _app(
        (authProvider) => RegistrationScreen(authProvider: authProvider),
        gateway: gateway,
        sessionStore: sessionStore,
      ),
    );

    await tester.ensureVisible(find.text('Create account').first);
    await tester.tap(find.text('Create account').first);
    await tester.pumpAndSettle();
    expect(find.text('Enter your full name.'), findsOneWidget);
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(find.text('Enter a valid phone number.'), findsOneWidget);
    expect(find.text('Use at least 8 characters.'), findsOneWidget);
    expect(find.text('Confirm your password.'), findsOneWidget);
    expect(find.text('Choose your role.'), findsOneWidget);

    final fields = find.byType(TextFormField);
    await tester.ensureVisible(fields.at(3));
    await tester.enterText(fields.at(3), 'safePass8');
    await tester.ensureVisible(fields.at(4));
    await tester.enterText(fields.at(4), 'differentPass8');
    await tester.ensureVisible(find.text('Create account').first);
    await tester.tap(find.text('Create account').first);
    await tester.pumpAndSettle();
    expect(find.text('Passwords do not match.'), findsOneWidget);

    await tester.ensureVisible(find.text('Choose a role'));
    await tester.tap(find.text('Choose a role'));
    await tester.pumpAndSettle();
    expect(find.byType(RoleSelectionScreen), findsOneWidget);
    final communityRole = find.text(UserRole.communityMember.label);
    await tester.ensureVisible(communityRole);
    await tester.tap(communityRole);
    await tester.pump();
    expect(find.byIcon(Icons.radio_button_checked_rounded), findsOneWidget);
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.byType(RegistrationScreen), findsOneWidget);
    expect(find.text(UserRole.communityMember.label), findsOneWidget);

    final registrationFields = find.byType(TextFormField);
    expect(registrationFields, findsNWidgets(5));
    await tester.enterText(registrationFields.at(0), 'New Community Member');
    await tester.enterText(registrationFields.at(1), 'new@example.org');
    await tester.enterText(registrationFields.at(2), '+15550000006');
    await tester.enterText(registrationFields.at(4), 'safePass8');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Create account').first);
    await tester.tap(find.text('Create account').first);
    await tester.pumpAndSettle();
    expect(find.byType(DashboardScreen), findsOneWidget);
    expect(sessionStore.token, isNotNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('forgot password can open reset password screen', (tester) async {
    final gateway = FakeAuthGateway()
      ..addAccount(
        email: 'care@example.org',
        password: 'safePass8',
        role: DashboardRole.communityMember,
      );
    final sessionStore = MemoryAuthSessionStore();
    await tester.pumpWidget(
      _app(
        (authProvider) => ForgotPasswordScreen(authProvider: authProvider),
        gateway: gateway,
        sessionStore: sessionStore,
      ),
    );
    await tester.enterText(
      find.byType(TextFormField).first,
      'care@example.org',
    );
    await tester.tap(find.text('Send recovery link'));
    await tester.pumpAndSettle();

    expect(
      find.text('If an account exists, a recovery code has been emailed.'),
      findsOneWidget,
    );
    expect(find.byType(ResetPasswordScreen), findsOneWidget);
    expect(find.text('Reset code'), findsOneWidget);
    expect(find.text('New password'), findsOneWidget);
    expect(find.text('Confirm new password'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'fake-reset-code');
    await tester.enterText(find.byType(TextFormField).at(1), 'newSafePass9');
    await tester.enterText(find.byType(TextFormField).at(2), 'newSafePass9');
    await tester.tap(find.text('Reset password'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(sessionStore.token, isNull);
  });

  testWidgets('welcome provides paths to registration and login', (
    tester,
  ) async {
    _usePhoneSize(tester);
    await tester.pumpWidget(_app((_) => const WelcomeScreen()));

    final createAccount = find.text('Create an account');
    await tester.ensureVisible(createAccount);
    await tester.tap(createAccount);
    await tester.pumpAndSettle();
    expect(find.byType(RegistrationScreen), findsOneWidget);

    await tester.tap(find.byTooltip('Go back'));
    await tester.pumpAndSettle();
    final signIn = find.text('Sign in').last;
    await tester.ensureVisible(signIn);
    await tester.tap(signIn);
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('returning users can open authentication from home', (
    tester,
  ) async {
    await tester.pumpWidget(_app((_) => const HomeScreen()));
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Widget _app(
  Widget Function(AuthProvider authProvider) home, {
  FakeAuthGateway? gateway,
  MemoryAuthSessionStore? sessionStore,
}) {
  final authProvider = AuthProvider(
    repository: createFakeAuthRepository(
      gateway: gateway,
      sessionStore: sessionStore,
    ),
  );
  addTearDown(authProvider.dispose);
  final onboardingProvider = OnboardingProvider(
    repository: OnboardingRepository(
      storage: const SharedPreferencesOnboardingStorageService(),
    ),
  );
  addTearDown(onboardingProvider.dispose);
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
    home: home(authProvider),
    onGenerateRoute: (settings) => AppRouter.onGenerateRoute(
      settings,
      onboardingProvider: onboardingProvider,
      authProvider: authProvider,
      feedingPointProvider: feedingPointProvider,
      profileProvider: profileProvider,
    ),
  );
}

void _usePhoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}
