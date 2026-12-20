import 'package:flutter/material.dart';

class AppTheme {
  // Primary Clinical Crimson Colors
  static const Color primaryRed = Color(0xFF8B1515);
  static const Color darkRed = Color(0xFF6B1111);
  static const Color crimson = Color(0xFF991B1B);
  static const Color deepCrimson = Color(0xFF5C0E0E);
  static const Color accentRed = Color(0xFFDC2626);
  static const Color softRedBg = Color(0xFFFEF2F2);
  static const Color softRedPill = Color(0xFFFEE2E2);
  static const Color borderRed = Color(0xFFFECACA);

  // Background and Surfaces
  static const Color background = Color(0xFFF1F3F6);
  static const Color surface = Colors.white;
  static const Color surfaceWell = Color(0xFFF8FAFC);
  static const Color cardBorder = Color(0xFFE2E8F0);
  static const Color divider = Color(0xFFE2E8F0);

  // Dark Telemetry Instrument Palette
  static const Color telemetryBg = Color(0xFF0F172A);
  static const Color telemetrySurface = Color(0xFF1E293B);
  static const Color telemetryBorder = Color(0xFF334155);

  // Status & Telemetry Colors
  static const Color green = Color(0xFF059669);
  static const Color lightGreen = Color(0xFFECFDF5);
  static const Color borderGreen = Color(0xFFA7F3D0);
  static const Color emerald = Color(0xFF10B981);
  static const Color cyan = Color(0xFF0284C7);
  static const Color lightCyan = Color(0xFFF0F9FF);
  static const Color borderCyan = Color(0xFFBAE6FD);
  static const Color amber = Color(0xFFD97706);
  static const Color lightAmber = Color(0xFFFFFBEB);
  static const Color borderAmber = Color(0xFFFDE68A);

  // Text Colors
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF475569);
  static const Color textMuted = Color(0xFF64748B);
  static const Color textLight = Color(0xFF94A3B8);

  // ECG Colors
  static const Color ecgRed = Color(0xFF8B1515);
  static const Color ecgPaper = Color(0xFFFFF8F8);
  static const Color ecgGrid = Color(0xFFF3D2D2);

  // Shared Gradients & Text Styles
  static const LinearGradient crimsonGradient = LinearGradient(
    colors: [crimson, darkRed],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const TextStyle tabularStyle = TextStyle(
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static BoxDecoration panelDecoration({
    Color color = surface,
    Color borderColor = cardBorder,
    double radius = 14,
    double borderWidth = 1,
  }) {
    return BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: borderColor, width: borderWidth),
    );
  }

  static BoxDecoration wellDecoration({
    Color color = surfaceWell,
    Color borderColor = cardBorder,
    double radius = 10,
  }) {
    return BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: borderColor, width: 1),
    );
  }

  static ThemeData get theme {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: background,
      primaryColor: primaryRed,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primaryRed,
        primary: primaryRed,
        secondary: cyan,
        surface: surface,
      ),
      fontFamily: 'Pretendard',
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: cardBorder, width: 1),
        ),
      ),
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w800,
          color: textPrimary,
          letterSpacing: -0.5,
        ),
        headlineMedium: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: textPrimary,
          letterSpacing: -0.3,
        ),
        titleLarge: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: textPrimary,
        ),
        titleMedium: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: textPrimary,
        ),
        bodyLarge: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: textPrimary,
        ),
        bodyMedium: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w400,
          color: textSecondary,
        ),
        bodySmall: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w400,
          color: textMuted,
        ),
      ),
    );
  }
}
