import 'package:flutter/material.dart';

/// Shared color, typography, and component tokens for the PreNest interface.
class AppTheme {
  AppTheme._();

  // Calm plum, lilac & soft lavender palette
  static const Color primaryTeal = Color(0xFF6B3FA0); // Plum primary
  static const Color primaryTealLight = Color(0xFFEDE6FA); // Soft lilac pill
  static const Color primaryTealDark = Color(0xFF4A2673); // Deep plum

  static const Color warmRose = Color(0xFF9C4F86); // Muted mauve-berry
  static const Color warmRoseLight = Color(0xFFF7EAF4); // Soft orchid blush
  static const Color warmRoseDark = Color(0xFF6E2F5C); // Deep mauve

  static const Color scaffoldBg = Color(0xFFF5F3F8); // Soft lavender-white canvas
  static const Color cardBg = Color(0xFFFFFFFF); // Pure soft white cards
  static const Color borderLight = Color(
    0xFFE8E3EF,
  ); // Whisper-soft lavender border
  static const Color textDark = Color(0xFF24182F); // Deep plum-charcoal
  static const Color textMuted = Color(0xFF6B6275); // Muted plum-grey
  static const Color surfaceMuted = Color(0xFFF1EDF8); // Soft lilac surface

  // Pastel surface tints
  static const Color tintLilac = Color(0xFFEDE6FA);
  static const Color tintPeach = Color(0xFFFCEBDD);
  static const Color tintMint = Color(0xFFE2F3EC);
  static const Color tintSky = Color(0xFFE3EFFB);
  static const Color tintBlush = Color(0xFFFBE8F0);

  // Layout tokens
  static const double radiusCard = 16.0;
  static const double radiusTile = 14.0;
  static const double spacePage = 16.0;
  static const double spaceSection = 24.0;

  static const List<BoxShadow> softShadow = [
    BoxShadow(
      color: Color(0x1424182F),
      blurRadius: 16,
      offset: Offset(0, 6),
    ),
  ];

  // Semantic Flo aliases
  static const Color floPink = primaryTeal;
  static const Color floBlush = primaryTealLight;
  static const Color floBerry = primaryTealDark;
  static const Color floRed = Color(0xFFB03A66); // Period and cycle use only

  // Status Colors
  static const Color successGreen = Color(0xFF176E4E);
  static const Color successGreenLight = Color(0xFFE6F5EE);
  static const Color warningAmber = Color(0xFF935306);
  static const Color warningAmberLight = Color(0xFFFFF4E0);
  static const Color errorRed = Color(0xFFB8243D);
  static const Color errorRedLight = Color(0xFFFDECEF);

  static ThemeData get lightTheme {
    final colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: primaryTeal,
      onPrimary: Colors.white,
      primaryContainer: primaryTealLight,
      onPrimaryContainer: primaryTealDark,
      secondary: warmRose,
      onSecondary: Colors.white,
      secondaryContainer: warmRoseLight,
      onSecondaryContainer: warmRoseDark,
      tertiary: const Color(0xFFB572A8),
      onTertiary: Colors.white,
      tertiaryContainer: const Color(0xFFF8ECF5),
      onTertiaryContainer: const Color(0xFF6B2D5C),
      error: errorRed,
      onError: Colors.white,
      errorContainer: errorRedLight,
      onErrorContainer: const Color(0xFF7D1426),
      surface: cardBg,
      onSurface: textDark,
      onSurfaceVariant: textMuted,
      outline: const Color(0xFFD6CEE3),
      outlineVariant: borderLight,
      surfaceContainerHighest: surfaceMuted,
      surfaceContainerLow: scaffoldBg,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBg,
      fontFamily: null,
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w700,
          color: textDark,
          letterSpacing: -0.4,
        ),
        titleLarge: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: textDark,
          letterSpacing: -0.2,
        ),
        titleMedium: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          color: textDark,
        ),
        titleSmall: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: textDark,
        ),
        bodyLarge: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w400,
          color: textDark,
          height: 1.45,
          letterSpacing: 0,
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: textDark,
          height: 1.4,
          letterSpacing: 0,
        ),
        bodySmall: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w400,
          color: textMuted,
          height: 1.35,
          letterSpacing: 0,
        ),
        labelLarge: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.1,
        ),
        labelMedium: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.1,
        ),
        labelSmall: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: textMuted,
        ),
      ),

      appBarTheme: const AppBarTheme(
        backgroundColor: scaffoldBg,
        foregroundColor: textDark,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: textDark,
          fontSize: 19,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
        iconTheme: IconThemeData(color: textDark, size: 22),
      ),

      cardTheme: CardThemeData(
        color: cardBg,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusCard),
        ),
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
      ),

      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: cardBg,
        height: 68,
        elevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: primaryTeal, size: 24);
          }
          return const IconThemeData(color: textMuted, size: 24);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: primaryTeal,
            );
          }
          return const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: textMuted,
          );
        }),
      ),

      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primaryTeal,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 48),
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          elevation: 0,
        ),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryTeal,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 48),
          elevation: 0,
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primaryTealDark,
          side: const BorderSide(color: Color(0xFFD6CEE3), width: 1.2),
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
      ),

      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: primaryTeal,
        foregroundColor: Colors.white,
        elevation: 3,
        shape: StadiumBorder(),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceMuted,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusTile),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusTile),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusTile),
          borderSide: const BorderSide(color: primaryTeal, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusTile),
          borderSide: const BorderSide(color: errorRed, width: 1),
        ),
        labelStyle: const TextStyle(color: textMuted, fontSize: 13),
        hintStyle: const TextStyle(color: textMuted, fontSize: 13),
      ),

      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: primaryTealLight,
          selectedForegroundColor: primaryTealDark,
          foregroundColor: textMuted,
          shape: const StadiumBorder(),
          side: BorderSide.none,
          textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ),

      chipTheme: ChipThemeData(
        backgroundColor: tintLilac,
        selectedColor: primaryTeal,
        checkmarkColor: Colors.white,
        side: BorderSide.none,
        shape: const StadiumBorder(),
        labelStyle: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: textDark,
        ),
        secondaryLabelStyle: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
      ),

      dividerTheme: const DividerThemeData(
        color: borderLight,
        thickness: 1,
        space: 1,
      ),
    );
  }
}
