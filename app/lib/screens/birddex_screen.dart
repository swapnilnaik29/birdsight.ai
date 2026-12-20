import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_tokens.dart';
import '../core/widgets/common_widgets.dart';
import '../models/app_models.dart';
import '../state/app_state.dart';
import 'species_detail_screen.dart';

enum _BirddexFilter { all, discovered, undiscovered, sensitive, audioOnly }

class BirddexScreen extends ConsumerStatefulWidget {
  const BirddexScreen({super.key});

  @override
  ConsumerState<BirddexScreen> createState() => _BirddexScreenState();
}

class _BirddexScreenState extends ConsumerState<BirddexScreen> {
  final _searchCtrl = TextEditingController();
  _BirddexFilter _filter = _BirddexFilter.all;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<SpeciesEntry> _applyFilter(List<SpeciesEntry> all) {
    final q = _searchCtrl.text.trim().toLowerCase();
    return all.where((s) {
      if (q.isNotEmpty &&
          !s.commonName.toLowerCase().contains(q) &&
          !s.scientificName.toLowerCase().contains(q)) {
        return false;
      }
      switch (_filter) {
        case _BirddexFilter.all:
          return true;
        case _BirddexFilter.discovered:
          return s.discovered;
        case _BirddexFilter.undiscovered:
          return !s.discovered;
        case _BirddexFilter.sensitive:
          return s.sensitive;
        case _BirddexFilter.audioOnly:
          return s.audioSupported;
      }
    }).toList();
  }

  @override
  Widget build(BuildContext context, ) {
    final speciesAsync = ref.watch(speciesCatalogProvider);
    final baseUrl = ref.watch(apiBaseUrlProvider);
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: AppColors.glacier,
      appBar: AppBar(title: const Text('Birddex')),
      body: speciesAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.arcticTeal),
        ),
        error: (err, _) => Padding(
          padding: const EdgeInsets.all(AppTokens.space5),
          child: ErrorStateCard(
            message: err.toString(),
            onRetry: () => ref.invalidate(speciesCatalogProvider),
          ),
        ),
        data: (data) {
          final (total, discovered, list) = data;
          final filtered = _applyFilter(list);
          final ratio = total > 0 ? discovered / total : 0.0;

          return RefreshIndicator(
            color: AppColors.arcticTeal,
            onRefresh: () async => ref.invalidate(speciesCatalogProvider),
            child: ListView(
              padding: const EdgeInsets.all(AppTokens.space5),
              children: [
                // Progress summary card
                Container(
                  padding: const EdgeInsets.all(AppTokens.space4),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(AppTokens.radiusCard),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            '$discovered / $total discovered',
                            style: theme.textTheme.titleMedium,
                          ),
                          const Spacer(),
                          Text(
                            '${(ratio * 100).round()}%',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: AppColors.arcticTealDark,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppTokens.space2),
                      ClipRRect(
                        borderRadius:
                            BorderRadius.circular(AppTokens.radiusPill),
                        child: LinearProgressIndicator(
                          value: ratio,
                          minHeight: 8,
                          backgroundColor: AppColors.frost,
                          valueColor: const AlwaysStoppedAnimation(
                            AppColors.arcticTeal,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppTokens.space4),
                TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search common or scientific name...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() {});
                            },
                            icon: const Icon(Icons.close_rounded, size: 18),
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: AppTokens.space3),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _filterChip('All ($total)', _BirddexFilter.all),
                      _filterChip(
                          'Discovered ($discovered)', _BirddexFilter.discovered),
                      _filterChip('Undiscovered', _BirddexFilter.undiscovered),
                      _filterChip('Sensitive', _BirddexFilter.sensitive),
                      _filterChip('Call ID', _BirddexFilter.audioOnly),
                    ],
                  ),
                ),
                const SizedBox(height: AppTokens.space4),
                if (filtered.isEmpty)
                  EmptyStateCard(
                    icon: Icons.search_off_rounded,
                    title: 'No matching species',
                    message: 'Try clearing your search or switching filters.',
                    actionLabel: 'Reset filters',
                    onAction: () {
                      _searchCtrl.clear();
                      setState(() => _filter = _BirddexFilter.all);
                    },
                  )
                else
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final cols = constraints.maxWidth >= 600 ? 3 : 2;
                      final ratio = constraints.maxWidth < 360 ? 0.72 : 0.78;
                      return GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate:
                            SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: cols,
                          mainAxisSpacing: AppTokens.space3,
                          crossAxisSpacing: AppTokens.space3,
                          childAspectRatio: ratio,
                        ),
                        itemCount: filtered.length,
                        itemBuilder: (ctx, i) => _SpeciesCard(
                          species: filtered[i],
                          imageUrl: filtered[i].resolvedImageUrl(baseUrl),
                        ),
                      );
                    },
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _filterChip(String label, _BirddexFilter value) {
    final selected = _filter == value;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => setState(() => _filter = value),
      ),
    );
  }
}

class _SpeciesCard extends StatelessWidget {
  const _SpeciesCard({required this.species, this.imageUrl});

  final SpeciesEntry species;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final indexLabel = '#${(species.modelIndex + 1).toString().padLeft(2, '0')}';

    return InkWell(
      borderRadius: BorderRadius.circular(AppTokens.radiusCard),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => SpeciesDetailScreen(species: species),
        ),
      ),
      child: Container(
        padding: const EdgeInsets.all(AppTokens.space3),
        decoration: BoxDecoration(
          // Only the card box is grey for undiscovered species; the photo stays crisp.
          color: species.discovered ? AppColors.white : const Color(0xFFE5EAED),
          borderRadius: BorderRadius.circular(AppTokens.radiusCard),
          border: Border.all(
            color: species.discovered
                ? AppColors.arcticTeal.withValues(alpha: 0.55)
                : const Color(0xFFCFD8DD),
            width: species.discovered ? 1.4 : 1,
          ),
          boxShadow: AppTokens.subtleShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SpeciesVisualTile(
              commonName: species.commonName,
              imageUrl: imageUrl,
              discovered: true,
              sensitive: species.sensitive,
              height: 92,
            ),
            const SizedBox(height: AppTokens.space2),
            Row(
              children: [
                Text(indexLabel, style: theme.textTheme.labelSmall),
                const Spacer(),
                if (species.discovered)
                  const Icon(Icons.check_circle_rounded,
                      size: 16, color: AppColors.arcticTealDark)
                else if (species.sensitive)
                  const Icon(Icons.shield_outlined,
                      size: 15, color: AppColors.softCoral),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              species.commonName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall?.copyWith(
                color: species.discovered
                    ? AppColors.deepFjord
                    : AppColors.slate,
              ),
            ),
            Text(
              species.scientificName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                fontStyle: FontStyle.italic,
                fontSize: 11,
              ),
            ),
            const Spacer(),
            Text(
              species.discovered ? 'Discovered' : 'Undiscovered',
              style: theme.textTheme.labelSmall?.copyWith(
                color: species.discovered
                    ? AppColors.arcticTealDark
                    : AppColors.slate,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
