import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Restrained mineral-chalk (light) and graphite-floodlight (dark) palette
/// paired with a single Pitch Emerald brand accent.
class AppColors {
  AppColors._();

  // Single Brand Accent: Pitch Emerald (>= 4.5:1 contrast with white on light)
  static const Color primary = Color(0xFF0E7C61);
  static const Color primaryDark = Color(0xFF095945);
  static const Color primaryLight = Color(0xFF2FA883);
  static const Color primaryContainer = Color(0xFFEAF4F0);
  static const Color primaryContainerDark = Color(0xFF172B24);

  // Scarcity / Warning Accent (amber — reserved strictly for alerts & warnings)
  static const Color secondary = Color(0xFFD97706);
  static const Color secondaryContainer = Color(0xFFFEF3C7);

  // Light Neutral Ramp (Mineral chalk, <= 2% chroma)
  static const Color backgroundLight = Color(0xFFFAFBF9);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color surfaceVariantLight = Color(0xFFF2F4F0);

  // Dark Neutral Ramp (Floodlit Graphite)
  static const Color backgroundDark = Color(0xFF141415);
  static const Color surfaceDark = Color(0xFF19191B);
  static const Color surfaceVariantDark = Color(0xFF232325);

  // Semantic Colors (calibrated for legibility inside neutral ramps)
  static const Color error = Color(0xFFDC2626);
  static const Color errorDark = Color(0xFFE5484D);
  static const Color errorContainer = Color(0xFFFEE2E2);
  static const Color warning = Color(0xFFD97706);
  static const Color success = Color(0xFF16A34A);
  static const Color successDark = Color(0xFF4CC38A);

  // Text & Typography Ramp (>= 4.5:1 contrast for primary/secondary/muted)
  static const Color textPrimaryLight = Color(0xFF181A17);
  static const Color textPrimaryDark = Color(0xFFEDEDED);
  static const Color textSecondaryLight = Color(0xFF555952);
  static const Color textSecondaryDark = Color(0xFFA1A1A6);
  static const Color textHint = Color(0xFF6B7067);
  static const Color textMutedDark = Color(0xFF85858B);
  static const Color textOnPrimary = Colors.white;

  // Hairlines & Borders (~8% contrast step)
  static const Color dividerLight = Color(0xFFE4E7E2);
  static const Color dividerDark = Color(0xFF2B2B2E);
  static const Color disabled = Color(0xFFB8BDB5);

  // Neutral Depth Shadows (zero colored glow)
  static const Color shadowLight = Color(0x0D000000);
  static const Color shadowDark = Color(0x28000000);

  // Specific Domain Statuses
  static const Color statusPending = Color(0xFFD97706);
  static const Color statusConfirmed = Color(0xFF0E7C61);
  static const Color statusCompleted = Color(0xFF2563EB);
  static const Color statusCancelled = Color(0xFFDC2626);
  static const Color statusInProgress = Color(0xFF0E7C61);

  // Payment Status
  static const Color paymentPaid = Color(0xFF16A34A);
  static const Color paymentPending = Color(0xFFD97706);
  static const Color paymentFailed = Color(0xFFDC2626);
  static const Color paymentRefunded = Color(0xFF2563EB);

  // Legacy Aliases (Backwards Compatibility)
  static const Color background = backgroundLight;
  static const Color surface = surfaceLight;
  static const Color surfaceVariant = surfaceVariantLight;
  static const Color textPrimary = textPrimaryLight;
  static const Color textSecondary = textSecondaryLight;
  static const Color divider = dividerLight;

  // ── Theme-Aware Accessors ─────────────────────────────────────────────────
  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color canvas(BuildContext context) =>
      isDark(context) ? backgroundDark : backgroundLight;

  static Color cardSurface(BuildContext context) =>
      isDark(context) ? surfaceDark : surfaceLight;

  static Color raised(BuildContext context) =>
      isDark(context) ? surfaceVariantDark : surfaceVariantLight;

  static Color inkPrimary(BuildContext context) =>
      isDark(context) ? textPrimaryDark : textPrimaryLight;

  static Color inkSecondary(BuildContext context) =>
      isDark(context) ? textSecondaryDark : textSecondaryLight;

  static Color inkMuted(BuildContext context) =>
      isDark(context) ? textMutedDark : textHint;

  static Color hairline(BuildContext context) =>
      isDark(context) ? dividerDark : dividerLight;

  static Color accent(BuildContext context) =>
      isDark(context) ? primaryLight : primary;

  static Color accentSoft(BuildContext context) =>
      isDark(context) ? primaryContainerDark : primaryContainer;

  static Color positive(BuildContext context) =>
      isDark(context) ? successDark : success;

  static Color negative(BuildContext context) =>
      isDark(context) ? errorDark : error;

  static SystemUiOverlayStyle overlayStyle(BuildContext context) =>
      isDark(context) ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark;
}

class AppRadii {
  AppRadii._();

  static const double tag = 6.0;
  static const double control = 8.0;
  static const double card = 12.0;
  static const double panel = 16.0;
}

class AppMotion {
  AppMotion._();

  static const Curve curve = Cubic(0.22, 1.0, 0.36, 1.0);
  static const Duration fast = Duration(milliseconds: 160);
  static const Duration menu = Duration(milliseconds: 200);
  static const Duration enter = Duration(milliseconds: 360);
}

const List<FontFeature> kTabularNums = [FontFeature.tabularFigures()];
