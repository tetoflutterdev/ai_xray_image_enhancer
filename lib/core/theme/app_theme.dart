import 'package:flutter/material.dart';

class AppTheme {
  AppTheme._();

  static const Color _bgDark = Color(0xFF0A0E14);
  static const Color _surfaceDark = Color(0xFF121822);
  static const Color _cardDark = Color(0xFF18202C);
  static const Color _primaryCyan = Color(0xFF00D4FF);
  static const Color _accentTeal = Color(0xFF10B981);
  static const Color _alertCoral = Color(0xFFFF5A5F);
  static const Color _borderSubtle = Color(0xFF263244);

  static ThemeData get darkTheme {
    final colorScheme = const ColorScheme.dark(
      primary: _primaryCyan,
      onPrimary: Color(0xFF041016),
      secondary: _accentTeal,
      onSecondary: Color(0xFF04140E),
      error: _alertCoral,
      surface: _surfaceDark,
      onSurface: Color(0xFFEAF0F6),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: _bgDark,
      cardTheme: CardThemeData(
        color: _cardDark,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: _borderSubtle),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: _bgDark,
        foregroundColor: Color(0xFFEAF0F6),
        elevation: 0,
        centerTitle: true,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: _primaryCyan,
          foregroundColor: const Color(0xFF041016),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFFEAF0F6),
          side: const BorderSide(color: _borderSubtle),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }
}