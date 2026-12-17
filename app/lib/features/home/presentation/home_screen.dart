import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/bird_photo.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../data/models/bird_sighting.dart';
import '../../../data/models/bird_species.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _greetingText() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  void _submitSearch(String value) {
    final q = value.trim();
    if (q.isEmpty) {
      context.go('/explore');
    } else {
      context.go('/explore?q=${Uri.encodeQueryComponent(q)}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final profile = ref.watch(userProfileProvider);
    final allSpecies = ref.watch(allSpeciesProvider);
    final featuredBird = ref.watch(featuredBirdProvider);
    final collection = ref.watch(collectionProvider);
    final sightings = ref.watch(sightingsProvider);
    final achievements = ref.watch(achievementsProvider);

    final collectedSpecies = collection
        .map((c) => allSpecies.where((s) => s.id == c.speciesId).firstOrNull)
        .whereType<BirdSpecies>()
        .toList();
    final migratoryHighlights =
        allSpecies.where((s) => s.isMigratory).take(5).toList();
    final nearbySightings = sightings.take(3).toList();
    final progressRatio =
        allSpecies.isEmpty ? 0.0 : collection.length / allSpecies.length;
    final unlockedCount = achievements.where((a) => a.isUnlocked).length;

    return Scaffold(
      backgroundColor: AppColors.glacier,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.xl,
              ),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  // Top branding + greeting + profile avatar
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.arcticTeal,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.flutter_dash_rounded,
                          color: AppColors.white,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'birdsight.ai',
                              style: textTheme.labelMedium?.copyWith(
                                color: AppColors.arcticTeal,
                                letterSpacing: 0.5,
                              ),
                            ),
                            Text(
                              '${_greetingText()}, ${profile.username}',
                              style: textTheme.titleLarge,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      InkWell(
                        onTap: () => context.push('/achievements'),
                        borderRadius: AppRadii.pillBorderRadius,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xs,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.buttercream,
                            borderRadius: AppRadii.pillBorderRadius,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.workspace_premium_rounded,
                                size: 16,
                                color: AppColors.deepFjord,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '$unlockedCount',
                                style: textTheme.labelMedium?.copyWith(
                                  color: AppColors.deepFjord,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      GestureDetector(
                        onTap: () => context.push('/profile'),
                        child: CircleAvatar(
                          radius: 20,
                          backgroundColor: AppColors.frost,
                          child: Text(
                            profile.username.isNotEmpty
                                ? profile.username[0].toUpperCase()
                                : 'B',
                            style: textTheme.titleMedium?.copyWith(
                              color: AppColors.deepFjord,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Search bar
                  TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: _submitSearch,
                    decoration: InputDecoration(
                      hintText: 'Search Indian birds, calls, or habitats...',
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: AppColors.slate,
                      ),
                      suffixIcon: IconButton(
                        tooltip: 'Search species',
                        icon: const Icon(
                          Icons.arrow_forward_rounded,
                          color: AppColors.arcticTeal,
                        ),
                        onPressed: () => _submitSearch(_searchController.text),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  // Quick Action Cards
                  Row(
                    children: [
                      Expanded(
                        child: _QuickActionCard(
                          icon: Icons.photo_camera_rounded,
                          label: 'Identify\na Bird',
                          accentColor: AppColors.arcticTeal,
                          isPrimary: true,
                          onTap: () => context.push('/identify'),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: _QuickActionCard(
                          icon: Icons.graphic_eq_rounded,
                          label: 'Hear\nMode',
                          accentColor: AppColors.mistLavender,
                          onTap: () => context.go('/hear'),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: _QuickActionCard(
                          icon: Icons.map_rounded,
                          label: 'Explore\nMap',
                          accentColor: AppColors.sky,
                          onTap: () => context.go('/map'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  // Featured Bird of the Day
                  Text(
                    'Featured Bird of the Day',
                    style: textTheme.headlineMedium,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _FeaturedBirdCard(
                    species: featuredBird,
                    onTap: () => context.push('/species/${featuredBird.id}'),
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  // Discovery Progress Card
                  _DiscoveryProgressCard(
                    collectedCount: collection.length,
                    totalCount: allSpecies.length,
                    progress: progressRatio,
                    streakDays: profile.explorationStreakDays,
                    onOpenCollection: () => context.go('/collection'),
                    onOpenAchievements: () => context.push('/achievements'),
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  // Recently Discovered Birds
                  _SectionHeader(
                    title: 'Recently Discovered',
                    actionLabel: 'Collection',
                    onAction: () => context.go('/collection'),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  if (collectedSpecies.isEmpty)
                    Container(
                      padding: AppSpacing.cardPadding,
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: AppRadii.cardBorderRadius,
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.photo_camera_outlined,
                            color: AppColors.arcticTeal,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              'Identify your first bird to start your collection.',
                              style: textTheme.bodyMedium,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    SizedBox(
                      height: 176,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: collectedSpecies.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(width: AppSpacing.sm),
                        itemBuilder: (context, index) {
                          final species = collectedSpecies[index];
                          return _MiniSpeciesCard(
                            species: species,
                            onTap: () => context.push('/species/${species.id}'),
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: AppSpacing.lg),

                  // Seasonal Bird Highlights
                  _SectionHeader(
                    title: 'Winter Migratory Highlights',
                    actionLabel: 'Explore all',
                    onAction: () => context.go('/explore'),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  SizedBox(
                    height: 176,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: migratoryHighlights.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(width: AppSpacing.sm),
                      itemBuilder: (context, index) {
                        final species = migratoryHighlights[index];
                        return _MiniSpeciesCard(
                          species: species,
                          badgeText: 'Migratory',
                          onTap: () => context.push('/species/${species.id}'),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  // Nearby Sightings
                  _SectionHeader(
                    title: 'Recent Wetland Sightings',
                    actionLabel: 'Open Map',
                    onAction: () => context.go('/map'),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  ...nearbySightings.map(
                    (sighting) => Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: _SightingPreviewTile(
                        sighting: sighting,
                        onTap: () => context.go('/map'),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    required this.icon,
    required this.label,
    required this.accentColor,
    required this.onTap,
    this.isPrimary = false,
  });

  final IconData icon;
  final String label;
  final Color accentColor;
  final VoidCallback onTap;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: isPrimary ? AppColors.arcticTeal : AppColors.white,
      borderRadius: AppRadii.cardBorderRadius,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.cardBorderRadius,
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            borderRadius: AppRadii.cardBorderRadius,
            border: isPrimary
                ? null
                : Border.all(color: AppColors.border, width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isPrimary
                      ? AppColors.white.withValues(alpha: 0.22)
                      : accentColor.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  color: isPrimary ? AppColors.white : AppColors.deepFjord,
                  size: 22,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                label,
                style: textTheme.labelLarge?.copyWith(
                  color: isPrimary ? AppColors.white : AppColors.deepFjord,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeaturedBirdCard extends StatelessWidget {
  const _FeaturedBirdCard({
    required this.species,
    required this.onTap,
  });

  final BirdSpecies species;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: AppColors.white,
      borderRadius: AppRadii.cardLargeBorderRadius,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.cardLargeBorderRadius,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: AppRadii.cardLargeBorderRadius,
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  BirdPhoto(
                    imageUrl: species.imageUrl,
                    height: 200,
                    width: double.infinity,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(AppRadii.cardLarge),
                    ),
                  ),
                  Positioned(
                    top: AppSpacing.sm,
                    left: AppSpacing.sm,
                    child: StatusBadge(
                      label: species.isMigratory ? 'Winter Migrant' : 'Resident',
                      icon: species.isMigratory
                          ? Icons.flight_takeoff_rounded
                          : Icons.park_rounded,
                      backgroundColor: AppColors.white.withValues(alpha: 0.92),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: AppSpacing.cardPadding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            species.commonName,
                            style: textTheme.titleLarge,
                          ),
                        ),
                        const Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 16,
                          color: AppColors.slate,
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      species.scientificName,
                      style: textTheme.bodySmall?.copyWith(
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      species.description,
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppColors.slate,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DiscoveryProgressCard extends StatelessWidget {
  const _DiscoveryProgressCard({
    required this.collectedCount,
    required this.totalCount,
    required this.progress,
    required this.streakDays,
    required this.onOpenCollection,
    required this.onOpenAchievements,
  });

  final int collectedCount;
  final int totalCount;
  final double progress;
  final int streakDays;
  final VoidCallback onOpenCollection;
  final VoidCallback onOpenAchievements;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final percent = (progress * 100).round();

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
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Discovery Progress', style: textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      '$collectedCount of $totalCount species collected ($percent%)',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              StatusBadge(
                label: '$streakDays day streak',
                icon: Icons.local_fire_department_rounded,
                backgroundColor: AppColors.buttercream,
                foregroundColor: AppColors.deepFjord,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: AppRadii.pillBorderRadius,
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 10,
              backgroundColor: AppColors.frost,
              valueColor: const AlwaysStoppedAnimation<Color>(
                AppColors.arcticTeal,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              TextButton(
                onPressed: onOpenCollection,
                child: const Text('View Collection'),
              ),
              const SizedBox(width: AppSpacing.xs),
              TextButton(
                onPressed: onOpenAchievements,
                child: const Text('Achievements'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(title, style: textTheme.headlineMedium),
        ),
        TextButton(
          onPressed: onAction,
          child: Text(actionLabel),
        ),
      ],
    );
  }
}

class _MiniSpeciesCard extends StatelessWidget {
  const _MiniSpeciesCard({
    required this.species,
    required this.onTap,
    this.badgeText,
  });

  final BirdSpecies species;
  final VoidCallback onTap;
  final String? badgeText;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SizedBox(
      width: 148,
      child: Material(
        color: AppColors.white,
        borderRadius: AppRadii.cardBorderRadius,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadii.cardBorderRadius,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: AppRadii.cardBorderRadius,
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  children: [
                    BirdPhoto(
                      imageUrl: species.imageUrl,
                      height: 102,
                      width: 148,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(AppRadii.card),
                      ),
                    ),
                    if (badgeText != null)
                      Positioned(
                        top: 6,
                        left: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.white.withValues(alpha: 0.9),
                            borderRadius: AppRadii.pillBorderRadius,
                          ),
                          child: Text(
                            badgeText!,
                            style: textTheme.labelSmall?.copyWith(
                              color: AppColors.deepFjord,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.xs + 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        species.commonName,
                        style: textTheme.labelLarge,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        species.scientificName,
                        style: textTheme.bodySmall?.copyWith(
                          fontStyle: FontStyle.italic,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SightingPreviewTile extends StatelessWidget {
  const _SightingPreviewTile({
    required this.sighting,
    required this.onTap,
  });

  final BirdSighting sighting;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final dateLabel = DateFormat('MMM d, h:mm a').format(sighting.sightedAt);

    return Material(
      color: AppColors.white,
      borderRadius: AppRadii.cardBorderRadius,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.cardBorderRadius,
        child: Container(
          padding: AppSpacing.cardPadding,
          decoration: BoxDecoration(
            borderRadius: AppRadii.cardBorderRadius,
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              BirdPhoto(
                imageUrl: sighting.imageUrl,
                localPath: sighting.localImagePath,
                height: 64,
                width: 64,
                borderRadius: BorderRadius.circular(14),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sighting.speciesCommonName,
                      style: textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${sighting.locationName} • $dateLabel',
                      style: textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    StatusBadge(
                      label: sighting.verificationStatus.label,
                      icon: sighting.verificationStatus ==
                              VerificationStatus.communityVerified
                          ? Icons.verified_rounded
                          : Icons.schedule_rounded,
                      backgroundColor: sighting.verificationStatus ==
                              VerificationStatus.communityVerified
                          ? AppColors.frost
                          : AppColors.buttercream,
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.slate,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
