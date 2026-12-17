import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/bird_photo.dart';
import '../../../core/widgets/empty_state_card.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../data/models/collection_entry.dart';

class SpeciesDetailScreen extends ConsumerStatefulWidget {
  const SpeciesDetailScreen({super.key, required this.speciesId});

  final String speciesId;

  @override
  ConsumerState<SpeciesDetailScreen> createState() =>
      _SpeciesDetailScreenState();
}

class _SpeciesDetailScreenState extends ConsumerState<SpeciesDetailScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flutterController;

  @override
  void initState() {
    super.initState();
    _flutterController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
  }

  @override
  void dispose() {
    _flutterController.dispose();
    super.dispose();
  }

  Future<void> _collectSpecies(String speciesId, String commonName) async {
    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (!reduceMotion) {
      await _flutterController.forward();
      await _flutterController.reverse();
    }

    await ref.read(collectionProvider.notifier).collectBird(
          CollectedBird(
            speciesId: speciesId,
            discoveredAt: DateTime.now(),
            discoveryMethod: DiscoveryMethod.manual,
            notes: 'Logged from Species Field Guide.',
          ),
        );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$commonName added to your collection!'),
        backgroundColor: AppColors.deepFjord,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final species = ref.watch(speciesRepositoryProvider).getById(widget.speciesId);

    if (species == null) {
      return Scaffold(
        backgroundColor: AppColors.glacier,
        appBar: AppBar(title: const Text('Species Not Found')),
        body: Padding(
          padding: AppSpacing.screenPadding,
          child: EmptyStateCard(
            icon: Icons.search_off_rounded,
            title: 'Species unavailable',
            message: 'We could not find this bird in the local field guide.',
            actionLabel: 'Back',
            onAction: () => context.pop(),
          ),
        ),
      );
    }

    final collection = ref.watch(collectionProvider);
    final collectedEntry =
        collection.where((e) => e.speciesId == species.id).firstOrNull;
    final isCollected = collectedEntry != null;
    final profile = ref.watch(userProfileProvider);
    final isSaved = profile.savedSpeciesIds.contains(species.id);
    final related = ref.watch(speciesRepositoryProvider).getRelatedSpecies(species);

    return Scaffold(
      backgroundColor: AppColors.glacier,
      appBar: AppBar(
        title: Text(species.formattedNumber),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
        actions: [
          IconButton(
            tooltip: isSaved ? 'Remove from Saved' : 'Save Bird',
            icon: Icon(
              isSaved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
              color: isSaved ? AppColors.arcticTeal : AppColors.deepFjord,
            ),
            onPressed: () => ref
                .read(userProfileProvider.notifier)
                .toggleSavedSpecies(species.id),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppSpacing.screenPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Large Bird Photograph
              Container(
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: AppRadii.cardLargeBorderRadius,
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BirdPhoto(
                      imageUrl: species.imageUrl,
                      localPath: collectedEntry?.localPhotoPath,
                      height: 250,
                      width: double.infinity,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(AppRadii.cardLarge),
                      ),
                    ),
                    Padding(
                      padding: AppSpacing.cardPadding,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: AppSpacing.xs,
                            runSpacing: AppSpacing.xs,
                            children: [
                              StatusBadge(
                                label: species.category.label,
                                icon: Icons.category_outlined,
                              ),
                              StatusBadge(
                                label: species.conservationStatus.label,
                                icon: Icons.shield_outlined,
                                backgroundColor: species.isSensitive
                                    ? AppColors.mistLavender
                                        .withValues(alpha: 0.35)
                                    : AppColors.frost,
                              ),
                              if (isCollected)
                                StatusBadge(
                                  label:
                                      'Collected ${DateFormat('MMM d').format(collectedEntry.discoveredAt)}',
                                  icon: Icons.check_circle_rounded,
                                  backgroundColor: AppColors.buttercream,
                                ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            species.commonName,
                            style: textTheme.headlineLarge,
                          ),
                          Text(
                            species.scientificName,
                            style: textTheme.bodyMedium?.copyWith(
                              color: AppColors.slate,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            species.description,
                            style: textTheme.bodyLarge,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Action Buttons
              Row(
                children: [
                  if (!isCollected)
                    Expanded(
                      child: ScaleTransition(
                        scale: Tween<double>(begin: 1.0, end: 1.06)
                            .animate(_flutterController),
                        child: ElevatedButton.icon(
                          onPressed: () =>
                              _collectSpecies(species.id, species.commonName),
                          icon: const Icon(Icons.add_task_rounded),
                          label: const Text('Collect Bird'),
                        ),
                      ),
                    )
                  else
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: null,
                        icon: const Icon(Icons.check_circle_rounded),
                        label: const Text('In Collection'),
                      ),
                    ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => context.push(
                        '/submit-sighting?speciesId=${species.id}',
                      ),
                      icon: const Icon(Icons.add_location_alt_outlined),
                      label: const Text('Report Sighting'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),

              _DetailSection(
                title: 'Physical Characteristics',
                body: species.physicalCharacteristics,
              ),
              _DetailSection(title: 'Habitat', body: species.habitat),
              _DetailSection(title: 'Diet', body: species.diet),
              _DetailSection(title: 'Distribution', body: species.distribution),
              _DetailSection(
                title: 'Call & Vocalization',
                body: species.callDescription,
              ),

              const SizedBox(height: AppSpacing.sm),
              Text('Interesting Facts', style: textTheme.titleMedium),
              const SizedBox(height: AppSpacing.xs),
              ...species.interestingFacts.map(
                (fact) => Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: Icon(
                          Icons.circle,
                          size: 6,
                          color: AppColors.arcticTeal,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(child: Text(fact, style: textTheme.bodyMedium)),
                    ],
                  ),
                ),
              ),

              if (related.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.lg),
                Text('Related Species', style: textTheme.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                SizedBox(
                  height: 152,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: related.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(width: AppSpacing.sm),
                    itemBuilder: (context, index) {
                      final rel = related[index];
                      return SizedBox(
                        width: 140,
                        child: Material(
                          color: AppColors.white,
                          borderRadius: AppRadii.cardBorderRadius,
                          child: InkWell(
                            onTap: () => context.push('/species/${rel.id}'),
                            borderRadius: AppRadii.cardBorderRadius,
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: AppRadii.cardBorderRadius,
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  BirdPhoto(
                                    imageUrl: rel.imageUrl,
                                    height: 92,
                                    width: 140,
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(AppRadii.card),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.all(8),
                                    child: Text(
                                      rel.commonName,
                                      style: textTheme.labelLarge,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailSection extends StatelessWidget {
  const _DetailSection({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: AppSpacing.cardPadding,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadii.cardBorderRadius,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(body, style: textTheme.bodyMedium),
        ],
      ),
    );
  }
}
