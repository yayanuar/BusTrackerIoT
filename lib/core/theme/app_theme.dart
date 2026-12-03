import 'package:flutter/material.dart';

/// Single source of truth for brand colours (previously redeclared in every file).
class AppColors {
  AppColors._();

  static const Color brand = Color(0xFFCA0026);
  static const Color primary = brand;
  static const Color lightRed = Color(0xFFFFF0F2);
  static const Color softRed = Color(0xFFFFE5E9);
  static const Color background = Color(0xFFF8F8F8);
  static const Color darkText = Color(0xFF222222);
  static const Color greyText = Color(0xFF777777);
  static const Color border = Color(0xFFEEEEEE);
  static const Color green = Color(0xFF2E9B5B);
  static const Color greenSurface = Color(0xFFEAF7EF);
  static const Color stale = Color(0xFF9E9E9E);

  static Color text(BuildContext c) => Theme.of(c).colorScheme.onSurface;
  static Color subtext(BuildContext c) =>
      Theme.of(c).colorScheme.onSurface.withValues(alpha: .68);
  static Color accent(BuildContext c) => Theme.of(c).colorScheme.primary;
  static Color accentSurface(BuildContext c) =>
      Theme.of(c).colorScheme.primary.withValues(alpha: .09);
  static Color card(BuildContext c) => Theme.of(c).cardColor;
  static Color borderOf(BuildContext c) => Theme.of(c).dividerColor;
}

class AppTheme {
  AppTheme._();

  static ThemeData light() => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.brand,
          brightness: Brightness.light,
        ).copyWith(primary: AppColors.brand),
        scaffoldBackgroundColor: AppColors.background,
        cardColor: Colors.white,
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.background,
          foregroundColor: AppColors.darkText,
          elevation: 0,
          scrolledUnderElevation: 0,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(backgroundColor: AppColors.brand),
        ),
        snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      );
}

Color colorFromHex(String hex, {Color fallback = AppColors.brand}) {
  final cleaned = hex.replaceAll('#', '').trim();
  if (cleaned.length != 6) return fallback;
  final value = int.tryParse('FF$cleaned', radix: 16);
  return value == null ? fallback : Color(value);
}
