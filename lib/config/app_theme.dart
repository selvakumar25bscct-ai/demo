import 'package:material_ui/material_ui.dart';
import 'package:strayspark/constants/app_constants.dart';

/// StraySpark brand colors shared by light and dark themes.
abstract final class AppColors {
  static const Color primaryGreen = Color(0xFF238B57);
  static const Color secondaryOrange = Color(0xFFF4A340);
  static const Color background = Color(0xFFF7FAF7);
  static const Color text = Color(0xFF24332A);
  static const Color white = Color(0xFFFFFFFF);

  static const Color darkBackground = Color(0xFF141E18);
  static const Color darkSurface = Color(0xFF202C24);
  static const Color darkText = Color(0xFFE8EFEA);
}

/// Centralized Material Design 3 design system for StraySpark.
abstract final class AppTheme {
  static const Color seedColor = AppColors.primaryGreen;

  static ThemeData light() => _buildTheme(.light);

  static ThemeData dark() => _buildTheme(.dark);

  static ThemeData _buildTheme(Brightness brightness) {
    final isLight = brightness == Brightness.light;
    final primary = isLight ? AppColors.primaryGreen : const Color(0xFF77D39A);
    final secondary = isLight
        ? AppColors.secondaryOrange
        : const Color(0xFFFFC16C);
    final background = isLight
        ? AppColors.background
        : AppColors.darkBackground;
    final surface = isLight ? AppColors.white : AppColors.darkSurface;
    final foreground = isLight ? AppColors.text : AppColors.darkText;
    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: seedColor,
          brightness: brightness,
        ).copyWith(
          primary: primary,
          onPrimary: isLight ? AppColors.white : const Color(0xFF0A2E1A),
          primaryContainer: isLight
              ? const Color(0xFFDDF2E5)
              : const Color(0xFF214C33),
          onPrimaryContainer: isLight
              ? const Color(0xFF123D27)
              : const Color(0xFFDDF2E5),
          secondary: secondary,
          onSecondary: AppColors.text,
          secondaryContainer: isLight
              ? const Color(0xFFFFE9C9)
              : const Color(0xFF5A3D18),
          onSecondaryContainer: isLight
              ? AppColors.text
              : const Color(0xFFFFE9C9),
          surface: surface,
          onSurface: foreground,
          onSurfaceVariant: isLight
              ? const Color(0xFF59695F)
              : const Color(0xFFB7C7BC),
          outline: const Color(0xFF829188),
          outlineVariant: isLight
              ? const Color(0xFFDCE5DE)
              : const Color(0xFF39483E),
          surfaceContainerLowest: surface,
          surfaceContainerLow: background,
          surfaceContainer: isLight
              ? const Color(0xFFF0F5F0)
              : const Color(0xFF1A251E),
        );
    final textTheme = _textTheme(colorScheme);
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppConstants.radiusMd),
      borderSide: BorderSide(color: colorScheme.outlineVariant),
    );
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppConstants.radiusMd),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: background,
      textTheme: textTheme,
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: colorScheme.primary,
        selectionColor: colorScheme.primary.withValues(alpha: 0.28),
        selectionHandleColor: colorScheme.primary,
      ),
      iconTheme: IconThemeData(
        color: colorScheme.primary,
        size: AppConstants.iconSizeMd,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: foreground,
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: textTheme.titleLarge,
        iconTheme: IconThemeData(
          color: foreground,
          size: AppConstants.iconSizeMd,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colorScheme.primary,
          foregroundColor: colorScheme.onPrimary,
          minimumSize: const Size(64, AppConstants.controlHeight),
          padding: const EdgeInsets.symmetric(
            horizontal: AppConstants.spacingLg,
          ),
          shape: buttonShape,
          textStyle: textTheme.labelLarge,
          elevation: 0,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colorScheme.primary,
          foregroundColor: colorScheme.onPrimary,
          minimumSize: const Size(64, AppConstants.controlHeight),
          padding: const EdgeInsets.symmetric(
            horizontal: AppConstants.spacingLg,
          ),
          shape: buttonShape,
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colorScheme.primary,
          minimumSize: const Size(64, AppConstants.controlHeight),
          padding: const EdgeInsets.symmetric(
            horizontal: AppConstants.spacingLg,
          ),
          shape: buttonShape,
          side: BorderSide(color: colorScheme.outlineVariant),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colorScheme.primary,
          minimumSize: const Size(64, AppConstants.controlHeight),
          padding: const EdgeInsets.symmetric(
            horizontal: AppConstants.spacingMd,
          ),
          shape: buttonShape,
          textStyle: textTheme.labelLarge,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        shadowColor: colorScheme.shadow,
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppConstants.radiusLg),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppConstants.spacingMd,
          vertical: AppConstants.spacingMd,
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
        labelStyle: textTheme.bodyMedium?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
        prefixIconColor: colorScheme.onSurfaceVariant,
        suffixIconColor: colorScheme.onSurfaceVariant,
        border: fieldBorder,
        enabledBorder: fieldBorder,
        focusedBorder: fieldBorder.copyWith(
          borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
        ),
        errorBorder: fieldBorder.copyWith(
          borderSide: BorderSide(color: colorScheme.error),
        ),
        focusedErrorBorder: fieldBorder.copyWith(
          borderSide: BorderSide(color: colorScheme.error, width: 1.5),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: colorScheme.primary,
          minimumSize: const Size(48, 48),
          shape: const CircleBorder(),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppConstants.radiusMd),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colorScheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: colorScheme.primary,
        linearTrackColor: colorScheme.primaryContainer,
      ),
    );
  }

  static TextTheme _textTheme(ColorScheme colorScheme) {
    final typography = Typography.material2021(colorScheme: colorScheme);
    final rawBase = colorScheme.brightness == Brightness.dark
        ? typography.white
        : typography.black;
    final base = rawBase.apply(
      bodyColor: colorScheme.onSurface,
      displayColor: colorScheme.onSurface,
    );
    return base.copyWith(
      displayLarge: base.displayLarge?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -1.5,
      ),
      displayMedium: base.displayMedium?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.75,
      ),
      headlineLarge: base.headlineLarge?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
      ),
      headlineMedium: base.headlineMedium?.copyWith(
        fontWeight: FontWeight.w700,
      ),
      titleLarge: base.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      titleMedium: base.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      bodyLarge: base.bodyLarge?.copyWith(height: 1.5),
      bodyMedium: base.bodyMedium?.copyWith(height: 1.45),
      labelLarge: base.labelLarge?.copyWith(fontWeight: FontWeight.w600),
    );
  }
}
