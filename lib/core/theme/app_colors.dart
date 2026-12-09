import 'package:material_ui/material_ui.dart';

/// Cosmic Indigo / Purple design tokens for Owli.
///
/// Screens and shared components should read colours from these tokens (or
/// from `Theme.of(context).colorScheme`) so visual consistency stays centralised.
class AppColors {
  const AppColors._();

  // Cosmic background gradient.
  static const Color cosmicGradientTop = Color(0xFF3B2378);
  static const Color cosmicGradientBottom = Color(0xFF2B1760);

  static const LinearGradient cosmicGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[cosmicGradientTop, cosmicGradientBottom],
  );

  // Brand & primary accents.
  static const Color primaryPurple = Color(0xFF7C2AE8);
  static const Color primaryPurpleLight = Color(0xFF9F5FF3);
  static const Color cosmicViolet = Color(0xFF4A269B);
  static const Color cosmicVioletLight = Color(0xFF5B32B4);
  static const Color orchidPink = Color(0xFFE879F9);
  static const Color moonLavender = Color(0xFFE2D4FF);

  /// Base seed used to generate the Material 3 colour scheme.
  static const Color seed = primaryPurple;

  // Surfaces & fills (light / elevated cards).
  static const Color cardSurface = Color(0xFFFFFFFF);
  static const Color softLavender = Color(0xFFF4EFFD);
  static const Color lavenderBorder = Color(0xFFE2D6FA);
  static const Color lavenderBackPlate = Color(0xFFC8B2FA);
  static const Color warmCream = Color(0xFFFEF3D6);
  static const Color warmCreamForeground = Color(0xFF6E4508);

  // Neutral surfaces (light - preserved for backward compatibility).
  static const Color lightBackground = Color(0xFFF7F4FE);
  static const Color lightSurface = cardSurface;
  static const Color lightBorder = lavenderBorder;

  // Dark cosmic surfaces.
  static const Color darkBackground = Color(0xFF1D1042);
  static const Color darkSurface = Color(0xFF291859);
  static const Color darkSurfaceElevated = Color(0xFF34216E);
  static const Color darkBorder = Color(0xFF473385);

  // Text.
  static const Color deepPlum = Color(0xFF241152);
  static const Color mutedPlum = Color(0xFF4E3D75);
  static const Color lightTextPrimary = deepPlum;
  static const Color lightTextSecondary = mutedPlum;
  static const Color darkTextPrimary = Color(0xFFF7F4FE);
  static const Color darkTextSecondary = Color(0xFFC8BCE8);

  // Semantic accents.
  static const Color positiveMint = Color(0xFF10B981);
  static const Color cosmicAqua = Color(0xFF5CE1E6);
  static const Color brightAqua = Color(0xFF22D3EE);
  static const Color goldAccent = Color(0xFFF5B041);
  static const Color warmGold = Color(0xFFF59E0B);
  static const Color destructiveRed = Color(0xFFA61B2B);

  // Semantic aliases (preserved for backward compatibility).
  static const Color error = destructiveRed;
  static const Color success = positiveMint;
  static const Color warning = goldAccent;

  /// Subject colour-tag swatches offered in the "New Subject" dialog.
  static const List<Color> subjectTags = <Color>[
    primaryPurple,
    lavenderBackPlate,
    goldAccent,
    orchidPink,
    cosmicAqua,
  ];
}
