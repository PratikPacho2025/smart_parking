import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';
import 'app_spacing.dart';

class AppTheme {
  static ThemeData get lightTheme {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.teal,
      onPrimary: Colors.white,
      secondary: AppColors.mint,
      onSecondary: Colors.white,
      error: AppColors.occupied,
      onError: Colors.white,
      surface: AppColors.lightSurface,
      onSurface: Color(0xFF172026),
    );

    return _buildTheme(
      colorScheme: colorScheme,
      scaffoldColor: AppColors.lightBackground,
      cardColor: AppColors.lightSurface,
      shadowColor: Colors.black.withValues(alpha: 0.08),
    );
  }

  static ThemeData get darkTheme {
    const colorScheme = ColorScheme(
      brightness: Brightness.dark,
      primary: Color(0xFF2EC4B6),
      onPrimary: Color(0xFF072227),
      secondary: Color(0xFF84DCC6),
      onSecondary: Color(0xFF072227),
      error: Color(0xFFFF6B6B),
      onError: Colors.black,
      surface: AppColors.darkSurface,
      onSurface: AppColors.textPrimaryDark,
    );

    return _buildTheme(
      colorScheme: colorScheme,
      scaffoldColor: AppColors.darkBackground,
      cardColor: AppColors.darkSurface,
      shadowColor: Colors.black.withValues(alpha: 0.25),
    );
  }

  static ThemeData _buildTheme({
    required ColorScheme colorScheme,
    required Color scaffoldColor,
    required Color cardColor,
    required Color shadowColor,
  }) {
    final isDark = colorScheme.brightness == Brightness.dark;
    final baseText = GoogleFonts.manropeTextTheme();

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldColor,
      shadowColor: shadowColor,
      textTheme: baseText.copyWith(
        displayLarge: baseText.displayLarge?.copyWith(
          color: isDark ? AppColors.textPrimaryDark : colorScheme.onSurface,
        ),
        displayMedium: baseText.displayMedium?.copyWith(
          color: isDark ? AppColors.textPrimaryDark : colorScheme.onSurface,
        ),
        displaySmall: baseText.displaySmall?.copyWith(
          color: isDark ? AppColors.textPrimaryDark : colorScheme.onSurface,
        ),
        headlineLarge: baseText.headlineLarge?.copyWith(
          color: isDark ? AppColors.textPrimaryDark : colorScheme.onSurface,
        ),
        headlineMedium: baseText.headlineMedium?.copyWith(
          fontWeight: FontWeight.w700,
          color: isDark ? AppColors.textPrimaryDark : colorScheme.onSurface,
        ),
        headlineSmall: baseText.headlineSmall?.copyWith(
          color: isDark ? AppColors.textPrimaryDark : colorScheme.onSurface,
        ),
        titleLarge: baseText.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          color: isDark ? AppColors.textPrimaryDark : colorScheme.onSurface,
        ),
        titleMedium: baseText.titleMedium?.copyWith(
          fontWeight: FontWeight.w600,
          color: isDark ? AppColors.textSecondaryDark : colorScheme.onSurface,
        ),
        titleSmall: baseText.titleSmall?.copyWith(
          color: isDark ? AppColors.textSecondaryDark : colorScheme.onSurface,
        ),
        bodyMedium: baseText.bodyMedium?.copyWith(
          color: isDark ? AppColors.textSecondaryDark : colorScheme.onSurface,
        ),
        bodyLarge: baseText.bodyLarge?.copyWith(
          height: 1.35,
          color: isDark ? AppColors.textPrimaryDark : colorScheme.onSurface,
        ),
        bodySmall: baseText.bodySmall?.copyWith(
          color: isDark ? AppColors.textSecondaryDark : colorScheme.onSurface,
        ),
        labelLarge: baseText.labelLarge?.copyWith(
          color: isDark ? AppColors.textPrimaryDark : colorScheme.onSurface,
        ),
      ),
      cardTheme: CardThemeData(
        color: cardColor,
        elevation: AppSpacing.elevationSm,
        shadowColor: shadowColor,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}