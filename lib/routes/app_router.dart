import 'package:material_ui/material_ui.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/providers/analytics_provider.dart';
import 'package:strayspark/providers/auth_provider.dart';
import 'package:strayspark/providers/feeding_point_provider.dart';
import 'package:strayspark/providers/notification_provider.dart';
import 'package:strayspark/providers/onboarding_provider.dart';
import 'package:strayspark/providers/profile_provider.dart';
import 'package:strayspark/providers/volunteer_management_provider.dart';
import 'package:strayspark/providers/schedule_provider.dart';
import 'package:strayspark/providers/supply_inventory_provider.dart';
import 'package:strayspark/routes/app_routes.dart';
import 'package:strayspark/screens/analytics_dashboard_screen.dart';
import 'package:strayspark/screens/dashboard_screen.dart';
import 'package:strayspark/screens/feeding_point_approval_screen.dart';
import 'package:strayspark/screens/feeding_point_screen.dart';
import 'package:strayspark/screens/feeding_map_screen.dart';
import 'package:strayspark/screens/forgot_password_screen.dart';
import 'package:strayspark/screens/home_screen.dart';
import 'package:strayspark/screens/login_screen.dart';
import 'package:strayspark/screens/notifications_screen.dart';
import 'package:strayspark/screens/onboarding_screen.dart';
import 'package:strayspark/screens/registration_screen.dart';
import 'package:strayspark/screens/reset_password_screen.dart';
import 'package:strayspark/screens/role_selection_screen.dart';
import 'package:strayspark/screens/splash_screen.dart';
import 'package:strayspark/screens/supply_requests_screen.dart';
import 'package:strayspark/screens/welcome_screen.dart';
import 'package:strayspark/screens/profile_screen.dart';
import 'package:strayspark/screens/volunteer_management_screen.dart';
import 'package:strayspark/screens/feeding_schedule_screen.dart';
import 'package:strayspark/screens/food_inventory_screen.dart';

/// Centralized route generator mapping [AppRoutes] names to screen widgets.
abstract final class AppRouter {
  static Route<dynamic> onGenerateRoute(
    RouteSettings settings, {
    required OnboardingProvider onboardingProvider,
    required AuthProvider authProvider,
    required FeedingPointProvider feedingPointProvider,
    required ProfileProvider profileProvider,
    VolunteerManagementProvider? volunteerManagementProvider,
    ScheduleProvider? scheduleProvider,
    SupplyInventoryProvider? supplyInventoryProvider,
    NotificationProvider? notificationProvider,
    AnalyticsProvider? analyticsProvider,
  }) {
    Route<void> authDestination() => _authenticatedDestination(
      settings,
      authProvider,
      feedingPointProvider,
      profileProvider,
      volunteerManagementProvider,
      scheduleProvider,
      supplyInventoryProvider,
      notificationProvider,
      analyticsProvider,
    );
    switch (settings.name) {
      case AppRoutes.splash:
        return _buildRoute(
          settings,
          (_) => SplashScreen(
            onboardingProvider: onboardingProvider,
            authProvider: authProvider,
          ),
        );
      case AppRoutes.welcome:
        if (authProvider.isAuthenticated) return authDestination();
        return _buildRoute(settings, (_) => const WelcomeScreen());
      case AppRoutes.onboarding:
        if (authProvider.isAuthenticated) return authDestination();
        return _buildRoute(
          settings,
          (_) => OnboardingScreen(onboardingProvider: onboardingProvider),
        );
      case AppRoutes.login:
        if (authProvider.isAuthenticated) return authDestination();
        return _buildRoute(
          settings,
          (_) => LoginScreen(authProvider: authProvider),
        );
      case AppRoutes.registration:
        if (authProvider.isAuthenticated) return authDestination();
        return _buildRoute(
          settings,
          (_) => RegistrationScreen(authProvider: authProvider),
        );
      case AppRoutes.forgotPassword:
        return _buildRoute(
          settings,
          (_) => ForgotPasswordScreen(authProvider: authProvider),
        );
      case AppRoutes.resetPassword:
        return _buildRoute(
          settings,
          (_) => ResetPasswordScreen(authProvider: authProvider),
        );
      case AppRoutes.roleSelection:
        if (authProvider.isAuthenticated) return authDestination();
        return _buildRoute(settings, (_) => const RoleSelectionScreen());
      case AppRoutes.dashboardRoles:
        return authDestination();
      case AppRoutes.administratorDashboard:
        return _protectedDashboard(
          settings,
          authProvider,
          feedingPointProvider,
          DashboardRole.administrator,
          profileProvider,
          volunteerManagementProvider,
          scheduleProvider,
          supplyInventoryProvider,
          notificationProvider,
          analyticsProvider,
        );
      case AppRoutes.volunteerDashboard:
        return _protectedDashboard(
          settings,
          authProvider,
          feedingPointProvider,
          DashboardRole.volunteer,
          profileProvider,
          volunteerManagementProvider,
          scheduleProvider,
          supplyInventoryProvider,
          notificationProvider,
          analyticsProvider,
        );
      case AppRoutes.communityMemberDashboard:
        return _protectedDashboard(
          settings,
          authProvider,
          feedingPointProvider,
          DashboardRole.communityMember,
          profileProvider,
          volunteerManagementProvider,
          scheduleProvider,
          supplyInventoryProvider,
          notificationProvider,
          analyticsProvider,
        );
      case AppRoutes.home:
        if (authProvider.isAuthenticated) return authDestination();
        return _buildRoute(settings, (_) => const HomeScreen());
      case AppRoutes.feedingPoints:
        if (!authProvider.isAuthenticated) {
          return _buildRoute(
            settings,
            (_) => LoginScreen(authProvider: authProvider),
          );
        }
        final user = authProvider.currentUser!;
        return _buildRoute(
          settings,
          (_) => user.role == DashboardRole.administrator
              ? FeedingPointApprovalScreen(
                  authProvider: authProvider,
                  feedingPointProvider: feedingPointProvider,
                )
              : FeedingPointScreen(
                  authProvider: authProvider,
                  feedingPointProvider: feedingPointProvider,
                ),
        );
      case AppRoutes.feedingMap:
        if (!authProvider.isAuthenticated) {
          return _buildRoute(
            settings,
            (_) => LoginScreen(authProvider: authProvider),
          );
        }
        return _buildRoute(
          settings,
          (_) => FeedingMapScreen(
            authProvider: authProvider,
            feedingPointProvider: feedingPointProvider,
          ),
        );
      case AppRoutes.volunteers:
        if (volunteerManagementProvider == null ||
            !authProvider.isAuthenticated ||
            authProvider.currentUser?.role != DashboardRole.administrator) {
          return _buildRoute(
            settings,
            (_) => authProvider.isAuthenticated
                ? const HomeScreen()
                : LoginScreen(authProvider: authProvider),
          );
        }
        return _buildRoute(
          settings,
          (_) => VolunteerManagementScreen(
            authProvider: authProvider,
            volunteerManagementProvider: volunteerManagementProvider,
          ),
        );
      case AppRoutes.profile:
        if (!authProvider.isAuthenticated) {
          return _buildRoute(
            settings,
            (_) => LoginScreen(authProvider: authProvider),
          );
        }
        return _buildRoute(
          settings,
          (_) => ProfileScreen(
            authProvider: authProvider,
            profileProvider: profileProvider,
            onLogout: () async {
              await authProvider.logout();
            },
          ),
        );
      case AppRoutes.feedingSchedules:
        if (!authProvider.isAuthenticated || scheduleProvider == null) {
          return _buildRoute(
            settings,
            (_) => authProvider.isAuthenticated
                ? const HomeScreen()
                : LoginScreen(authProvider: authProvider),
          );
        }
        return _buildRoute(
          settings,
          (_) => FeedingScheduleScreen(
            authProvider: authProvider,
            scheduleProvider: scheduleProvider,
          ),
        );
      case AppRoutes.foodInventory:
        if (supplyInventoryProvider == null || !authProvider.isAuthenticated) {
          return _buildRoute(
            settings,
            (_) => authProvider.isAuthenticated
                ? const HomeScreen()
                : LoginScreen(authProvider: authProvider),
          );
        }
        return _buildRoute(
          settings,
          (_) => FoodInventoryScreen(
            authProvider: authProvider,
            inventoryProvider: supplyInventoryProvider,
          ),
        );
      case AppRoutes.supplyRequests:
        if (!authProvider.isAuthenticated || supplyInventoryProvider == null) {
          return _buildRoute(
            settings,
            (_) => authProvider.isAuthenticated
                ? const HomeScreen()
                : LoginScreen(authProvider: authProvider),
          );
        }
        if (authProvider.currentUser?.role == DashboardRole.communityMember) {
          return authDestination();
        }
        return _buildRoute(
          settings,
          (_) => SupplyRequestsScreen(
            authProvider: authProvider,
            supplyProvider: supplyInventoryProvider,
          ),
        );
      case AppRoutes.notifications:
        if (!authProvider.isAuthenticated || notificationProvider == null) {
          return _buildRoute(
            settings,
            (_) => authProvider.isAuthenticated
                ? const HomeScreen()
                : LoginScreen(authProvider: authProvider),
          );
        }
        return _buildRoute(
          settings,
          (_) => NotificationsScreen(
            authProvider: authProvider,
            notificationProvider: notificationProvider,
          ),
        );
      case AppRoutes.analytics:
        if (!authProvider.isAuthenticated || analyticsProvider == null) {
          return _buildRoute(
            settings,
            (_) => authProvider.isAuthenticated
                ? const HomeScreen()
                : LoginScreen(authProvider: authProvider),
          );
        }
        if (authProvider.currentUser?.role != DashboardRole.administrator) {
          return authDestination();
        }
        return _buildRoute(
          settings,
          (_) => AnalyticsDashboardScreen(
            authProvider: authProvider,
            analyticsProvider: analyticsProvider,
          ),
        );
      case null:
        return _buildRoute(settings, (_) => const HomeScreen());
      default:
        if (authProvider.isAuthenticated) return authDestination();
        return _buildRoute(settings, (_) => const HomeScreen());
    }
  }

  static Route<void> _authenticatedDestination(
    RouteSettings settings,
    AuthProvider authProvider,
    FeedingPointProvider feedingPointProvider,
    ProfileProvider profileProvider,
    VolunteerManagementProvider? volunteerManagementProvider,
    ScheduleProvider? scheduleProvider,
    SupplyInventoryProvider? supplyInventoryProvider,
    NotificationProvider? notificationProvider,
    AnalyticsProvider? analyticsProvider,
  ) {
    final user = authProvider.currentUser;
    if (user == null) {
      return _buildRoute(
        settings,
        (_) => LoginScreen(authProvider: authProvider),
      );
    }
    return _buildDashboardRoute(
      RouteSettings(name: AppRoutes.dashboardFor(user.role)),
      authProvider,
      feedingPointProvider,
      user.role,
      profileProvider,
      volunteerManagementProvider,
      scheduleProvider,
      supplyInventoryProvider,
      notificationProvider,
      analyticsProvider,
    );
  }

  static Route<void> _protectedDashboard(
    RouteSettings settings,
    AuthProvider authProvider,
    FeedingPointProvider feedingPointProvider,
    DashboardRole requestedRole,
    ProfileProvider profileProvider,
    VolunteerManagementProvider? volunteerManagementProvider,
    ScheduleProvider? scheduleProvider,
    SupplyInventoryProvider? supplyInventoryProvider,
    NotificationProvider? notificationProvider,
    AnalyticsProvider? analyticsProvider,
  ) {
    final user = authProvider.currentUser;
    if (user == null) {
      return _buildRoute(
        settings,
        (_) => LoginScreen(authProvider: authProvider),
      );
    }
    if (user.role != requestedRole) {
      return _buildDashboardRoute(
        RouteSettings(name: AppRoutes.dashboardFor(user.role)),
        authProvider,
        feedingPointProvider,
        user.role,
        profileProvider,
        volunteerManagementProvider,
        scheduleProvider,
        supplyInventoryProvider,
        notificationProvider,
        analyticsProvider,
      );
    }
    return _buildDashboardRoute(
      settings,
      authProvider,
      feedingPointProvider,
      requestedRole,
      profileProvider,
      volunteerManagementProvider,
      scheduleProvider,
      supplyInventoryProvider,
      notificationProvider,
      analyticsProvider,
    );
  }

  static Route<void> _buildDashboardRoute(
    RouteSettings settings,
    AuthProvider authProvider,
    FeedingPointProvider feedingPointProvider,
    DashboardRole role,
    ProfileProvider profileProvider,
    VolunteerManagementProvider? volunteerManagementProvider,
    ScheduleProvider? scheduleProvider,
    SupplyInventoryProvider? supplyInventoryProvider,
    NotificationProvider? notificationProvider,
    AnalyticsProvider? analyticsProvider,
  ) => _buildRoute(
    settings,
    (_) => DashboardScreen(
      role: role,
      authProvider: authProvider,
      feedingPointProvider: feedingPointProvider,
      profileProvider: profileProvider,
      volunteerManagementProvider: volunteerManagementProvider,
      scheduleProvider: scheduleProvider,
      supplyInventoryProvider: supplyInventoryProvider,
      notificationProvider: notificationProvider,
      analyticsProvider: analyticsProvider,
    ),
  );

  static Route<void> _buildRoute(
    RouteSettings settings,
    WidgetBuilder builder,
  ) {
    return PageRouteBuilder<void>(
      settings: settings,
      transitionDuration: const Duration(milliseconds: 320),
      reverseTransitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (context, _, _) => builder(context),
      transitionsBuilder: (context, animation, _, child) {
        final transition = animation.drive(
          CurveTween(curve: Curves.easeInOutCubic),
        );
        return FadeTransition(
          opacity: transition,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.025),
              end: Offset.zero,
            ).animate(transition),
            child: child,
          ),
        );
      },
    );
  }
}
