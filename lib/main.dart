import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:strayspark/config/app_config.dart';
import 'package:strayspark/config/app_theme.dart';
import 'package:strayspark/constants/app_constants.dart';
import 'package:strayspark/providers/auth_provider.dart';
import 'package:strayspark/providers/feeding_point_provider.dart';
import 'package:strayspark/providers/onboarding_provider.dart';
import 'package:strayspark/providers/profile_provider.dart';
import 'package:strayspark/repositories/onboarding_repository.dart';
import 'package:strayspark/repositories/auth_repository.dart';
import 'package:strayspark/repositories/feeding_point_repository.dart';
import 'package:strayspark/repositories/profile_repository.dart';
import 'package:strayspark/routes/app_router.dart';
import 'package:strayspark/screens/splash_screen.dart';
import 'package:strayspark/services/auth_api_client.dart';
import 'package:strayspark/services/feeding_point_service.dart';
import 'package:strayspark/services/onboarding_storage_service.dart';
import 'package:strayspark/services/profile_activity_service.dart';
import 'package:strayspark/services/sqlite_database_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const StraySparkApp());
}

class StraySparkApp extends StatefulWidget {
  const StraySparkApp({super.key, this.authRepository});

  final AuthRepository? authRepository;

  @override
  State<StraySparkApp> createState() => _StraySparkAppState();
}

class _StraySparkAppState extends State<StraySparkApp> {
  late final AuthProvider _authProvider = AuthProvider(
    repository: widget.authRepository ?? _createAuthRepository(),
  );
  late final OnboardingProvider _onboardingProvider = OnboardingProvider(
    repository: OnboardingRepository(
      storage: const SharedPreferencesOnboardingStorageService(),
    ),
  );
  late final SqliteDatabaseService _profileDatabaseService =
      SqliteDatabaseService();
  late final ProfileProvider _profileProvider = ProfileProvider(
    repository: ProfileRepository(
      gateway: _authProvider.repository.gateway,
      activitySource: ProfileActivityService(
        databaseService: _profileDatabaseService,
      ),
    ),
  );
  late final FeedingPointProvider _feedingPointProvider = FeedingPointProvider(
    repository: FeedingPointRepository(
      service: FeedingPointService(databaseService: _profileDatabaseService),
    ),
  );

  @override
  void dispose() {
    _authProvider.repository.close();
    _authProvider.dispose();
    _onboardingProvider.dispose();
    _profileProvider.dispose();
    _feedingPointProvider.dispose();
    unawaited(_profileDatabaseService.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      themeMode: .system,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: SplashScreen(
        onboardingProvider: _onboardingProvider,
        authProvider: _authProvider,
      ),
      onGenerateRoute: (settings) => AppRouter.onGenerateRoute(
        settings,
        onboardingProvider: _onboardingProvider,
        authProvider: _authProvider,
        feedingPointProvider: _feedingPointProvider,
        profileProvider: _profileProvider,
      ),
    );
  }

  AuthRepository _createAuthRepository() {
    final config = AppConfig.fromEnvironment();
    return AuthRepository(
      gateway: AuthApiClient(
        baseUrl: config.apiBaseUrl,
        requireHttps: config.isProduction,
      ),
      sessionStore: const SecureAuthSessionStore(),
    );
  }
}
