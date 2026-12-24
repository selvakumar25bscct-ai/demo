import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:strayspark/constants/app_constants.dart';
import 'package:strayspark/config/app_theme.dart';

import 'package:strayspark/main.dart';
import 'package:strayspark/screens/home_screen.dart';
import 'package:strayspark/screens/splash_screen.dart';
import 'package:strayspark/screens/welcome_screen.dart';

import 'support/auth_test_doubles.dart';

void main() {
  testWidgets('StraySpark launches its welcome flow with Material 3', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(_app());

    final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(materialApp.title, AppConstants.appName);
    expect(materialApp.theme?.useMaterial3, isTrue);
    expect(materialApp.darkTheme?.useMaterial3, isTrue);
    expect(find.text(AppConstants.appName), findsWidgets);
    expect(find.text(AppConstants.tagline), findsOneWidget);

    await _pumpToWelcome(tester);
    expect(
      find.text('Care for the animals who share our streets.'),
      findsOneWidget,
    );
  });

  testWidgets('onboarding advances through all four steps', (tester) async {
    _usePhoneSize(tester);
    SharedPreferences.setMockInitialValues({});
    await _pumpToWelcome(tester);

    await _beginOnboarding(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Find nearby feeding points'), findsOneWidget);

    for (final title in [
      'Make volunteering fit your day',
      'See the difference you make',
      'Keep food ready to share',
    ]) {
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      final exception = tester.takeException();
      expect(exception, isNull);
      expect(find.text(title), findsOneWidget);
    }

    await tester.tap(find.text('Get Started'));
    await _pumpRouteTransition(tester);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(WelcomeScreen), findsNothing);
    expect(find.byType(SplashScreen), findsNothing);
    expect(find.text('Keep food ready to share'), findsNothing);
  });

  testWidgets('Skip saves completion and the next launch opens home', (
    tester,
  ) async {
    _usePhoneSize(tester);
    SharedPreferences.setMockInitialValues({});
    await _pumpToWelcome(tester);

    await _beginOnboarding(tester);
    await tester.tap(find.text('Skip'));
    await _pumpRouteTransition(tester);
    expect(find.text(AppConstants.tagline), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(_app());
    await tester.pump(const Duration(seconds: 1));
    await _pumpRouteTransition(tester);

    expect(
      find.text('Care for the animals who share our streets.'),
      findsNothing,
    );
    expect(find.text(AppConstants.tagline), findsOneWidget);
  });

  test('light theme applies the StraySpark palette and component styles', () {
    final theme = AppTheme.light();

    expect(theme.useMaterial3, isTrue);
    expect(theme.colorScheme.primary, const Color(0xFF238B57));
    expect(theme.colorScheme.secondary, const Color(0xFFF4A340));
    expect(theme.scaffoldBackgroundColor, const Color(0xFFF7FAF7));
    expect(theme.textTheme.bodyMedium?.color, const Color(0xFF24332A));
    expect(theme.textTheme.titleLarge?.fontWeight, FontWeight.w700);
    final buttonStyle = theme.elevatedButtonTheme.style;
    expect(
      buttonStyle?.backgroundColor?.resolve(const <WidgetState>{}),
      const Color(0xFF238B57),
    );
    expect(
      buttonStyle?.minimumSize?.resolve(const <WidgetState>{}),
      const Size(64, AppConstants.controlHeight),
    );
    expect(theme.cardTheme.shape, isA<RoundedRectangleBorder>());
    expect(theme.inputDecorationTheme.filled, isTrue);
    expect(theme.iconTheme.color, const Color(0xFF238B57));
  });
}

Future<void> _pumpToWelcome(WidgetTester tester) async {
  await tester.pumpWidget(_app());
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

StraySparkApp _app() =>
    StraySparkApp(authRepository: createFakeAuthRepository());

Future<void> _beginOnboarding(WidgetTester tester) async {
  final getStarted = find.text("Let's get started");
  await tester.ensureVisible(getStarted);
  await tester.tap(getStarted);
  await tester.pumpAndSettle();
}

Future<void> _pumpRouteTransition(WidgetTester tester) async {
  await tester.pump();
  for (var index = 0; index < 4; index++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
  await tester.pump();
}

void _usePhoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}
