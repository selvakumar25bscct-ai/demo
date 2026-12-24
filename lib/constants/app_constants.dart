/// Application-wide compile-time constants.
abstract final class AppConstants {
  static const String appName = String.fromEnvironment(
    'APP_NAME',
    defaultValue: 'StraySpark',
  );
  static const String tagline =
      'Feed Together. Care Together. Make Every Life Count.';
  static const String appReadyMessage =
      'Material Design 3 is configured and ready.';
  static const String androidPackageId = 'com.strayspark.strayspark';

  // Layout spacing and shape constants (in logical pixels).
  static const double spacingXs = 4;
  static const double spacingSm = 8;
  static const double spacingMd = 16;
  static const double spacingLg = 24;
  static const double spacingXl = 32;
  static const double spacing2xl = 48;

  static const double radiusSm = 8;
  static const double radiusMd = 16;
  static const double radiusLg = 24;
  static const double radiusPill = 999;

  static const double iconSizeSm = 20;
  static const double iconSizeMd = 24;
  static const double iconSizeLg = 32;
  static const double controlHeight = 52;
  static const double brandIconSize = 56;
}
