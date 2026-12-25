import 'package:strayspark/models/dashboard_role.dart';

/// Named route identifiers used across StraySpark navigation.
abstract final class AppRoutes {
  static const String splash = '/splash';
  static const String welcome = '/welcome';
  static const String onboarding = '/onboarding';
  static const String home = '/home';
  static const String login = '/login';
  static const String registration = '/register';
  static const String forgotPassword = '/forgot-password';
  static const String resetPassword = '/reset-password';
  static const String roleSelection = '/role-selection';
  static const String dashboardRoles = '/dashboards';
  static const String administratorDashboard = '/dashboard/administrator';
  static const String volunteerDashboard = '/dashboard/volunteer';
  static const String communityMemberDashboard = '/dashboard/community-member';
  static const String feedingPoints = '/feeding-points';
  static const String feedingMap = '/feeding-map';
  static const String volunteers = '/volunteers';
  static const String profile = '/profile';
  static const String feedingSchedules = '/feeding-schedules';
  static const String foodInventory = '/food-inventory';
  static const String supplyRequests = '/supply-requests';
  static const String notifications = '/notifications';
  static const String analytics = '/analytics';

  static String dashboardFor(DashboardRole role) => switch (role) {
    DashboardRole.administrator => administratorDashboard,
    DashboardRole.volunteer => volunteerDashboard,
    DashboardRole.communityMember => communityMemberDashboard,
  };
}
