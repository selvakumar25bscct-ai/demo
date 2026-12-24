import 'package:material_ui/material_ui.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/providers/auth_provider.dart';
import 'package:strayspark/providers/feeding_point_provider.dart';
import 'package:strayspark/providers/onboarding_provider.dart';
import 'package:strayspark/providers/profile_provider.dart';
import 'package:strayspark/routes/app_routes.dart';
import 'package:strayspark/screens/dashboard_screen.dart';
import 'package:strayspark/screens/feeding_point_approval_screen.dart';
import 'package:strayspark/screens/feeding_point_screen.dart';
import 'package:strayspark/screens/forgot_password_screen.dart';
import 'package:strayspark/screens/home_screen.dart';
import 'package:strayspark/screens/login_screen.dart';
import 'package:strayspark/screens/onboarding_screen.dart';
import 'package:strayspark/screens/registration_screen.dart';
import 'package:strayspark/screens/reset_password_screen.dart';
import 'package:strayspark/screens/role_selection_screen.dart';
import 'package:strayspark/screens/splash_screen.dart';
import 'package:strayspark/screens/welcome_screen.dart';

/// Centralized route generator mapping [AppRoutes] names to screen widgets.
abstract final class AppRouter {
  static Route<dynamic> onGenerateRoute(
    RouteSettings settings, {
    required OnboardingProvider onboardingProvider,
    required AuthProvider authProvider,
    required FeedingPointProvider feedingPointProvider,
    required ProfileProvider profileProvider,
  }) {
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
        if (authProvider.isAuthenticated) {
          return _authenticatedDestination(
            settings,
            authProvider,
            feedingPointProvider,
            profileProvider,
          );
        }
        return _buildRoute(settings, (_) => const WelcomeScreen());
      case AppRoutes.onboarding:
        if (authProvider.isAuthenticated) {
          return _authenticatedDestination(
            settings,
            authProvider,
            feedingPointProvider,
            profileProvider,
          );
        }
        return _buildRoute(
          settings,
          (_) => OnboardingScreen(onboardingProvider: onboardingProvider),
        );
      case AppRoutes.login:
        if (authProvider.isAuthenticated) {
          return _authenticatedDestination(
            settings,
            authProvider,
            feedingPointProvider,
            profileProvider,
          );
        }
        return _buildRoute(
          settings,
          (_) => LoginScreen(authProvider: authProvider),
        );
      case AppRoutes.registration:
        if (authProvider.isAuthenticated) {
          return _authenticatedDestination(
            settings,
            authProvider,
            feedingPointProvider,
            profileProvider,
          );
        }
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
        if (authProvider.isAuthenticated) {
          return _authenticatedDestination(
            settings,
            authProvider,
            feedingPointProvider,
            profileProvider,
          );
        }
        return _buildRoute(settings, (_) => const RoleSelectionScreen());
      case AppRoutes.dashboardRoles:
        return _authenticatedDestination(
          settings,
          authProvider,
          feedingPointProvider,
          profileProvider,
        );
      case AppRoutes.administratorDashboard:
        return _protectedDashboard(
          settings,
          authProvider,
          feedingPointProvider,
          DashboardRole.administrator,
          profileProvider,
        );
      case AppRoutes.volunteerDashboard:
        return _protectedDashboard(
          settings,
          authProvider,
          feedingPointProvider,
          DashboardRole.volunteer,
          profileProvider,
        );
      case AppRoutes.communityMemberDashboard:
        return _protectedDashboard(
          settings,
          authProvider,
          feedingPointProvider,
          DashboardRole.communityMember,
          profileProvider,
        );
      case AppRoutes.home:
        if (authProvider.isAuthenticated) {
          return _authenticatedDestination(
            settings,
            authProvider,
            feedingPointProvider,
            profileProvider,
          );
        }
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
      case null:
        return _buildRoute(settings, (_) => const HomeScreen());
      default:
        if (authProvider.isAuthenticated) {
          return _authenticatedDestination(
            settings,
            authProvider,
            feedingPointProvider,
            profileProvider,
          );
        }
        return _buildRoute(settings, (_) => const HomeScreen());
    }
  }

  static Route<void> _authenticatedDestination(
    RouteSettings settings,
    AuthProvider authProvider,
    FeedingPointProvider feedingPointProvider,
    ProfileProvider profileProvider,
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
    );
  }

  static Route<void> _protectedDashboard(
    RouteSettings settings,
    AuthProvider authProvider,
    FeedingPointProvider feedingPointProvider,
    DashboardRole requestedRole,
    ProfileProvider profileProvider,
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
      );
    }
    return _buildDashboardRoute(
      settings,
      authProvider,
      feedingPointProvider,
      requestedRole,
      profileProvider,
    );
  }

  static Route<void> _buildDashboardRoute(
    RouteSettings settings,
    AuthProvider authProvider,
    FeedingPointProvider feedingPointProvider,
    DashboardRole role,
    ProfileProvider profileProvider,
  ) => _buildRoute(
    settings,
    (_) => DashboardScreen(
      role: role,
      authProvider: authProvider,
      feedingPointProvider: feedingPointProvider,
      profileProvider: profileProvider,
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
