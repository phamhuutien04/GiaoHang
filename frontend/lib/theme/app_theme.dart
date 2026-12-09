import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

// ─── Theme Controller ────────────────────────────────────────────────────────
class AppThemeController {
  static final ValueNotifier<ThemeMode> mode =
      ValueNotifier<ThemeMode>(ThemeMode.system);

  static bool get isDark {
    if (mode.value == ThemeMode.dark) return true;
    if (mode.value == ThemeMode.light) return false;
    return WidgetsBinding.instance.platformDispatcher.platformBrightness ==
        Brightness.dark;
  }

  static void toggle() {
    mode.value = isDark ? ThemeMode.light : ThemeMode.dark;
    applySystemUi();
  }

  static void setMode(ThemeMode next) {
    if (mode.value == next) return;
    mode.value = next;
    applySystemUi();
  }

  static void applySystemUi() {
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      systemNavigationBarColor: AppColors.surface,
      systemNavigationBarIconBrightness:
          isDark ? Brightness.light : Brightness.dark,
    ));
  }
}

// ─── Brand Palette ───────────────────────────────────────────────────────────
class AppColors {
  // Brand & status accents (kept const for zero-churn const Icon/BorderSide usage)
  static const accent = Color(0xFF00B4E6);
  static const accentGlow = Color(0xFF0095C8);
  static const gold = Color(0xFFFFB800);
  static const success = Color(0xFF00C274);
  static const warning = Color(0xFFF59E0B);
  static const error = Color(0xFFFF4F6B);
  static const info = Color(0xFF00B4E6);
  static const gradientAccentStart = Color(0xFF00C6FF);
  static const gradientAccentEnd = Color(0xFF7B2FFF);

  // Dynamic surfaces & text (automatically switch with AppThemeController)
  static Color get primary =>
      AppThemeController.isDark ? const Color(0xFF0A1628) : const Color(0xFFFFFFFF);
  static Color get primaryMid =>
      AppThemeController.isDark ? const Color(0xFF0F2347) : const Color(0xFFE6F0FA);

  static Color get surface =>
      AppThemeController.isDark ? const Color(0xFF0D1B2E) : const Color(0xFFF3F6FB);
  static Color get surfaceCard =>
      AppThemeController.isDark ? const Color(0xFF142035) : const Color(0xFFFFFFFF);
  static Color get surfaceElevated =>
      AppThemeController.isDark ? const Color(0xFF1A2A42) : const Color(0xFFF0F4FA);
  static Color get surfaceGlass =>
      AppThemeController.isDark ? const Color(0x1A00D4FF) : const Color(0x140095D9);

  static Color get textPrimary =>
      AppThemeController.isDark ? const Color(0xFFF0F6FF) : const Color(0xFF0F172A);
  static Color get textSecondary =>
      AppThemeController.isDark ? const Color(0xFF8899BB) : const Color(0xFF475569);
  static Color get textMuted =>
      AppThemeController.isDark ? const Color(0xFF4A5F80) : const Color(0xFF64748B);

  static Color get gradientStart =>
      AppThemeController.isDark ? const Color(0xFF0A1628) : const Color(0xFFF6F9FE);
  static Color get gradientEnd =>
      AppThemeController.isDark ? const Color(0xFF0D2855) : const Color(0xFFE8F1FB);
}

// ─── Gradients ────────────────────────────────────────────────────────────────
class AppGradients {
  static LinearGradient get background => LinearGradient(
        colors: [AppColors.gradientStart, AppColors.gradientEnd],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  static LinearGradient get card => LinearGradient(
        colors: [AppColors.surfaceCard, AppColors.surfaceElevated],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  static const accent = LinearGradient(
    colors: [AppColors.gradientAccentStart, AppColors.gradientAccentEnd],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  static LinearGradient get heroBlue => AppThemeController.isDark
      ? const LinearGradient(
          colors: [Color(0xFF0F2347), Color(0xFF00476F)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        )
      : const LinearGradient(
          colors: [Color(0xFFE0F2FE), Color(0xFFDBEAFE)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );

  static LinearGradient get driverHero => AppThemeController.isDark
      ? const LinearGradient(
          colors: [Color(0xFF0F1F3D), Color(0xFF1A3A5C)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        )
      : const LinearGradient(
          colors: [Color(0xFFE0F2FE), Color(0xFFEFF6FF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
}

// ─── Decoration Helpers ───────────────────────────────────────────────────────
class AppDeco {
  static BoxDecoration card({double radius = 20}) => BoxDecoration(
        gradient: AppThemeController.isDark ? AppGradients.card : null,
        color: AppThemeController.isDark ? null : AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: AppThemeController.isDark
              ? const Color(0xFF1E3A5F)
              : const Color(0xFFDCE5F2),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black
                .withValues(alpha: AppThemeController.isDark ? .4 : .06),
            blurRadius: AppThemeController.isDark ? 24 : 16,
            offset: Offset(0, AppThemeController.isDark ? 8 : 4),
          ),
        ],
      );

  static BoxDecoration glassCard({double radius = 20}) => BoxDecoration(
        color: AppThemeController.isDark
            ? AppColors.surfaceGlass
            : AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: AppColors.accent.withValues(alpha: .28),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.accent.withValues(alpha: .08),
            blurRadius: 24,
            spreadRadius: 1,
          ),
        ],
      );

  static BoxDecoration accentGlow({double radius = 16}) => BoxDecoration(
        gradient: AppGradients.accent,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: AppColors.accent.withValues(alpha: .35),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      );

  static BoxDecoration iconBox(Color bg, {double radius = 14}) => BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: AppThemeController.isDark
              ? Colors.white.withValues(alpha: .08)
              : Colors.black.withValues(alpha: .06),
          width: 1,
        ),
      );
}

// ─── App Theme ────────────────────────────────────────────────────────────────
class AppTheme {
  static ThemeData get theme {
    final dark = AppThemeController.isDark;
    final base = dark
        ? ThemeData.dark(useMaterial3: true)
        : ThemeData.light(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: AppColors.surface,
      colorScheme: dark
          ? ColorScheme.dark(
              primary: AppColors.accent,
              onPrimary: AppColors.primary,
              secondary: AppColors.gold,
              surface: AppColors.surfaceCard,
              error: AppColors.error,
            )
          : ColorScheme.light(
              primary: const Color(0xFF0284C7),
              onPrimary: Colors.white,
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
        iconTheme: IconThemeData(color: AppColors.textSecondary),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surfaceCard,
        indicatorColor: AppColors.accent.withValues(alpha: .15),
        labelTextStyle: WidgetStateProperty.all(
          GoogleFonts.inter(
              color: AppColors.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w600),
        ),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: AppColors.accent, size: 22);
          }
          return IconThemeData(color: AppColors.textMuted, size: 22);
        }),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surfaceCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: dark ? const Color(0xFF1E3A5F) : const Color(0xFFDCE5F2),
            width: 1,
          ),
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
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.accent,
        foregroundColor: Colors.white,
        elevation: 8,
      ),
    );
  }
}
