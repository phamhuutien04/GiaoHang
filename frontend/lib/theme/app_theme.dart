import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// ─── Brand Palette ───────────────────────────────────────────────────────────
class AppColors {
  // Primary – deep electric navy
  static const primary = Color(0xFF0A1628);
  static const primaryMid = Color(0xFF0F2347);
  static const accent = Color(0xFF00D4FF);       // cyan spark
  static const accentGlow = Color(0xFF00A8CC);
  static const gold = Color(0xFFFFB800);         // premium gold

  // Surface
  static const surface = Color(0xFF0D1B2E);
  static const surfaceCard = Color(0xFF142035);
  static const surfaceElevated = Color(0xFF1A2A42);
  static const surfaceGlass = Color(0x1A00D4FF); // glassmorphism

  // Text
  static const textPrimary = Color(0xFFF0F6FF);
  static const textSecondary = Color(0xFF8899BB);
  static const textMuted = Color(0xFF4A5F80);

  // Status
  static const success = Color(0xFF00E087);
  static const warning = Color(0xFFFFB800);
  static const error = Color(0xFFFF4F6B);
  static const info = Color(0xFF00D4FF);

  // Gradient stops
  static const gradientStart = Color(0xFF0A1628);
  static const gradientEnd = Color(0xFF0D2855);

  static const gradientAccentStart = Color(0xFF00D4FF);
  static const gradientAccentEnd = Color(0xFF7B2FFF);
}

// ─── Gradients ────────────────────────────────────────────────────────────────
class AppGradients {
  static const background = LinearGradient(
    colors: [AppColors.gradientStart, AppColors.gradientEnd],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const card = LinearGradient(
    colors: [AppColors.surfaceCard, AppColors.surfaceElevated],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const accent = LinearGradient(
    colors: [AppColors.gradientAccentStart, AppColors.gradientAccentEnd],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  static const heroBlue = LinearGradient(
    colors: [Color(0xFF0F2347), Color(0xFF00476F)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const driverHero = LinearGradient(
    colors: [Color(0xFF0F1F3D), Color(0xFF1A3A5C)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

// ─── Decoration Helpers ───────────────────────────────────────────────────────
class AppDeco {
  static BoxDecoration card({double radius = 20}) => BoxDecoration(
        gradient: AppGradients.card,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: const Color(0xFF1E3A5F), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .4),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      );

  static BoxDecoration glassCard({double radius = 20}) => BoxDecoration(
        color: AppColors.surfaceGlass,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: AppColors.accent.withValues(alpha: .25),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.accent.withValues(alpha: .08),
            blurRadius: 32,
            spreadRadius: 2,
          ),
        ],
      );

  static BoxDecoration accentGlow({double radius = 16}) => BoxDecoration(
        gradient: AppGradients.accent,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: AppColors.accent.withValues(alpha: .4),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      );

  static BoxDecoration iconBox(Color bg, {double radius = 14}) => BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: Colors.white.withValues(alpha: .08),
          width: 1,
        ),
      );
}

// ─── App Theme ────────────────────────────────────────────────────────────────
class AppTheme {
  static ThemeData get theme {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: AppColors.surface,
      colorScheme: ColorScheme.dark(
        primary: AppColors.accent,
        onPrimary: AppColors.primary,
        secondary: AppColors.gold,
        surface: AppColors.surfaceCard,
        error: AppColors.error,
      ),
      textTheme: GoogleFonts.interTextTheme(base.textTheme).copyWith(
        displayLarge: GoogleFonts.inter(
            color: AppColors.textPrimary,
            fontSize: 48,
            fontWeight: FontWeight.w900,
            letterSpacing: -1.5),
        headlineLarge: GoogleFonts.inter(
            color: AppColors.textPrimary,
            fontSize: 32,
            fontWeight: FontWeight.w800,
            letterSpacing: -.5),
        headlineMedium: GoogleFonts.inter(
            color: AppColors.textPrimary,
            fontSize: 24,
            fontWeight: FontWeight.w700),
        titleLarge: GoogleFonts.inter(
            color: AppColors.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700),
        titleMedium: GoogleFonts.inter(
            color: AppColors.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w600),
        bodyLarge: GoogleFonts.inter(
            color: AppColors.textSecondary, fontSize: 15, height: 1.6),
        bodyMedium: GoogleFonts.inter(
            color: AppColors.textSecondary, fontSize: 13, height: 1.5),
        labelLarge: GoogleFonts.inter(
            color: AppColors.textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: .3),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surfaceElevated,
        hintStyle: GoogleFonts.inter(color: AppColors.textMuted, fontSize: 14),
        labelStyle: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 13),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide:
              BorderSide(color: AppColors.textMuted.withValues(alpha: .4)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide:
              BorderSide(color: AppColors.textMuted.withValues(alpha: .3)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide:
              const BorderSide(color: AppColors.accent, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.error, width: 1.5),
        ),
        prefixIconColor: AppColors.textMuted,
        suffixIconColor: AppColors.textMuted,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: GoogleFonts.inter(
          color: AppColors.textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
        iconTheme: const IconThemeData(color: AppColors.textSecondary),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surfaceCard,
        indicatorColor: AppColors.accent.withValues(alpha: .15),
        labelTextStyle: WidgetStateProperty.all(
          GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600),
        ),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: AppColors.accent, size: 22);
          }
          return const IconThemeData(color: AppColors.textMuted, size: 22);
        }),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surfaceCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: const Color(0xFF1E3A5F), width: 1),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surfaceElevated,
        selectedColor: AppColors.accent.withValues(alpha: .2),
        labelStyle: GoogleFonts.inter(
            color: AppColors.textSecondary, fontSize: 12, fontWeight: FontWeight.w500),
        secondaryLabelStyle: GoogleFonts.inter(
            color: AppColors.accent, fontSize: 12, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(30),
          side: BorderSide(color: AppColors.textMuted.withValues(alpha: .3)),
        ),
        secondarySelectedColor: AppColors.accent.withValues(alpha: .2),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.surfaceElevated,
        contentTextStyle: GoogleFonts.inter(color: AppColors.textPrimary),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        behavior: SnackBarBehavior.floating,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surfaceCard,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      dividerTheme: DividerThemeData(
        color: AppColors.textMuted.withValues(alpha: .2),
        thickness: 1,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.accent,
        foregroundColor: AppColors.primary,
        elevation: 8,
      ),
    );
  }
}
