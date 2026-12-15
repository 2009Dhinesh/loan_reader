import 'package:material_ui/material_ui.dart';

/// ClaimShield AI — Premium Ultra-Light Glassmorphism colour system.
///
/// The palette is intentionally pastel and airy. Legacy token names (navy,
/// electric, surface…) are kept as aliases so every existing screen keeps
/// working while the visual language moves to the new light-glass theme.
class AppColors {
  AppColors._();

  // ---------------------------------------------------------------------------
  // Foundation
  // ---------------------------------------------------------------------------
  static const Color background = Color(0xFFF4F9FF);
  static const Color backgroundAlt = Color(0xFFEAF4FF);
  static const Color backgroundDeep = Color(0xFFE3F0FF);
  static const Color white = Color(0xFFFFFFFF);

  /// Legacy aliases used by older widgets.
  static const Color navy = background;
  static const Color navyDeep = backgroundAlt;
  static const Color navyMid = backgroundDeep;
  static const Color surface = white;
  static const Color surfaceHigh = white;

  // ---------------------------------------------------------------------------
  // Accents
  // ---------------------------------------------------------------------------
  static const Color primary = Color(0xFF398BFA);
  static const Color primaryDark = Color(0xFF2470DA);
  static const Color primarySoft = Color(0xFFE4F0FF);
  static const Color sky = Color(0xFF8EC9FF);
  static const Color skySoft = Color(0xFFDCEFFF);
  static const Color cyan = Color(0xFF67D4F5);
  static const Color cyanSoft = Color(0xFFDFF6FD);
  static const Color lavender = Color(0xFFC7B9FF);
  static const Color lavenderSoft = Color(0xFFF0EBFF);
  static const Color purple = Color(0xFF9B8AFB);
  static const Color purpleSoft = Color(0xFFEDE7FF);
  static const Color pink = Color(0xFFF7A6D9);
  static const Color pinkSoft = Color(0xFFFFE8F6);
  static const Color mint = Color(0xFF58D9B0);
  static const Color mintSoft = Color(0xFFE1FBF3);
  static const Color peach = Color(0xFFFFC59D);
  static const Color peachSoft = Color(0xFFFFF0E5);

  /// Legacy alias.
  static const Color electric = primary;

  // ---------------------------------------------------------------------------
  // Semantic
  // ---------------------------------------------------------------------------
  static const Color success = Color(0xFF35C88C);
  static const Color successSoft = Color(0xFFE2F9F0);
  static const Color warning = Color(0xFFF2A23C);
  static const Color warningSoft = Color(0xFFFFF3E2);
  static const Color danger = Color(0xFFF26D7D);
  static const Color dangerSoft = Color(0xFFFFE9EC);
  static const Color error = danger;
  static const Color info = Color(0xFF5AA9FF);
  static const Color infoSoft = Color(0xFFE6F1FF);

  // ---------------------------------------------------------------------------
  // Text
  // ---------------------------------------------------------------------------
  static const Color textPrimary = Color(0xFF142B50);
  static const Color textSecondary = Color(0xFF4C6485);
  static const Color textMuted = Color(0xFF71829B);
  static const Color textFaint = Color(0xFF9BADc2);

  /// Legacy aliases for the old light theme.
  static const Color lightBg = background;
  static const Color lightSurface = white;
  static const Color lightText = textPrimary;
  static const Color lightMuted = textMuted;
  static const Color lightBorder = Color(0xFFD8E7FA);

  // ---------------------------------------------------------------------------
  // Glass / borders / shadows
  // ---------------------------------------------------------------------------
  static const Color glassBorder = Color(0xCCFFFFFF);
  static const Color glassFill = Color(0x8AFFFFFF);
  static const Color glassFillSoft = Color(0x52FFFFFF);
  static const Color outline = Color(0xFFD8E7FA);
  static const Color outlineSoft = Color(0xFFE7F1FC);
  static const Color divider = Color(0xFFE4EFFB);

  static const Color glowBlue = Color(0x33398BFA);
  static const Color glowCyan = Color(0x2667D4F5);
  static const Color glowPurple = Color(0x269B8AFB);
  static const Color glowMint = Color(0x2658D9B0);

  static const Color shadow = Color(0x14304E7E);
  static const Color shadowSoft = Color(0x0D2A4C78);

  // ---------------------------------------------------------------------------
  // Gradients
  // ---------------------------------------------------------------------------
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFF398BFA), Color(0xFF67D4F5)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient premiumGradient = LinearGradient(
    colors: [Color(0xFF398BFA), Color(0xFF6F9CFF), Color(0xFF9B8AFB)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient purpleGradient = LinearGradient(
    colors: [Color(0xFF9B8AFB), Color(0xFFF7A6D9)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient mintGradient = LinearGradient(
    colors: [Color(0xFF58D9B0), Color(0xFF67D4F5)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient skyGradient = LinearGradient(
    colors: [Color(0xFF8EC9FF), Color(0xFFC7B9FF)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Translucent fill used by frosted cards.
  static const LinearGradient glassGradient = LinearGradient(
    colors: [Color(0xCFFFFFFF), Color(0x8FFFFFFF)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient glassGradientSoft = LinearGradient(
    colors: [Color(0xA6FFFFFF), Color(0x66FFFFFF)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Full page backdrop — three pastel light pools.
  static const LinearGradient lightBackground = LinearGradient(
    colors: [Color(0xFFF7FBFF), Color(0xFFEFF7FF), Color(0xFFF4F2FF)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient backgroundGradient = LinearGradient(
    colors: [Color(0xFFF4F9FF), Color(0xFFEAF4FF), Color(0xFFF3F0FF)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  /// Legacy alias kept for the splash/background painter.
  static const LinearGradient darkBackground = backgroundGradient;

  /// Tinted glass gradient for accent cards.
  static LinearGradient tintedGradient(Color accent, {double top = 0.16, double bottom = 0.04}) {
    return LinearGradient(
      colors: [accent.withValues(alpha: top), accent.withValues(alpha: bottom)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------
  static Color statusColor(String? status) {
    switch (status) {
      case 'approved':
        return success;
      case 'rejected':
        return danger;
      case 'under_review':
        return warning;
      case 'evidence_verification':
        return purple;
      case 'ai_assessment':
        return primary;
      case 'documents_verification':
        return info;
      case 'submitted':
        return primary;
      default:
        return textMuted;
    }
  }

  static Color statusSoft(String? status) {
    switch (status) {
      case 'approved':
        return successSoft;
      case 'rejected':
        return dangerSoft;
      case 'under_review':
        return warningSoft;
      case 'evidence_verification':
        return purpleSoft;
      case 'ai_assessment':
        return primarySoft;
      case 'documents_verification':
        return infoSoft;
      case 'submitted':
        return primarySoft;
      default:
        return backgroundAlt;
    }
  }

  static Color riskColor(String? level) {
    switch (level) {
      case 'high':
        return danger;
      case 'medium':
        return warning;
      case 'low':
        return success;
      default:
        return textMuted;
    }
  }

  static Color confidenceColor(double value) {
    if (value >= 0.7) return success;
    if (value >= 0.45) return warning;
    return danger;
  }
}
