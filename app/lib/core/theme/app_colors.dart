import 'package:flutter/material.dart';

/// Centralized color palette for birdsight.ai.
///
/// Single source of truth derived from `birdsight_ai_ui_design_philosophy.pdf`.
/// Color balance target: ~65% Glacier/White, ~20% Deep Fjord,
/// ~10% cool supporting colors, ~5% accent colors.
abstract final class AppColors {
  /// Primary text and strong contrast.
  static const Color deepFjord = Color(0xFF183447);

  /// Main app background.
  static const Color glacier = Color(0xFFEEF6F8);

  /// Soft panels and selected surfaces.
  static const Color frost = Color(0xFFDCECF1);

  /// Supporting accent.
  static const Color iceBlue = Color(0xFFA9D2E2);

  /// Primary actions and active states.
  static const Color arcticTeal = Color(0xFF4FAEAA);

  /// Discovery and map accents.
  static const Color sky = Color(0xFF8CBFE0);

  /// Playful secondary accent.
  static const Color mistLavender = Color(0xFFB9B7E8);

  /// Occasional highlights.
  static const Color softCoral = Color(0xFFF39A8B);

  /// Badges and warm contrast.
  static const Color buttercream = Color(0xFFF2DDA1);

  /// Secondary text.
  static const Color slate = Color(0xFF607887);

  /// Cards and elevated surfaces.
  static const Color white = Color(0xFFFFFFFF);

  /// Subtle hairline border derived from Frost.
  static const Color border = Color(0xFFD2E4EA);

  /// Soft shadow tint derived from Deep Fjord.
  static const Color shadow = Color(0x14183447);
}
