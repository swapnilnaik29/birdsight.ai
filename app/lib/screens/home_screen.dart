import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../core/theme/app_tokens.dart';
import '../core/widgets/common_widgets.dart';
import '../models/app_models.dart';
import '../state/app_state.dart';
import 'species_detail_screen.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  String _formatDist(SightingRecord s) {
    if (s.approxLatitude == null || s.approxLongitude == null) return '';
    // Distance relative to Pune center fallback for quick home preview.
    final km = Geolocator.distanceBetween(
          18.5204,
          73.8567,
          s.approxLatitude!,
          s.approxLongitude!,
        ) /
        1000.0;
    return km < 10 ? '${km.toStringAsFixed(1)} km' : '${km.round()} km';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final speciesAsync = ref.watch(speciesCatalogProvider);
    final sightingsAsync = ref.watch(communitySightingsProvider);
    final baseUrl = ref.watch(apiBaseUrlProvider);
    final theme = Theme.of(context);
    final firstName =
        (auth.user?.displayName.split(' ').first ?? 'Explorer').trim();

    return Scaffold(
      backgroundColor: AppColors.glacier,
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.arcticTeal,
          onRefresh: () async {
            ref.invalidate(speciesCatalogProvider);
            ref.invalidate(communitySightingsProvider);
          },
          child: ListView(
            padding: const EdgeInsets.all(AppTokens.space5),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Good morning, $firstName',
                          style: theme.textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Quiet winter wetlands, 25 supported species.',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Server settings',
                    onPressed: () => showServerConfigDialog(
                      context,
                      ref,
                      ref.read(apiBaseUrlProvider),
                    ),
                    icon: const Icon(Icons.wifi_rounded,
                        color: AppColors.deepFjord),
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.space5),
              // Primary discovery actions: Camera, Hear Mode, Explore
              Row(
                children: [
                  Expanded(
                    child: _QuickActionCard(
                      label: 'Identify',
                      subtitle: 'Camera',
                      icon: Icons.photo_camera_outlined,
                      bgColor: AppColors.arcticTeal,
                      fgColor: AppColors.white,
                      onTap: () => ref.read(activeTabProvider.notifier).state = 1,
                    ),
                  ),
                  const SizedBox(width: AppTokens.space3),
                  Expanded(
                    child: _QuickActionCard(
                      label: 'Hear Mode',
                      subtitle: 'Listen',
                      icon: Icons.graphic_eq_rounded,
                      bgColor: AppColors.frost,
                      fgColor: AppColors.deepFjord,
                      onTap: () => ref.read(activeTabProvider.notifier).state = 2,
                    ),
                  ),
                  const SizedBox(width: AppTokens.space3),
                  Expanded(
                    child: _QuickActionCard(
                      label: 'Explore',
                      subtitle: 'Sightings',
                      icon: Icons.explore_outlined,
                      bgColor: AppColors.white,
                      fgColor: AppColors.deepFjord,
                      onTap: () => ref.read(activeTabProvider.notifier).state = 4,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.space5),
              speciesAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(AppTokens.space8),
                  child: Center(
                    child: CircularProgressIndicator(color: AppColors.arcticTeal),
                  ),
                ),
                error: (err, _) => ErrorStateCard(
                  message: err.toString(),
                  onRetry: () => ref.invalidate(speciesCatalogProvider),
                ),
                data: (data) {
                  final (total, discovered, list) = data;
                  final ratio = total > 0 ? discovered / total : 0.0;
                  final recentDisc =
                      list.where((s) => s.discovered).take(3).toList();
                  final featured = list.take(4).toList();

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Birddex Progress Card
                      InkWell(
                        borderRadius:
                            BorderRadius.circular(AppTokens.radiusCard),
                        onTap: () =>
                            ref.read(activeTabProvider.notifier).state = 3,
                        child: Container(
                          padding: const EdgeInsets.all(AppTokens.space5),
                          decoration: BoxDecoration(
                            color: AppColors.white,
                            borderRadius:
                                BorderRadius.circular(AppTokens.radiusCard),
                            border: Border.all(color: AppColors.border),
                            boxShadow: AppTokens.subtleShadow,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.menu_book_outlined,
                                      color: AppColors.arcticTealDark, size: 22),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Your Birddex',
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  const Spacer(),
                                  Text(
                                    '$discovered / $total discovered',
                                    style: theme.textTheme.labelMedium?.copyWith(
                                      color: AppColors.arcticTealDark,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppTokens.space3),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(
                                    AppTokens.radiusPill),
                                child: TweenAnimationBuilder<double>(
                                  tween: Tween(begin: 0, end: ratio),
                                  duration: AppTokens.motionDuration(
                                      context, const Duration(milliseconds: 500)),
                                  curve: Curves.easeOutCubic,
                                  builder: (_, value, __) =>
                                      LinearProgressIndicator(
                                    value: value,
                                    minHeight: 8,
                                    backgroundColor: AppColors.frost,
                                    valueColor: const AlwaysStoppedAnimation(
                                      AppColors.arcticTeal,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: AppTokens.space2),
                              Text(
                                discovered == 0
                                    ? 'Start by identifying a bird photo or exploring the 25-species guide.'
                                    : 'Keep observing respectfully to unlock field badges.',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppTokens.space6),
                      SectionHeader(
                        title: 'Winter Field Picks',
                        subtitle: 'Selected from the 25 model-supported species',
                        actionLabel: 'View all',
                        onAction: () =>
                            ref.read(activeTabProvider.notifier).state = 3,
                      ),
                      const SizedBox(height: AppTokens.space3),
                      SizedBox(
                        height: 176,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: featured.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: AppTokens.space3),
                          itemBuilder: (ctx, i) {
                            final s = featured[i];
                            return InkWell(
                              borderRadius:
                                  BorderRadius.circular(AppTokens.radiusCard),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      SpeciesDetailScreen(species: s),
                                ),
                              ),
                              child: Container(
                                width: 164,
                                padding: const EdgeInsets.all(AppTokens.space3),
                                decoration: BoxDecoration(
                                  color: AppColors.white,
                                  borderRadius: BorderRadius.circular(
                                      AppTokens.radiusCard),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SpeciesVisualTile(
                                      commonName: s.commonName,
                                      imageUrl: s.resolvedImageUrl(baseUrl),
                                      discovered: s.discovered,
                                      sensitive: s.sensitive,
                                      height: 88,
                                    ),
                                    const SizedBox(height: AppTokens.space2),
                                    Text(
                                      s.commonName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.titleSmall,
                                    ),
                                    Text(
                                      s.scientificName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        fontStyle: FontStyle.italic,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: AppTokens.space6),
                      SectionHeader(
                        title: 'Birds Near You',
                        subtitle: 'Recent sightings around Pune habitats',
                        actionLabel: 'Open map',
                        onAction: () =>
                            ref.read(activeTabProvider.notifier).state = 4,
                      ),
                      const SizedBox(height: AppTokens.space3),
                      sightingsAsync.when(
                        loading: () => const SizedBox(
                          height: 80,
                          child: Center(
                            child: CircularProgressIndicator(
                              color: AppColors.arcticTeal,
                            ),
                          ),
                        ),
                        error: (_, __) => EmptyStateCard(
                          icon: Icons.location_off_outlined,
                          title: 'Nearby sightings unavailable',
                          message: 'Tap Open map to retry loading sightings.',
                          actionLabel: 'Open map',
                          onAction: () =>
                              ref.read(activeTabProvider.notifier).state = 4,
                        ),
                        data: (sightings) {
                          final nearby = sightings
                              .where((s) =>
                                  !s.locationSuppressed &&
                                  s.approxLatitude != null &&
                                  s.approxLongitude != null)
                              .toList()
                            ..sort((a, b) {
                              final da = Geolocator.distanceBetween(
                                18.5204,
                                73.8567,
                                a.approxLatitude!,
                                a.approxLongitude!,
                              );
                              final db = Geolocator.distanceBetween(
                                18.5204,
                                73.8567,
                                b.approxLatitude!,
                                b.approxLongitude!,
                              );
                              return da.compareTo(db);
                            });
                          final top = nearby.take(3).toList();
                          if (top.isEmpty) {
                            return const EmptyStateCard(
                              icon: Icons.explore_outlined,
                              title: 'No nearby sightings yet',
                              message:
                                  'Identify a bird photo or call to share the first one.',
                            );
                          }
                          return Column(
                            children: top
                                .map(
                                  (s) => Padding(
                                    padding: const EdgeInsets.only(
                                        bottom: AppTokens.space2),
                                    child: ListTile(
                                      tileColor: AppColors.white,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(
                                            AppTokens.radiusMedium),
                                        side: const BorderSide(
                                            color: AppColors.border),
                                      ),
                                      leading: SizedBox(
                                        width: 44,
                                        height: 44,
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                              AppTokens.radiusSmall),
                                          child: s.resolvedImageUrl(baseUrl) !=
                                                  null
                                              ? Image.network(
                                                  s.resolvedImageUrl(baseUrl)!,
                                                  fit: BoxFit.cover,
                                                  errorBuilder: (_, __, ___) =>
                                                      Container(
                                                    color: AppColors.frost,
                                                    child: const Icon(
                                                      Icons.air_rounded,
                                                      color: AppColors
                                                          .arcticTealDark,
                                                    ),
                                                  ),
                                                )
                                              : Container(
                                                  color: AppColors.frost,
                                                  child: const Icon(
                                                    Icons.air_rounded,
                                                    color: AppColors
                                                        .arcticTealDark,
                                                  ),
                                                ),
                                        ),
                                      ),
                                      title: Text(s.commonName,
                                          style: theme.textTheme.titleSmall),
                                      subtitle: Text(s.locationLabel,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodySmall),
                                      trailing: StatusPill.confident(
                                        _formatDist(s),
                                      ),
                                      onTap: () => ref
                                          .read(activeTabProvider.notifier)
                                          .state = 4,
                                    ),
                                  ),
                                )
                                .toList(),
                          );
                        },
                      ),
                      const SizedBox(height: AppTokens.space6),
                      const SectionHeader(
                        title: 'Recent Discoveries',
                        subtitle: 'Your latest Birddex entries',
                      ),
                      const SizedBox(height: AppTokens.space3),
                      if (recentDisc.isEmpty)
                        EmptyStateCard(
                          icon: Icons.eco_outlined,
                          title: 'No discoveries yet',
                          message:
                              'Use Identify or open any species in Birddex to log your first encounter.',
                          actionLabel: 'Open Birddex',
                          onAction: () =>
                              ref.read(activeTabProvider.notifier).state = 3,
                        )
                      else
                        ...recentDisc.map(
                          (s) => Padding(
                            padding:
                                const EdgeInsets.only(bottom: AppTokens.space3),
                            child: ListTile(
                              tileColor: AppColors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                    AppTokens.radiusMedium),
                                side: const BorderSide(color: AppColors.border),
                              ),
                              leading: SizedBox(
                                width: 46,
                                height: 46,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(
                                      AppTokens.radiusSmall),
                                  child: s.resolvedImageUrl(baseUrl) != null
                                      ? Image.network(
                                          s.resolvedImageUrl(baseUrl)!,
                                          fit: BoxFit.cover,
                                          alignment: const Alignment(0, -0.25),
                                          errorBuilder: (_, __, ___) =>
                                              Container(
                                            color: AppColors.frost,
                                            child: const Icon(
                                              Icons.eco_rounded,
                                              color: AppColors.arcticTealDark,
                                              size: 20,
                                            ),
                                          ),
                                        )
                                      : Container(
                                          color: AppColors.frost,
                                          child: const Icon(
                                            Icons.eco_rounded,
                                            color: AppColors.arcticTealDark,
                                            size: 20,
                                          ),
                                        ),
                                ),
                              ),
                              title: Text(s.commonName,
                                  style: theme.textTheme.titleSmall),
                              subtitle: Text(
                                s.scientificName,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                              trailing: StatusPill.confident('Logged'),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      SpeciesDetailScreen(species: s),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.bgColor,
    required this.fgColor,
    required this.onTap,
  });

  final String label;
  final String subtitle;
  final IconData icon;
  final Color bgColor;
  final Color fgColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(AppTokens.radiusCard),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.space3,
          vertical: AppTokens.space4,
        ),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(AppTokens.radiusCard),
          border: bgColor == AppColors.arcticTeal
              ? null
              : Border.all(color: AppColors.border),
          boxShadow: AppTokens.subtleShadow,
        ),
        child: Column(
          children: [
            Icon(icon, color: fgColor, size: 24),
            const SizedBox(height: 8),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fgColor,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              subtitle,
              style: TextStyle(
                color: fgColor.withValues(alpha: 0.78),
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
