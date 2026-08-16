import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';

class Palette {
  static const paper = Color(0xFFE6ECEF);
  static const card = Color(0xFFFFFFFF);
  static const ink = Color(0xFF132029);
  static const ink2 = Color(0xFF43596B);
  static const muted = Color(0xFF7C8FA0);
  static const line = Color(0xFFD3DDE3);
  static const route = Color(0xFF0B6E75);
  static const routeDark = Color(0xFF084F55);
  static const signal = Color(0xFF00B8C4);
  static const effort = Color(0xFFE4572E);
  static const valid = Color(0xFF2E9E5B);
  static const warn = Color(0xFFC7411F);
  static const gold = Color(0xFFC08A2E);
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: Palette.route,
      primary: Palette.route,
      secondary: Palette.effort,
      surface: Palette.card,
    ),
    scaffoldBackgroundColor: Palette.paper,
  );

  OutlineInputBorder border(Color c, [double w = 1.5]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: c, width: w),
      );

  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: Palette.ink, displayColor: Palette.ink),
    appBarTheme: const AppBarTheme(
      backgroundColor: Palette.paper,
      foregroundColor: Palette.ink,
      elevation: 0,
      scrolledUnderElevation: 0.5,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: Palette.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Palette.line),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(50),
        side: const BorderSide(color: Palette.line, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Palette.card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      enabledBorder: border(Palette.line),
      border: border(Palette.line),
      focusedBorder: border(Palette.signal, 2),
      errorBorder: border(Palette.warn),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Palette.card,
      indicatorColor: Palette.route.withValues(alpha: 0.12),
      height: 66,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
    ),
    dividerTheme: const DividerThemeData(color: Palette.line, thickness: 1, space: 1),
  );
}

/// Angka metrik memakai figur tabular supaya digit tidak bergeser
/// saat nilai berubah tiap detik.
const metricStyle = TextStyle(
  fontSize: 56,
  fontWeight: FontWeight.w700,
  height: 0.95,
  letterSpacing: -1,
  fontFeatures: [FontFeature.tabularFigures()],
);

const metricSmall = TextStyle(
  fontSize: 24,
  fontWeight: FontWeight.w700,
  height: 1,
  fontFeatures: [FontFeature.tabularFigures()],
);

const labelStyle = TextStyle(
  fontSize: 10,
  letterSpacing: 1.4,
  color: Palette.muted,
  fontWeight: FontWeight.w500,
);

const monoStyle = TextStyle(
  fontFamily: 'monospace',
  fontSize: 12,
  height: 1.7,
  color: Palette.ink2,
);
