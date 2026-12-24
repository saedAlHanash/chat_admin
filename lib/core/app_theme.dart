import 'package:fitness_admin_chat/core/strings/app_color_manager.dart';
import 'package:flutter/material.dart';

const primaryColor = AppColorManager.black;
const secondaryColor = AppColorManager.secondColor;

MaterialColor primarySwatch = const MaterialColor(0xFF6340D6, {
  0: Color(0xFFFFFFFF),
  50: Color(0xFF6340D6),
  100: Color(0xFF6340D6),
  200: Color(0xFF6340D6),
  300: Color(0xFF6340D6),
  400: Color(0xFF6340D6),
  500: Color(0xFF6340D6),
  600: Color(0xFF6340D6),
  700: Color(0xFF6340D6),
  800: Color(0xFF6340D6),
  900: Color(0xFF6340D6),
});

Color lightBackgroundColor = const Color(0xFF6340D6);
Color darkGrey = const Color(0xFF9D9D9D);
Color lightGray = const Color(0xFFF3F3F3);

ThemeData get lightTheme => ThemeData(
      fontFamily: 'Almarai',
      brightness: Brightness.light,
      primaryColor: AppColorManager.mainColor,
      scaffoldBackgroundColor: const Color(0xFFF2F3F7),
      cardColor: Colors.white,
      dividerColor: const Color(0xFFE5E7EB),
      shadowColor: const Color(0x1F1E1B4B),
      useMaterial3: true,
      appBarTheme: const AppBarTheme(
        elevation: 0.0,
        actionsIconTheme: IconThemeData(color: Colors.white),
        iconTheme: IconThemeData(color: Colors.white),
        foregroundColor: Colors.white,
        backgroundColor: AppColorManager.mainColor,
      ),
      colorScheme: const ColorScheme.light(
        primary: AppColorManager.mainColor,
        secondary: Color(0xFF54BECA),
        surface: Colors.white,
        surfaceContainerHighest: Color(0xFFF1F5F9),
        onSurface: Color(0xFF1E1B4B),
        onSurfaceVariant: Color(0xFF64748B),
        outlineVariant: Color(0x0E000000),
        error: Color(0xFFEF4444),
      ),
    );

ThemeData get darkTheme => ThemeData(
      fontFamily: 'Almarai',
      brightness: Brightness.dark,
      primaryColor: const Color(0xFF9F8BFF),
      scaffoldBackgroundColor: const Color(0xFF0F1117),
      cardColor: const Color(0xFF181B25),
      dividerColor: const Color(0xFF262B3A),
      shadowColor: const Color(0x59000000),
      useMaterial3: true,
      appBarTheme: const AppBarTheme(
        elevation: 0.0,
        actionsIconTheme: IconThemeData(color: Colors.white),
        iconTheme: IconThemeData(color: Colors.white),
        foregroundColor: Colors.white,
        backgroundColor: Color(0xFF151822),
      ),
      colorScheme: const ColorScheme.dark(
        primary: Color(0xFF9F8BFF),
        secondary: Color(0xFF54BECA),
        surface: Color(0xFF181B25),
        surfaceContainerHighest: Color(0xFF222736),
        onSurface: Color(0xFFF1F5F9),
        onSurfaceVariant: Color(0xFF94A3B8),
        outlineVariant: Color(0x12FFFFFF),
        error: Color(0xFFEF4444),
      ),
    );
