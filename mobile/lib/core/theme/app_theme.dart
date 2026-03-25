import 'package:flutter/material.dart';

class AppColors {
  // Brand
  static const primary     = Color(0xFF5865F2);
  static const primaryDark = Color(0xFF4752C4);

  // Light theme
  static const lightBg        = Color(0xFFFFFFFF);
  static const lightSurface   = Color(0xFFF1F3F5);
  static const lightBubbleOut = Color(0xFF5865F2);
  static const lightBubbleIn  = Color(0xFFFFFFFF);
  static const lightText      = Color(0xFF1A1A2E);
  static const lightTextSec   = Color(0xFF72767D);
  static const lightDivider   = Color(0xFFE3E5E8);

  // Dark theme
  static const darkBg        = Color(0xFF1A1B1E);
  static const darkSurface   = Color(0xFF2B2D31);
  static const darkSurfaceEl = Color(0xFF313338);
  static const darkBubbleOut = Color(0xFF5865F2);
  static const darkBubbleIn  = Color(0xFF2B2D31);
  static const darkText      = Color(0xFFDCDDDE);
  static const darkTextSec   = Color(0xFF949BA4);
  static const darkDivider   = Color(0xFF1E1F22);

  // Status
  static const online  = Color(0xFF3BA55C);
  static const offline = Color(0xFF747F8D);
  static const unread  = Color(0xFF5865F2);
}

class AppTheme {
  static ThemeData light() {
    return ThemeData(
      useMaterial3:    true,
      brightness:      Brightness.light,
      colorScheme:     ColorScheme.light(
        primary:       AppColors.primary,
        surface:       AppColors.lightSurface,
        background:    AppColors.lightBg,
        onPrimary:     Colors.white,
        onSurface:     AppColors.lightText,
        outline:       AppColors.lightDivider,
      ),
      scaffoldBackgroundColor: AppColors.lightBg,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.lightSurface,
        foregroundColor: AppColors.lightText,
        elevation:       0,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          color:       AppColors.lightText,
          fontSize:    17,
          fontWeight:  FontWeight.w600,
        ),
      ),
      textTheme: _textTheme(AppColors.lightText, AppColors.lightTextSec),
      dividerColor: AppColors.lightDivider,
    );
  }

  static ThemeData dark() {
    return ThemeData(
      useMaterial3:    true,
      brightness:      Brightness.dark,
      colorScheme:     ColorScheme.dark(
        primary:       AppColors.primary,
        surface:       AppColors.darkSurface,
        background:    AppColors.darkBg,
        onPrimary:     Colors.white,
        onSurface:     AppColors.darkText,
        outline:       AppColors.darkDivider,
      ),
      scaffoldBackgroundColor: AppColors.darkBg,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.darkSurface,
        foregroundColor: AppColors.darkText,
        elevation:       0,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          color:       AppColors.darkText,
          fontSize:    17,
          fontWeight:  FontWeight.w600,
        ),
      ),
      textTheme: _textTheme(AppColors.darkText, AppColors.darkTextSec),
      dividerColor: AppColors.darkDivider,
    );
  }

  static TextTheme _textTheme(Color primary, Color secondary) {
    return TextTheme(
      bodyLarge:   TextStyle(color: primary,   fontSize: 16),
      bodyMedium:  TextStyle(color: primary,   fontSize: 14),
      bodySmall:   TextStyle(color: secondary, fontSize: 12),
      titleLarge:  TextStyle(color: primary,   fontSize: 20, fontWeight: FontWeight.w600),
      titleMedium: TextStyle(color: primary,   fontSize: 16, fontWeight: FontWeight.w600),
      labelSmall:  TextStyle(color: secondary, fontSize: 11),
    );
  }
}
