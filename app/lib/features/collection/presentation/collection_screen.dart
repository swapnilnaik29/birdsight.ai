import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/bird_photo.dart';
import '../../../core/widgets/empty_state_card.dart';
import '../../../data/models/bird_species.dart';

enum _CollectionStatusFilter { all, discovered, undiscovered }

class CollectionScreen extends ConsumerStatefulWidget {
  const CollectionScreen({super.key});

  @override
  ConsumerState<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends ConsumerState<CollectionScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  _CollectionStatusFilter _statusFilter = _CollectionStatusFilter.all;
  BirdCategory? _categoryFilter;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final allSpecies = ref.watch(allSpeciesProvider);
    final collection = ref.watch(collectionProvider);
    final collectedIds = collection.map((e) => e.speciesId).toSet();

    final completionRatio =
        allSpecies.isEmpty ? 0.0 : collectedIds.length / allSpecies.length;
    final completionPercent = (completionRatio * 100).round();

    final filtered = allSpecies.where((s) {
      final isDiscovered = collectedIds.contains(s.id);
      if (_statusFilter == _CollectionStatusFilter.discovered &&
          !isDiscovered) {
        return false;
      }
      if (_statusFilter == _CollectionStatusFilter.undiscovered &&
          isDiscovered) {
        return false;
      }
      if (_categoryFilter != null && s.category != _categoryFilter) {
        return false;
      }
      final q = _query.trim().toLowerCase();
      if (q.isNotEmpty) {
        return s.commonName.toLowerCase().contains(q) ||
            s.scientificName.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.glacier,
      appBar: AppBar(
        title: const Text('Bird Collection'),
        actions: [
          IconButton(
            tooltip: 'Achievements',
            icon: const Icon(Icons.workspace_premium_outlined),
            onPressed: () => context.push('/achievements'),
          ),
        ],
      ),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.xs,
                AppSpacing.md,
                AppSpacing.md,
              ),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  // Completion header card
                  Container(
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
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Indian Winter Field Guide',
                              style: textTheme.titleMedium,
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.frost,
                                borderRadius: AppRadii.pillBorderRadius,
                              ),
                              child: Text(
                                '$completionPercent% Complete',
                                style: textTheme.labelMedium?.copyWith(
                                  color: AppColors.deepFjord,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${collectedIds.length} of ${allSpecies.length} species discovered',
                          style: textTheme.bodySmall,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        ClipRRect(
                          borderRadius: AppRadii.pillBorderRadius,
                          child: LinearProgressIndicator(
                            value: completionRatio,
                            minHeight: 10,
                            backgroundColor: AppColors.frost,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              AppColors.arcticTeal,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Search
                  TextField(
                    controller: _searchController,
                    onChanged: (val) => setState(() => _query = val),
                    decoration: InputDecoration(
                      hintText: 'Filter collection by species...',
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: AppColors.slate,
                      ),
                      suffixIcon: _query.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _query = '');
                              },
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),

                  // Status & Category filters
                  SizedBox(
                    height: 38,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        ChoiceChip(
                          label: const Text('All'),
                          selected:
                              _statusFilter == _CollectionStatusFilter.all &&
                                  _categoryFilter == null,
                          onSelected: (_) => setState(() {
                            _statusFilter = _CollectionStatusFilter.all;
                            _categoryFilter = null;
                          }),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        ChoiceChip(
                          label: const Text('Discovered'),
                          selected: _statusFilter ==
                              _CollectionStatusFilter.discovered,
                          onSelected: (_) => setState(() {
                            _statusFilter = _CollectionStatusFilter.discovered;
                          }),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        ChoiceChip(
                          label: const Text('Undiscovered'),
                          selected: _statusFilter ==
                              _CollectionStatusFilter.undiscovered,
                          onSelected: (_) => setState(() {
                            _statusFilter =
                                _CollectionStatusFilter.undiscovered;
                          }),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        ...BirdCategory.values.map(
                          (cat) => Padding(
                            padding: const EdgeInsets.only(right: AppSpacing.xs),
                            child: ChoiceChip(
                              label: Text(cat.label),
                              selected: _categoryFilter == cat,
                              onSelected: (selected) => setState(() {
                                _categoryFilter = selected ? cat : null;
                              }),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ]),
              ),
            ),
            if (filtered.isEmpty)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                sliver: SliverToBoxAdapter(
                  child: EmptyStateCard(
                    icon: Icons.collections_bookmark_outlined,
                    title: 'No birds match this filter',
                    message:
                        'Reset your search or category filter to view all species in your Pokédex.',
                    actionLabel: 'Show All',
                    onAction: () {
                      _searchController.clear();
                      setState(() {
                        _query = '';
                        _statusFilter = _CollectionStatusFilter.all;
                        _categoryFilter = null;
                      });
                    },
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.xl,
                ),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: AppSpacing.sm,
                    crossAxisSpacing: AppSpacing.sm,
                    childAspectRatio: 0.78,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final species = filtered[index];
                      final isDiscovered = collectedIds.contains(species.id);
                      return _CollectionGridCard(
                        species: species,
                        isDiscovered: isDiscovered,
                        onTap: () => context.push('/species/${species.id}'),
                      );
                    },
                    childCount: filtered.length,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CollectionGridCard extends StatelessWidget {
  const _CollectionGridCard({
    required this.species,
    required this.isDiscovered,
    required this.onTap,
  });

  final BirdSpecies species;
  final bool isDiscovered;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: isDiscovered ? AppColors.white : AppColors.frost,
      borderRadius: AppRadii.cardBorderRadius,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.cardBorderRadius,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: AppRadii.cardBorderRadius,
            border: Border.all(
              color: isDiscovered ? AppColors.border : AppColors.iceBlue,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    BirdPhoto(
                      imageUrl: species.imageUrl,
                      grayscale: !isDiscovered,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(AppRadii.card),
                      ),
                    ),
                    if (!isDiscovered)
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.deepFjord.withValues(alpha: 0.25),
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(AppRadii.card),
                          ),
                        ),
                        child: const Center(
                          child: Icon(
                            Icons.lock_outline_rounded,
                            color: AppColors.white,
                            size: 28,
                          ),
                        ),
                      ),
                    Positioned(
                      top: 8,
                      left: 8,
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
                          species.formattedNumber,
                          style: textTheme.labelSmall?.copyWith(
                            color: AppColors.deepFjord,
                          ),
                        ),
                      ),
                    ),
                    if (isDiscovered)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: const BoxDecoration(
                            color: AppColors.arcticTeal,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.check_rounded,
                            color: AppColors.white,
                            size: 14,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      species.commonName,
                      style: textTheme.labelLarge?.copyWith(
                        color: isDiscovered
                            ? AppColors.deepFjord
                            : AppColors.slate,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isDiscovered
                          ? species.scientificName
                          : 'Undiscovered • Tap to learn',
                      style: textTheme.bodySmall?.copyWith(
                        fontStyle:
                            isDiscovered ? FontStyle.italic : FontStyle.normal,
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
    );
  }
}
