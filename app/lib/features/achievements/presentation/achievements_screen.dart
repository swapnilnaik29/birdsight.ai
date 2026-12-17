import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../data/models/achievement.dart';
import '../../../data/models/bird_sighting.dart';

class AchievementsScreen extends ConsumerWidget {
  const AchievementsScreen({super.key});

  IconData _iconForKey(String key) {
    switch (key) {
      case 'feather':
        return Icons.flutter_dash_rounded;
      case 'collection':
        return Icons.collections_bookmark_rounded;
      case 'water':
        return Icons.water_rounded;
      case 'sunrise':
        return Icons.wb_sunny_outlined;
      case 'audio':
        return Icons.graphic_eq_rounded;
      case 'compass':
        return Icons.explore_rounded;
      case 'map':
        return Icons.map_rounded;
      default:
        return Icons.workspace_premium_rounded;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final achievements = ref.watch(achievementsProvider);
    final collection = ref.watch(collectionProvider);
    final allSpecies = ref.watch(allSpeciesProvider);
    final sightings = ref.watch(sightingsProvider);
    final profile = ref.watch(userProfileProvider);

    final userSightingsCount = sightings
        .where((s) => s.source == SightingSource.userSubmission)
        .length;
    final unlockedCount = achievements.where((a) => a.isUnlocked).length;
    final collectionPercent = allSpecies.isEmpty
        ? 0
        : ((collection.length / allSpecies.length) * 100).round();

    return Scaffold(
      backgroundColor: AppColors.glacier,
      appBar: AppBar(
        title: const Text('Milestones & Badges'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: AppSpacing.screenPadding,
          children: [
            // Summary metrics
            Row(
              children: [
                Expanded(
                  child: _StatTile(
                    label: 'Discovered',
                    value: '${collection.length}/${allSpecies.length}',
                    subtitle: '$collectionPercent% complete',
                    icon: Icons.collections_bookmark_outlined,
                    tint: AppColors.arcticTeal,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _StatTile(
                    label: 'Sightings',
                    value: '$userSightingsCount',
                    subtitle: 'Submitted',
                    icon: Icons.add_location_alt_outlined,
                    tint: AppColors.sky,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _StatTile(
                    label: 'Streak',
                    value: '${profile.explorationStreakDays}d',
                    subtitle: 'Active',
                    icon: Icons.local_fire_department_outlined,
                    tint: AppColors.softCoral,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Field Achievements', style: textTheme.headlineMedium),
                StatusBadge(
                  label: '$unlockedCount of ${achievements.length} unlocked',
                  icon: Icons.workspace_premium_rounded,
                  backgroundColor: AppColors.buttercream,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),

            ...achievements.map(
              (achievement) => Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: _AchievementCard(
                  achievement: achievement,
                  icon: _iconForKey(achievement.iconKey),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.tint,
  });

  final String label;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: AppSpacing.cardPadding,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadii.cardBorderRadius,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: tint, size: 22),
          const SizedBox(height: AppSpacing.xs),
          Text(value, style: textTheme.headlineMedium),
          Text(label, style: textTheme.labelMedium),
          Text(subtitle, style: textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _AchievementCard extends StatelessWidget {
  const _AchievementCard({
    required this.achievement,
    required this.icon,
  });

  final Achievement achievement;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final unlocked = achievement.isUnlocked;

    return Container(
      padding: AppSpacing.cardPadding,
      decoration: BoxDecoration(
        color: unlocked ? AppColors.white : AppColors.frost.withValues(alpha: 0.7),
        borderRadius: AppRadii.cardBorderRadius,
        border: Border.all(
          color: unlocked ? AppColors.arcticTeal : AppColors.border,
          width: unlocked ? 1.5 : 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: unlocked ? AppColors.buttercream : AppColors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              icon,
              color: unlocked ? AppColors.deepFjord : AppColors.slate,
              size: 26,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        achievement.title,
                        style: textTheme.titleMedium,
                      ),
                    ),
                    StatusBadge(
                      label: unlocked
                          ? 'Unlocked'
                          : '${achievement.currentCount}/${achievement.targetCount}',
                      icon: unlocked
                          ? Icons.check_circle_rounded
                          : Icons.hourglass_bottom_rounded,
                      backgroundColor:
                          unlocked ? AppColors.frost : AppColors.white,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  achievement.description,
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.sm),
                ClipRRect(
                  borderRadius: AppRadii.pillBorderRadius,
                  child: LinearProgressIndicator(
                    value: achievement.progress,
                    minHeight: 7,
                    backgroundColor: AppColors.glacier,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      unlocked ? AppColors.arcticTeal : AppColors.sky,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
