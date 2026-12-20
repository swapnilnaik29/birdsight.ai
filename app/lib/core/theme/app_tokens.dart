import 'package:flutter/material.dart';

/// Single source of truth for the birdsight.ai color palette.
/// Matches birdsight_ai_ui_design_philosophy.pdf v1.1.
class AppColors {
  AppColors._();

  static const Color deepFjord = Color(0xFF183447);
  static const Color glacier = Color(0xFFEEF6F8);
  static const Color frost = Color(0xFFDCECF1);
  static const Color iceBlue = Color(0xFFA9D2E2);
  static const Color arcticTeal = Color(0xFF4FAEAA);
  static const Color sky = Color(0xFF8CBFE0);
  static const Color mistLavender = Color(0xFFB9B7E8);
  static const Color softCoral = Color(0xFFF39A8B);
  static const Color buttercream = Color(0xFFF2DDA1);
  static const Color slate = Color(0xFF607887);
  static const Color white = Color(0xFFFFFFFF);

  // Subtle derived shades for borders/dividers/contrast states.
  static const Color border = Color(0xFFD0E3E9);
  static const Color arcticTealDark = Color(0xFF398A87);
  static const Color softCoralBg = Color(0xFFFDECE9);
  static const Color buttercreamBg = Color(0xFFFBF3DC);
  static const Color frostLight = Color(0xFFE7F2F5);
}

/// 8 px spacing rhythm, 20-24 px card corners, and restrained motion durations.
class AppTokens {
  AppTokens._();

  static const double space1 = 4.0;
  static const double space2 = 8.0;
  static const double space3 = 12.0;
  static const double space4 = 16.0;
  static const double space5 = 20.0;
  static const double space6 = 24.0;
  static const double space8 = 32.0;
  static const double space10 = 40.0;

  static const double radiusSmall = 12.0;
  static const double radiusMedium = 16.0;
  static const double radiusCard = 22.0;
  static const double radiusCardLarge = 24.0;
  static const double radiusPill = 999.0;

  static const Duration animFast = Duration(milliseconds: 160);
  static const Duration animMedium = Duration(milliseconds: 240);
  static const Duration animSlow = Duration(milliseconds: 300);

  static Duration motionDuration(BuildContext context, Duration normal) {
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return reduce ? Duration.zero : normal;
  }

  static List<BoxShadow> get subtleShadow => [
        BoxShadow(
          color: AppColors.deepFjord.withValues(alpha: 0.05),
          blurRadius: 16,
          offset: const Offset(0, 6),
        ),
      ];
}
