import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';
import 'app_spacing.dart';
import 'app_radius.dart';
import 'app_text_styles.dart';
import 'app_motion.dart';
import 'app_palette.dart';

/// Light and dark theme data for the app, built from the design-system tokens
/// in [AppColors], [AppSpacing], [AppRadius] and [AppTextStyles].
///
/// Light: `bg` page, white `card` surfaces, brand `blue` accent.
/// Dark: deep-navy (`ink`) surfaces with the lighter `blueLight` accent.
class AppTheme {
  AppTheme._();

  // ── Dark color scheme ───────────────────────────────────────────
  static const Color _darkBackground = AppColors.darkBackground;
  static const Color _darkSurface = AppColors.darkSurface;
  static const Color _darkPrimary = AppColors.darkPrimary;
  static const Color _darkOnPrimary = AppColors.darkOnPrimary;
  static const Color _darkTextPrimary = AppColors.darkTextPrimary;
  static const Color _darkTextMuted = AppColors.darkTextMuted;
  static const Color _darkBorder = AppColors.darkBorder;
  static const Color _darkSurfaceMuted = AppColors.darkSurfaceMuted;

  static ThemeData get light => ThemeData(
    useMaterial3: true,
    colorScheme: const ColorScheme.light(
      primary: AppColors.primary,
      onPrimary: AppColors.onPrimary,
      secondary: AppColors.primary,
      onSecondary: AppColors.onPrimary,
      surface: AppColors.surface,
      onSurface: AppColors.textPrimary,
      error: AppColors.error,
      onError: AppColors.onPrimary,
    ),
    scaffoldBackgroundColor: AppColors.background,
    textTheme: GoogleFonts.interTextTheme().copyWith(
      displayLarge: AppTextStyles.display.copyWith(color: AppColors.textPrimary),
      displayMedium: AppTextStyles.h1.copyWith(color: AppColors.textPrimary),
      headlineMedium: AppTextStyles.h2.copyWith(color: AppColors.textPrimary),
      headlineSmall: AppTextStyles.h2.copyWith(color: AppColors.textPrimary),
      bodyLarge: AppTextStyles.body.copyWith(color: AppColors.textPrimary),
      bodyMedium: AppTextStyles.body.copyWith(color: AppColors.textPrimary),
      bodySmall: AppTextStyles.caption.copyWith(color: AppColors.textMuted),
      labelLarge: AppTextStyles.button.copyWith(color: AppColors.onPrimary),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.surface,
      foregroundColor: AppColors.textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      iconTheme: IconThemeData(color: AppColors.textPrimary),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        minimumSize: const Size(0, 52),
        padding: EdgeInsets.symmetric(horizontal: AppSpacing.xl),
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
        disabledBackgroundColor: AppColors.surfaceMuted,
        disabledForegroundColor: AppColors.textMuted,
        elevation: 0,
        shadowColor: Colors.transparent,
        textStyle: AppTextStyles.button,
        shape: const StadiumBorder(),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 52),
        padding: EdgeInsets.symmetric(horizontal: AppSpacing.xl),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.primary,
        elevation: 0,
        textStyle: AppTextStyles.button,
        side: const BorderSide(color: AppColors.primary, width: 1.5),
        shape: const StadiumBorder(),
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.primary,
      linearTrackColor: AppColors.surfaceMuted,
      circularTrackColor: AppColors.surfaceMuted,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surfaceMuted,
      contentPadding: EdgeInsets.symmetric(
        horizontal: AppSpacing.base,
        vertical: AppSpacing.md,
      ),
      border: OutlineInputBorder(
        borderRadius: AppRadius.lgBorder,
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: AppRadius.lgBorder,
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: AppRadius.lgBorder,
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: AppRadius.lgBorder,
        borderSide: const BorderSide(color: AppColors.error, width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: AppRadius.lgBorder,
        borderSide: const BorderSide(color: AppColors.error, width: 1.5),
      ),
      hintStyle: AppTextStyles.body.copyWith(color: AppColors.textMuted),
    ),
    cardTheme: CardThemeData(
      color: AppColors.surface,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.xlBorder,
        side: const BorderSide(color: AppColors.border, width: 1.0),
      ),
      margin: EdgeInsets.zero,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.surfaceMuted,
      selectedColor: AppColors.primary,
      disabledColor: AppColors.background,
      secondarySelectedColor: AppColors.primary,
      labelStyle: AppTextStyles.caption.copyWith(color: AppColors.navy),
      secondaryLabelStyle: AppTextStyles.caption.copyWith(
        color: AppColors.onPrimary,
      ),
      padding: EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      side: BorderSide.none,
      shape: const StadiumBorder(),
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: AppColors.surface,
      selectedItemColor: AppColors.primary,
      unselectedItemColor: AppColors.textMuted,
      type: BottomNavigationBarType.fixed,
      elevation: 0,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface,
      indicatorColor: AppColors.surfaceMuted,
      elevation: 0,
      labelTextStyle: WidgetStatePropertyAll(AppTextStyles.navLabel),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.navy,
      contentTextStyle: AppTextStyles.body.copyWith(color: AppColors.onPrimary),
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.mdBorder),
      insetPadding: EdgeInsets.fromLTRB(
        AppSpacing.base,
        0,
        AppSpacing.base,
        88,
      ),
    ),
    dividerTheme: const DividerThemeData(color: AppColors.border, thickness: 1),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: <TargetPlatform, PageTransitionsBuilder>{
        TargetPlatform.android: AppPageTransitionsBuilder(),
        TargetPlatform.iOS: AppPageTransitionsBuilder(),
      },
    ),
    extensions: const <ThemeExtension<dynamic>>[AppPalette.light],
  );

  static ThemeData get dark => ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: const ColorScheme.dark(
      primary: _darkPrimary,
      onPrimary: _darkOnPrimary,
      secondary: _darkPrimary,
      onSecondary: _darkOnPrimary,
      surface: _darkSurface,
      onSurface: _darkTextPrimary,
      error: AppColors.error,
      onError: _darkTextPrimary,
    ),
    scaffoldBackgroundColor: _darkBackground,
    textTheme: GoogleFonts.interTextTheme().copyWith(
      displayLarge: AppTextStyles.display.copyWith(color: _darkTextPrimary),
      displayMedium: AppTextStyles.h1.copyWith(color: _darkTextPrimary),
      headlineMedium: AppTextStyles.h2.copyWith(color: _darkTextPrimary),
      headlineSmall: AppTextStyles.h2.copyWith(color: _darkTextPrimary),
      bodyLarge: AppTextStyles.body.copyWith(color: _darkTextPrimary),
      bodyMedium: AppTextStyles.body.copyWith(color: _darkTextPrimary),
      bodySmall: AppTextStyles.caption.copyWith(color: _darkTextMuted),
      labelLarge: AppTextStyles.button,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: _darkSurface,
      foregroundColor: _darkTextPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      iconTheme: IconThemeData(color: _darkTextPrimary),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        minimumSize: const Size(0, 52),
        padding: EdgeInsets.symmetric(horizontal: AppSpacing.xl),
        backgroundColor: _darkPrimary,
        foregroundColor: _darkOnPrimary,
        disabledBackgroundColor: _darkSurfaceMuted,
        disabledForegroundColor: _darkTextMuted,
        elevation: 0,
        shadowColor: Colors.transparent,
        textStyle: AppTextStyles.button,
        shape: const StadiumBorder(),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 52),
        padding: EdgeInsets.symmetric(horizontal: AppSpacing.xl),
        backgroundColor: _darkSurface,
        foregroundColor: _darkPrimary,
        elevation: 0,
        textStyle: AppTextStyles.button,
        side: const BorderSide(color: _darkPrimary, width: 1.5),
        shape: const StadiumBorder(),
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: _darkPrimary,
      linearTrackColor: _darkSurfaceMuted,
      circularTrackColor: _darkSurfaceMuted,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: _darkSurfaceMuted,
      contentPadding: EdgeInsets.symmetric(
        horizontal: AppSpacing.base,
        vertical: AppSpacing.md,
      ),
      border: OutlineInputBorder(
        borderRadius: AppRadius.lgBorder,
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: AppRadius.lgBorder,
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: AppRadius.lgBorder,
        borderSide: const BorderSide(color: _darkPrimary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: AppRadius.lgBorder,
        borderSide: const BorderSide(color: AppColors.error, width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: AppRadius.lgBorder,
        borderSide: const BorderSide(color: AppColors.error, width: 1.5),
      ),
      hintStyle: AppTextStyles.body.copyWith(color: _darkTextMuted),
    ),
    cardTheme: CardThemeData(
      color: _darkSurface,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.xlBorder,
        side: const BorderSide(color: _darkBorder, width: 1.0),
      ),
      margin: EdgeInsets.zero,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: _darkSurfaceMuted,
      selectedColor: _darkPrimary,
      disabledColor: _darkBackground,
      secondarySelectedColor: _darkPrimary,
      labelStyle: AppTextStyles.caption.copyWith(color: _darkTextPrimary),
      secondaryLabelStyle: AppTextStyles.caption.copyWith(
        color: _darkOnPrimary,
      ),
      padding: EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      side: BorderSide.none,
      shape: const StadiumBorder(),
    ),
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: _darkSurface,
      selectedItemColor: _darkPrimary,
      unselectedItemColor: _darkTextMuted,
      type: BottomNavigationBarType.fixed,
      elevation: 0,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: _darkSurface,
      indicatorColor: _darkSurfaceMuted,
      elevation: 0,
      labelTextStyle: WidgetStatePropertyAll(AppTextStyles.navLabel),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: _darkSurfaceMuted,
      contentTextStyle: AppTextStyles.body.copyWith(color: _darkTextPrimary),
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.mdBorder),
      insetPadding: EdgeInsets.fromLTRB(
        AppSpacing.base,
        0,
        AppSpacing.base,
        88,
      ),
    ),
    dividerTheme: const DividerThemeData(color: _darkBorder, thickness: 1),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: <TargetPlatform, PageTransitionsBuilder>{
        TargetPlatform.android: AppPageTransitionsBuilder(),
        TargetPlatform.iOS: AppPageTransitionsBuilder(),
      },
    ),
    extensions: const <ThemeExtension<dynamic>>[AppPalette.dark],
  );
}
