import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// Global Material 3 theme for the Premium Ultra-Light Glassmorphism design.
class AppTheme {
  AppTheme._();

  /// The app ships a single, deliberately light design language. The getter is
  /// also used as the dark theme so the appearance preference can never drop
  /// the UI into an unreadable dark palette.
  static ThemeData get dark => light;

  static ThemeData get light {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors.background,
      canvasColor: AppColors.background,
      splashFactory: InkSparkle.splashFactory,
      colorScheme: const ColorScheme.light(
        primary: AppColors.primary,
        onPrimary: Colors.white,
        primaryContainer: AppColors.primarySoft,
        onPrimaryContainer: AppColors.textPrimary,
        secondary: AppColors.cyan,
        onSecondary: AppColors.textPrimary,
        secondaryContainer: AppColors.cyanSoft,
        onSecondaryContainer: AppColors.textPrimary,
        tertiary: AppColors.purple,
        onTertiary: Colors.white,
        tertiaryContainer: AppColors.lavenderSoft,
        onTertiaryContainer: AppColors.textPrimary,
        surface: AppColors.white,
        onSurface: AppColors.textPrimary,
        surfaceContainerLowest: AppColors.white,
        surfaceContainerLow: AppColors.background,
        surfaceContainer: AppColors.backgroundAlt,
        surfaceContainerHigh: AppColors.backgroundDeep,
        surfaceContainerHighest: AppColors.primarySoft,
        onSurfaceVariant: AppColors.textSecondary,
        outline: AppColors.outline,
        outlineVariant: AppColors.outlineSoft,
        error: AppColors.danger,
        onError: Colors.white,
        errorContainer: AppColors.dangerSoft,
        onErrorContainer: AppColors.textPrimary,
        shadow: AppColors.shadow,
        scrim: Color(0x33142B50),
        inverseSurface: AppColors.textPrimary,
        onInverseSurface: Colors.white,
        inversePrimary: AppColors.sky,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: const IconThemeData(color: AppColors.textPrimary, size: 22),
        actionsIconTheme: const IconThemeData(color: AppColors.textPrimary, size: 22),
        titleTextStyle: GoogleFonts.poppins(
          color: AppColors.textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.3,
        ),
      ),
      inputDecorationTheme: _inputTheme(),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(54),
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          textStyle: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          textStyle: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 13.5),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          minimumSize: const Size.fromHeight(50),
          backgroundColor: Colors.white.withValues(alpha: 0.55),
          side: const BorderSide(color: AppColors.outline),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 13.5),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 4,
      ),
      dividerTheme: const DividerThemeData(color: AppColors.divider, thickness: 1, space: 1),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.textPrimary,
        contentTextStyle: GoogleFonts.inter(color: Colors.white, fontSize: 13),
        behavior: SnackBarBehavior.floating,
        elevation: 6,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        insetPadding: const EdgeInsets.all(16),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.primary,
        linearTrackColor: AppColors.outlineSoft,
        circularTrackColor: AppColors.outlineSoft,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white.withValues(alpha: 0.96),
        surfaceTintColor: Colors.transparent,
        elevation: 12,
        shadowColor: AppColors.shadow,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        titleTextStyle: GoogleFonts.poppins(
          color: AppColors.textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
        contentTextStyle: GoogleFonts.inter(color: AppColors.textSecondary, height: 1.55, fontSize: 14),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: Colors.white,
        elevation: 12,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      drawerTheme: const DrawerThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrimColor: Color(0x33142B50),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.white.withValues(alpha: 0.62),
        selectedColor: AppColors.primarySoft,
        secondarySelectedColor: AppColors.primarySoft,
        side: const BorderSide(color: AppColors.outline),
        labelStyle: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 12, fontWeight: FontWeight.w600),
        secondaryLabelStyle: GoogleFonts.inter(color: AppColors.primary, fontSize: 12, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
      ),
      iconTheme: const IconThemeData(color: AppColors.textSecondary, size: 22),
      listTileTheme: const ListTileThemeData(
        iconColor: AppColors.primary,
        textColor: AppColors.textPrimary,
        contentPadding: EdgeInsets.symmetric(horizontal: 4),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? Colors.white : Colors.white,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.primary
              : AppColors.outline,
        ),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? Colors.white
                : Colors.transparent,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? AppColors.primary
                : AppColors.textMuted,
          ),
          side: WidgetStateProperty.all(const BorderSide(color: AppColors.outline)),
          textStyle: WidgetStateProperty.all(
            GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 12.5),
          ),
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
      ),
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: AppColors.primary,
        selectionColor: AppColors.skySoft,
        selectionHandleColor: AppColors.primary,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: AppColors.textPrimary,
          borderRadius: BorderRadius.circular(10),
        ),
        textStyle: GoogleFonts.inter(color: Colors.white, fontSize: 11.5),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
        },
      ),
    );

    return base.copyWith(
      textTheme: _textTheme(base.textTheme),
      primaryTextTheme: _textTheme(base.primaryTextTheme),
    );
  }

  static TextTheme _textTheme(TextTheme base) {
    final inter = GoogleFonts.interTextTheme(base);
    final poppins = GoogleFonts.poppinsTextTheme(base);

    TextStyle? heading(TextStyle? style, {double size = 20, FontWeight weight = FontWeight.w600}) {
      if (style == null) return null;
      return GoogleFonts.poppins(
        fontSize: style.fontSize ?? size,
        fontWeight: weight,
        letterSpacing: -0.4,
        height: 1.22,
        color: AppColors.textPrimary,
      );
    }

    return inter
        .copyWith(
          displayLarge: heading(poppins.displayLarge, size: 40, weight: FontWeight.w700),
          displayMedium: heading(poppins.displayMedium, size: 34, weight: FontWeight.w700),
          displaySmall: heading(poppins.displaySmall, size: 29, weight: FontWeight.w700),
          headlineLarge: heading(poppins.headlineLarge, size: 26, weight: FontWeight.w700),
          headlineMedium: heading(poppins.headlineMedium, size: 23, weight: FontWeight.w600),
          headlineSmall: heading(poppins.headlineSmall, size: 20, weight: FontWeight.w600),
          titleLarge: heading(poppins.titleLarge, size: 18, weight: FontWeight.w600),
          titleMedium: heading(poppins.titleMedium, size: 15.5, weight: FontWeight.w600),
          titleSmall: heading(poppins.titleSmall, size: 13.5, weight: FontWeight.w600),
          bodyLarge: GoogleFonts.inter(
            fontSize: 15,
            height: 1.55,
            color: AppColors.textPrimary,
          ),
          bodyMedium: GoogleFonts.inter(
            fontSize: 13.5,
            height: 1.5,
            color: AppColors.textSecondary,
          ),
          bodySmall: GoogleFonts.inter(
            fontSize: 12,
            height: 1.45,
            color: AppColors.textMuted,
          ),
          labelLarge: GoogleFonts.inter(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.1,
            color: AppColors.textPrimary,
          ),
          labelMedium: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
          labelSmall: GoogleFonts.inter(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
            color: AppColors.textMuted,
          ),
        )
        .apply(
          bodyColor: AppColors.textPrimary,
          displayColor: AppColors.textPrimary,
        );
  }

  static InputDecorationTheme _inputTheme() {
    OutlineInputBorder outline(Color color, [double width = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: color, width: width),
        );

    return InputDecorationTheme(
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.66),
      hintStyle: GoogleFonts.inter(color: AppColors.textMuted, fontSize: 14),
      labelStyle: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 14, fontWeight: FontWeight.w500),
      floatingLabelStyle: GoogleFonts.inter(
        color: AppColors.primary,
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
      border: outline(AppColors.outline),
      enabledBorder: outline(Colors.white.withValues(alpha: 0.9)),
      focusedBorder: outline(AppColors.primary, 1.5),
      errorBorder: outline(AppColors.danger),
      focusedErrorBorder: outline(AppColors.danger, 1.5),
      errorStyle: GoogleFonts.inter(color: AppColors.danger, fontSize: 11.5),
      prefixIconColor: AppColors.textMuted,
      suffixIconColor: AppColors.textMuted,
      iconColor: AppColors.textMuted,
    );
  }
}
