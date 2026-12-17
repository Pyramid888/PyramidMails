import 'package:flutter/material.dart';

const String kAppName = 'PyramidMail';
const Color kAccent = Color(0xFF3E91FF);
const double kRadius = 24;

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final bg = dark ? const Color(0xFF0F0F11) : const Color(0xFFF3F4F6);
  final primary = dark ? const Color(0xFF6AAEFF) : kAccent;
  final scheme = ColorScheme.fromSeed(seedColor: kAccent, brightness: b).copyWith(
    primary: primary,
    surface: dark ? const Color(0xFF1C1C1F) : Colors.white,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: b,
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: primary,
      foregroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

/// Couleur des « cartes » (blanc en clair, gris foncé en sombre).
Color cardColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark ? const Color(0xFF1C1C1F) : Colors.white;
