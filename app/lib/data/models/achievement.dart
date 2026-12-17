import 'package:flutter/foundation.dart';

enum AchievementCategory { discovery, audio, community, exploration }

@immutable
class Achievement {
  const Achievement({
    required this.id,
    required this.title,
    required this.description,
    required this.iconKey,
    required this.category,
    required this.targetCount,
    required this.currentCount,
    required this.isUnlocked,
    this.unlockedAt,
  });

  final String id;
  final String title;
  final String description;
  final String iconKey;
  final AchievementCategory category;
  final int targetCount;
  final int currentCount;
  final bool isUnlocked;
  final DateTime? unlockedAt;

  double get progress =>
      targetCount <= 0 ? 0 : (currentCount / targetCount).clamp(0.0, 1.0);
}
