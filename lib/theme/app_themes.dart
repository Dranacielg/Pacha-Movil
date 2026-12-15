import 'package:flutter/material.dart';

class AppThemes {
  static const Color lightBackground = Color(0xFFF6F5FA);
  static const Color violetAccent = Color(0xFF6750A4);

  static final ThemeData lightTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: lightBackground,
    colorScheme: ColorScheme.fromSeed(
      seedColor: violetAccent,
      brightness: Brightness.light,
      surface: Colors.white,
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );

  static final ThemeData darkTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: const Color(0xFF121118),
    colorScheme: ColorScheme.fromSeed(
      seedColor: violetAccent,
      brightness: Brightness.dark,
      surface: const Color(0xFF1E1C28),
    ),
    cardTheme: CardThemeData(
      color: const Color(0xFF1E1C28),
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}