import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/bird_photo.dart';
import '../../../core/widgets/empty_state_card.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../data/models/bird_species.dart';

enum _ExploreFilter {
  all('All'),
  migratory('Migratory'),
  resident('Resident'),
  wetland('Wetland'),
  waterfowl('Waterfowl'),
  raptor('Raptors'),
  songbird('Songbirds');

  const _ExploreFilter(this.label);
  final String label;
}

class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key, this.initialQuery = ''});

  final String initialQuery;

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  late final TextEditingController _searchController;
  late String _query;
  _ExploreFilter _activeFilter = _ExploreFilter.all;

  @override
  void initState() {
    super.initState();
    _query = widget.initialQuery;
    _searchController = TextEditingController(text: widget.initialQuery);
  }

  @override
  void didUpdateWidget(covariant ExploreScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialQuery != oldWidget.initialQuery &&
        widget.initialQuery.isNotEmpty) {
      _searchController.text = widget.initialQuery;
      _query = widget.initialQuery;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<BirdSpecies> _filterSpecies(List<BirdSpecies> all) {
    final q = _query.trim().toLowerCase();
    return all.where((s) {
      switch (_activeFilter) {
        case _ExploreFilter.all:
          break;
        case _ExploreFilter.migratory:
          if (!s.isMigratory) return false;
        case _ExploreFilter.resident:
          if (s.isMigratory) return false;
        case _ExploreFilter.wetland:
          if (!s.isWetland) return false;
        case _ExploreFilter.waterfowl:
          if (s.category != BirdCategory.waterfowl) return false;
        case _ExploreFilter.raptor:
          if (s.category != BirdCategory.raptor) return false;
        case _ExploreFilter.songbird:
          if (s.category != BirdCategory.songbird) return false;
      }

      if (q.isNotEmpty) {
        return s.commonName.toLowerCase().contains(q) ||
            s.scientificName.toLowerCase().contains(q) ||
            s.habitat.toLowerCase().contains(q) ||
            s.distribution.toLowerCase().contains(q);
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final allSpecies = ref.watch(allSpeciesProvider);
    final collection = ref.watch(collectionProvider);
    final collectedIds = collection.map((e) => e.speciesId).toSet();
    final filtered = _filterSpecies(allSpecies);
    final popularSpecies = allSpecies.where((s) => s.isFeatured).toList();

    return Scaffold(
      backgroundColor: AppColors.glacier,
      appBar: AppBar(
        title: const Text('Explore Species'),
        actions: [
          IconButton(
            tooltip: 'Identify by Photo',
            icon: const Icon(Icons.photo_camera_outlined),
            onPressed: () => context.push('/identify'),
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
                  TextField(
                    controller: _searchController,
                    onChanged: (val) => setState(() => _query = val),
                    decoration: InputDecoration(
                      hintText: 'Search common or scientific name...',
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
                  SizedBox(
                    height: 38,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _ExploreFilter.values.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(width: AppSpacing.xs),
                      itemBuilder: (context, index) {
                        final filter = _ExploreFilter.values[index];
                        return ChoiceChip(
                          label: Text(filter.label),
                          selected: _activeFilter == filter,
                          onSelected: (_) =>
                              setState(() => _activeFilter = filter),
                        );
                      },
                    ),
                  ),
                  if (_query.isEmpty && _activeFilter == _ExploreFilter.all) ...[
                    const SizedBox(height: AppSpacing.lg),
                    Text('Popular Winter Species', style: textTheme.titleLarge),
                    const SizedBox(height: AppSpacing.sm),
                    SizedBox(
                      height: 154,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: popularSpecies.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(width: AppSpacing.sm),
                        itemBuilder: (context, index) {
                          final bird = popularSpecies[index];
                          return SizedBox(
                            width: 210,
                            child: Material(
                              color: AppColors.white,
                              borderRadius: AppRadii.cardBorderRadius,
                              child: InkWell(
                                onTap: () =>
                                    context.push('/species/${bird.id}'),
                                borderRadius: AppRadii.cardBorderRadius,
                                child: Container(
                                  decoration: BoxDecoration(
                                    borderRadius: AppRadii.cardBorderRadius,
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      BirdPhoto(
                                        imageUrl: bird.imageUrl,
                                        height: 94,
                                        width: 210,
                                        borderRadius:
                                            const BorderRadius.vertical(
                                          top: Radius.circular(AppRadii.card),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.all(10),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              bird.commonName,
                                              style: textTheme.labelLarge,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            Text(
                                              bird.scientificName,
                                              style:
                                                  textTheme.bodySmall?.copyWith(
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
                        },
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _activeFilter == _ExploreFilter.all
                            ? 'All Field Species'
                            : '${_activeFilter.label} Species',
                        style: textTheme.titleLarge,
                      ),
                      Text(
                        '${filtered.length} found',
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                ]),
              ),
            ),
            if (filtered.isEmpty)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                sliver: SliverToBoxAdapter(
                  child: EmptyStateCard(
                    icon: Icons.search_off_rounded,
                    title: 'No matching bird species',
                    message:
                        'Try searching by another common name, scientific name, or wetland habitat.',
                    actionLabel: 'Clear Search',
                    onAction: () {
                      _searchController.clear();
                      setState(() {
                        _query = '';
                        _activeFilter = _ExploreFilter.all;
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
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final species = filtered[index];
                      final isDiscovered = collectedIds.contains(species.id);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: Material(
                          color: AppColors.white,
                          borderRadius: AppRadii.cardBorderRadius,
                          child: InkWell(
                            onTap: () => context.push('/species/${species.id}'),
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
                                    imageUrl: species.imageUrl,
                                    width: 76,
                                    height: 76,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  const SizedBox(width: AppSpacing.md),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                species.commonName,
                                                style: textTheme.titleMedium,
                                              ),
                                            ),
                                            if (isDiscovered)
                                              const Icon(
                                                Icons.check_circle_rounded,
                                                size: 18,
                                                color: AppColors.arcticTeal,
                                              ),
                                          ],
                                        ),
                                        Text(
                                          species.scientificName,
                                          style: textTheme.bodySmall?.copyWith(
                                            fontStyle: FontStyle.italic,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          children: [
                                            StatusBadge(
                                              label: species.isMigratory
                                                  ? 'Migratory'
                                                  : 'Resident',
                                              icon: species.isMigratory
                                                  ? Icons.flight_takeoff_rounded
                                                  : Icons.park_rounded,
                                            ),
                                            if (species.isWetland)
                                              const StatusBadge(
                                                label: 'Wetland',
                                                icon: Icons.water_outlined,
                                              ),
                                          ],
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
                        ),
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
