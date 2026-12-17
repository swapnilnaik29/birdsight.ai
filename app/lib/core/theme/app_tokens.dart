import 'package:flutter/material.dart';

/// Spacing, border radii, elevation, and motion tokens for birdsight.ai.
///
/// Uses an 8 px spacing rhythm, 20–24 px card corners, and 150–300 ms motion.
abstract final class AppSpacing {
  static const double xxs = 4.0;
  static const double xs = 8.0;
  static const double sm = 12.0;
  static const double md = 16.0;
  static const double lg = 24.0;
  static const double xl = 32.0;
  static const double xxl = 48.0;

  static const EdgeInsets screenPadding = EdgeInsets.symmetric(
    horizontal: md,
    vertical: md,
  );
  static const EdgeInsets cardPadding = EdgeInsets.all(md);
  static const EdgeInsets cardPaddingLarge = EdgeInsets.all(lg);
}

abstract final class AppRadii {
  static const double sm = 12.0;
  static const double md = 16.0;
  static const double card = 20.0;
  static const double cardLarge = 24.0;
  static const double pill = 999.0;

  static final BorderRadius cardBorderRadius = BorderRadius.circular(card);
  static final BorderRadius cardLargeBorderRadius = BorderRadius.circular(
    cardLarge,
  );
  static final BorderRadius buttonBorderRadius = BorderRadius.circular(md);
  static final BorderRadius pillBorderRadius = BorderRadius.circular(pill);
}

abstract final class AppMotion {
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration normal = Duration(milliseconds: 220);
  static const Duration slow = Duration(milliseconds: 300);
  static const Curve easeOut = Curves.easeOutCubic;
  static const Curve easeInOut = Curves.easeInOutCubic;

  /// Returns [Duration.zero] when the platform requests reduced motion.
  static Duration resolve(BuildContext context, Duration duration) {
    final disableAnimations =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return disableAnimations ? Duration.zero : duration;
  }
}
