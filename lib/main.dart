import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';
import 'package:strayspark/config/app_config.dart';
import 'package:strayspark/config/app_theme.dart';
import 'package:strayspark/constants/app_constants.dart';
import 'package:strayspark/providers/analytics_provider.dart';
import 'package:strayspark/providers/auth_provider.dart';
import 'package:strayspark/providers/feeding_point_provider.dart';
import 'package:strayspark/providers/notification_provider.dart';
import 'package:strayspark/providers/onboarding_provider.dart';
import 'package:strayspark/providers/profile_provider.dart';
import 'package:strayspark/providers/volunteer_management_provider.dart';
import 'package:strayspark/providers/schedule_provider.dart';
import 'package:strayspark/providers/supply_inventory_provider.dart';
import 'package:strayspark/repositories/analytics_repository.dart';
import 'package:strayspark/repositories/notification_repository.dart';
import 'package:strayspark/repositories/onboarding_repository.dart';
import 'package:strayspark/repositories/auth_repository.dart';
import 'package:strayspark/repositories/feeding_point_repository.dart';
import 'package:strayspark/repositories/profile_repository.dart';
import 'package:strayspark/routes/app_router.dart';
import 'package:strayspark/screens/splash_screen.dart';
import 'package:strayspark/services/analytics_service.dart';
import 'package:strayspark/services/auth_api_client.dart';
import 'package:strayspark/services/feeding_point_service.dart';
import 'package:strayspark/services/local_auth_gateway.dart';
import 'package:strayspark/services/notification_service.dart';
import 'package:strayspark/services/onboarding_storage_service.dart';
import 'package:strayspark/services/profile_activity_service.dart';
import 'package:strayspark/services/sqlite_database_service.dart';
import 'package:strayspark/services/volunteer_management_service.dart';
import 'package:strayspark/repositories/volunteer_management_repository.dart';
import 'package:strayspark/repositories/schedule_repository.dart';
import 'package:strayspark/repositories/supply_repository.dart';
import 'package:strayspark/services/schedule_service.dart';
import 'package:strayspark/services/supply_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) {
    databaseFactory = databaseFactoryFfiWeb;
  }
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
  late final VolunteerManagementProvider _volunteerManagementProvider =
      VolunteerManagementProvider(
        repository: VolunteerManagementRepository(
          service: VolunteerManagementService(
            databaseService: _profileDatabaseService,
          ),
        ),
      );
  late final ScheduleProvider _scheduleProvider = ScheduleProvider(
    repository: ScheduleRepository(
      service: ScheduleService(databaseService: _profileDatabaseService),
    ),
  );
  late final SupplyInventoryProvider _supplyInventoryProvider =
      SupplyInventoryProvider(
        repository: SupplyRepository(
          service: SupplyService(databaseService: _profileDatabaseService),
        ),
      );
  late final NotificationProvider _notificationProvider = NotificationProvider(
    repository: NotificationRepository(
      service: NotificationService(databaseService: _profileDatabaseService),
    ),
  );
  late final AnalyticsProvider _analyticsProvider = AnalyticsProvider(
    repository: AnalyticsRepository(
      service: AnalyticsService(databaseService: _profileDatabaseService),
    ),
  );

  @override
  void dispose() {
    _authProvider.repository.close();
    _authProvider.dispose();
    _onboardingProvider.dispose();
    _profileProvider.dispose();
    _feedingPointProvider.dispose();
    _volunteerManagementProvider.dispose();
    _scheduleProvider.dispose();
    _supplyInventoryProvider.dispose();
    _notificationProvider.dispose();
    _analyticsProvider.dispose();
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
        volunteerManagementProvider: _volunteerManagementProvider,
        scheduleProvider: _scheduleProvider,
        supplyInventoryProvider: _supplyInventoryProvider,
        notificationProvider: _notificationProvider,
        analyticsProvider: _analyticsProvider,
      ),
    );
  }

  AuthRepository _createAuthRepository() {
    final config = AppConfig.fromEnvironment();
    final AuthGateway gateway = config.hasApiBaseUrl
        ? AuthApiClient(
            baseUrl: config.apiBaseUrl,
            requireHttps: config.isProduction,
          )
        : LocalAuthGateway(databaseService: _profileDatabaseService);
    return AuthRepository(
      gateway: gateway,
      sessionStore: const SecureAuthSessionStore(),
    );
  }
}
