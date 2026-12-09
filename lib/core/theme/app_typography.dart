import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// Cosmic Purple typographic scale pairing Space Grotesk headings with
/// Plus Jakarta Sans body copy.
class AppTypography {
  const AppTypography._();

  static const String headingFont = 'Space Grotesk';
  static const String bodyFont = 'Plus Jakarta Sans';

  static TextStyle display({Color color = Colors.white}) => TextStyle(
    fontFamily: headingFont,
    color: color,
    fontSize: 30,
    fontWeight: FontWeight.w800,
    height: 1.15,
    letterSpacing: -0.45,
  );

  static TextStyle screenTitle({Color color = Colors.white}) => TextStyle(
    fontFamily: headingFont,
    color: color,
    fontSize: 24,
    fontWeight: FontWeight.w800,
    height: 1.18,
    letterSpacing: -0.35,
  );

  static TextStyle screenSubtitle({Color color = AppColors.moonLavender}) =>
      TextStyle(
        fontFamily: bodyFont,
        color: color,
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        height: 1.35,
      );

  static TextStyle sectionTitle({Color color = AppColors.deepPlum}) =>
      TextStyle(
        fontFamily: headingFont,
        color: color,
        fontSize: 18,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.2,
      );

  static TextStyle cardTitle({Color color = AppColors.deepPlum}) => TextStyle(
    fontFamily: headingFont,
    color: color,
    fontSize: 16,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.15,
  );

  static TextStyle statNumber({
    Color color = AppColors.deepPlum,
    double fontSize = 24,
  }) => TextStyle(
    fontFamily: headingFont,
    color: color,
    fontSize: fontSize,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.4,
    fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
  );

  static TextStyle body({Color color = AppColors.deepPlum}) => TextStyle(
    fontFamily: bodyFont,
    color: color,
    fontSize: 14.5,
    fontWeight: FontWeight.w500,
    height: 1.45,
  );

  static TextStyle bodyMuted({Color color = AppColors.mutedPlum}) => TextStyle(
    fontFamily: bodyFont,
    color: color,
    fontSize: 13.5,
    fontWeight: FontWeight.w500,
    height: 1.45,
  );

  static TextStyle label({Color color = AppColors.cosmicViolet}) => TextStyle(
    fontFamily: bodyFont,
    color: color,
    fontSize: 12.5,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.1,
  );

  static TextStyle caption({Color color = AppColors.mutedPlum}) => TextStyle(
    fontFamily: bodyFont,
    color: color,
    fontSize: 12,
    fontWeight: FontWeight.w600,
    height: 1.35,
  );
}
