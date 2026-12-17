import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/bird_photo.dart';
import '../../../core/widgets/empty_state_card.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../data/models/bird_sighting.dart';

enum _MapDateFilter {
  all('All Dates'),
  last24h('24h'),
  last3d('3 Days'),
  last7d('7 Days');

  const _MapDateFilter(this.label);
  final String label;
}

class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();

  bool _showListView = false;
  String _searchQuery = '';
  String? _selectedSpeciesId;
  String? _selectedRegion;
  _MapDateFilter _dateFilter = _MapDateFilter.all;
  BirdSighting? _selectedSighting;

  @override
  void dispose() {
    _searchController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  List<BirdSighting> _applyFilters(List<BirdSighting> sightings) {
    final now = DateTime.now();
    final q = _searchQuery.trim().toLowerCase();

    return sightings.where((s) {
      if (_selectedSpeciesId != null && s.speciesId != _selectedSpeciesId) {
        return false;
      }
      if (_selectedRegion != null &&
          !s.regionName.toLowerCase().contains(_selectedRegion!.toLowerCase())) {
        return false;
      }
      if (q.isNotEmpty) {
        final matches = s.speciesCommonName.toLowerCase().contains(q) ||
            s.speciesScientificName.toLowerCase().contains(q) ||
            s.locationName.toLowerCase().contains(q) ||
            s.regionName.toLowerCase().contains(q);
        if (!matches) return false;
      }
      switch (_dateFilter) {
        case _MapDateFilter.all:
          break;
        case _MapDateFilter.last24h:
          if (now.difference(s.sightedAt).inHours > 24) return false;
        case _MapDateFilter.last3d:
          if (now.difference(s.sightedAt).inDays > 3) return false;
        case _MapDateFilter.last7d:
          if (now.difference(s.sightedAt).inDays > 7) return false;
      }
      return true;
    }).toList();
  }

  void _focusHotspot(BirdingHotspot hotspot) {
    setState(() {
      _showListView = false;
      _selectedSighting = null;
    });
    _mapController.move(LatLng(hotspot.latitude, hotspot.longitude), 8.5);
  }

  void _openSightingDetails(BirdSighting sighting) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => _SightingDetailSheet(sighting: sighting),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final allSightings = ref.watch(sightingsProvider);
    final hotspots = ref.watch(sightingRepositoryProvider).getHotspots();
    final allSpecies = ref.watch(allSpeciesProvider);
    final filtered = _applyFilters(allSightings);

    return Scaffold(
      backgroundColor: AppColors.glacier,
      appBar: AppBar(
        title: const Text('Sightings Map'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: false,
                  icon: Icon(Icons.map_outlined, size: 18),
                  label: Text('Map'),
                ),
                ButtonSegment(
                  value: true,
                  icon: Icon(Icons.view_list_rounded, size: 18),
                  label: Text('List'),
                ),
              ],
              selected: {_showListView},
              onSelectionChanged: (val) {
                setState(() => _showListView = val.first);
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/submit-sighting'),
        backgroundColor: AppColors.arcticTeal,
        foregroundColor: AppColors.white,
        icon: const Icon(Icons.add_location_alt_rounded),
        label: const Text('Report Sighting'),
      ),
      body: Column(
        children: [
          // Search & Filter Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.md,
              AppSpacing.sm,
            ),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  onChanged: (val) => setState(() => _searchQuery = val),
                  decoration: InputDecoration(
                    hintText: 'Search sanctuary, region, or species...',
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: AppColors.slate,
                    ),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                SizedBox(
                  height: 38,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      // Date filters
                      ..._MapDateFilter.values.map(
                        (filter) => Padding(
                          padding: const EdgeInsets.only(right: AppSpacing.xs),
                          child: ChoiceChip(
                            label: Text(filter.label),
                            selected: _dateFilter == filter,
                            onSelected: (_) =>
                                setState(() => _dateFilter = filter),
                          ),
                        ),
                      ),
                      // Species filter dropdown trigger
                      Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.xs),
                        child: ActionChip(
                          avatar: const Icon(Icons.filter_list_rounded, size: 16),
                          label: Text(
                            _selectedSpeciesId == null
                                ? 'All Species'
                                : allSpecies
                                        .where((s) => s.id == _selectedSpeciesId)
                                        .firstOrNull
                                        ?.commonName ??
                                    'Species',
                          ),
                          onPressed: () async {
                            final picked = await showModalBottomSheet<String?>(
                              context: context,
                              backgroundColor: AppColors.white,
                              shape: const RoundedRectangleBorder(
                                borderRadius: BorderRadius.vertical(
                                  top: Radius.circular(24),
                                ),
                              ),
                              builder: (context) => ListView(
                                shrinkWrap: true,
                                padding: AppSpacing.screenPadding,
                                children: [
                                  Text(
                                    'Filter by Species',
                                    style: textTheme.titleLarge,
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  ListTile(
                                    title: const Text('All Species'),
                                    onTap: () => Navigator.pop(context, ''),
                                  ),
                                  ...allSpecies.map(
                                    (s) => ListTile(
                                      title: Text(s.commonName),
                                      subtitle: Text(s.scientificName),
                                      onTap: () => Navigator.pop(context, s.id),
                                    ),
                                  ),
                                ],
                              ),
                            );
                            if (picked != null) {
                              setState(() {
                                _selectedSpeciesId =
                                    picked.isEmpty ? null : picked;
                              });
                            }
                          },
                        ),
                      ),
                      if (_selectedRegion != null)
                        ActionChip(
                          avatar: const Icon(Icons.close_rounded, size: 16),
                          label: Text(_selectedRegion!),
                          onPressed: () =>
                              setState(() => _selectedRegion = null),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Popular Hotspots Strip
          SizedBox(
            height: 40,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              scrollDirection: Axis.horizontal,
              itemCount: hotspots.length,
              separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.xs),
              itemBuilder: (context, index) {
                final hotspot = hotspots[index];
                return ActionChip(
                  backgroundColor: AppColors.white,
                  side: const BorderSide(color: AppColors.border),
                  avatar: const Icon(
                    Icons.place_outlined,
                    size: 16,
                    color: AppColors.arcticTeal,
                  ),
                  label: Text(hotspot.name),
                  onPressed: () => _focusHotspot(hotspot),
                );
              },
            ),
          ),
          const SizedBox(height: AppSpacing.xs),

          // Main Content: Map or List
          Expanded(
            child: _showListView
                ? _buildListView(filtered)
                : _buildMapView(filtered, hotspots),
          ),
        ],
      ),
    );
  }

  Widget _buildMapView(
    List<BirdSighting> sightings,
    List<BirdingHotspot> hotspots,
  ) {
    final textTheme = Theme.of(context).textTheme;

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: const LatLng(22.5, 78.9),
            initialZoom: 4.8,
            onTap: (_, __) => setState(() => _selectedSighting = null),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'ai.birdsight.app',
            ),
            MarkerLayer(
              markers: sightings.map((sighting) {
                final isSelected = _selectedSighting?.id == sighting.id;
                final markerColor = sighting.isSensitiveSpecies
                    ? AppColors.mistLavender
                    : sighting.verificationStatus ==
                            VerificationStatus.communityVerified
                        ? AppColors.arcticTeal
                        : AppColors.buttercream;

                return Marker(
                  point: LatLng(
                    sighting.approximateLatitude,
                    sighting.approximateLongitude,
                  ),
                  width: isSelected ? 48 : 40,
                  height: isSelected ? 48 : 40,
                  child: GestureDetector(
                    onTap: () {
                      setState(() => _selectedSighting = sighting);
                      _openSightingDetails(sighting);
                    },
                    child: AnimatedContainer(
                      duration: AppMotion.resolve(context, AppMotion.fast),
                      decoration: BoxDecoration(
                        color: markerColor,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.white,
                          width: isSelected ? 3 : 2,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: AppColors.shadow,
                            blurRadius: 8,
                            offset: Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Icon(
                        sighting.isSensitiveSpecies
                            ? Icons.shield_outlined
                            : Icons.flutter_dash_rounded,
                        color: AppColors.deepFjord,
                        size: isSelected ? 22 : 18,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
        // Legend pill
        Positioned(
          left: AppSpacing.md,
          bottom: AppSpacing.md,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: AppColors.white.withValues(alpha: 0.94),
              borderRadius: AppRadii.cardBorderRadius,
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${sightings.length} approximate sightings',
                  style: textTheme.labelMedium?.copyWith(
                    color: AppColors.deepFjord,
                  ),
                ),
                const SizedBox(height: 4),
                const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _LegendDot(color: AppColors.arcticTeal, label: 'Verified'),
                    SizedBox(width: 8),
                    _LegendDot(color: AppColors.buttercream, label: 'Pending'),
                    SizedBox(width: 8),
                    _LegendDot(
                      color: AppColors.mistLavender,
                      label: 'Sensitive',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildListView(List<BirdSighting> sightings) {
    final textTheme = Theme.of(context).textTheme;
    if (sightings.isEmpty) {
      return Padding(
        padding: AppSpacing.screenPadding,
        child: EmptyStateCard(
          icon: Icons.map_outlined,
          title: 'No matching sightings',
          message:
              'Try clearing your date or species filter to see recent wetland sightings across India.',
          actionLabel: 'Reset Filters',
          onAction: () {
            _searchController.clear();
            setState(() {
              _searchQuery = '';
              _selectedSpeciesId = null;
              _selectedRegion = null;
              _dateFilter = _MapDateFilter.all;
            });
          },
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        96,
      ),
      itemCount: sightings.length,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, index) {
        final sighting = sightings[index];
        final dateStr =
            DateFormat('MMM d, yyyy • h:mm a').format(sighting.sightedAt);
        return Material(
          color: AppColors.white,
          borderRadius: AppRadii.cardBorderRadius,
          child: InkWell(
            onTap: () => _openSightingDetails(sighting),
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
                    width: 72,
                    height: 72,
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
                        ),
                        Text(
                          sighting.locationName,
                          style: textTheme.bodySmall,
                        ),
                        Text(dateStr, style: textTheme.bodySmall),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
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
                            if (sighting.isSensitiveSpecies)
                              const StatusBadge(
                                label: 'Approx. Location',
                                icon: Icons.shield_outlined,
                                backgroundColor: AppColors.frost,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}

class _SightingDetailSheet extends StatelessWidget {
  const _SightingDetailSheet({required this.sighting});

  final BirdSighting sighting;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final dateStr =
        DateFormat('EEEE, MMM d • h:mm a').format(sighting.sightedAt);

    return SafeArea(
      child: Padding(
        padding: AppSpacing.cardPaddingLarge,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                BirdPhoto(
                  imageUrl: sighting.imageUrl,
                  localPath: sighting.localImagePath,
                  width: 84,
                  height: 84,
                  borderRadius: BorderRadius.circular(16),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        sighting.speciesCommonName,
                        style: textTheme.headlineMedium,
                      ),
                      Text(
                        sighting.speciesScientificName,
                        style: textTheme.bodySmall?.copyWith(
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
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
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            _DetailRow(
              icon: Icons.place_outlined,
              label: '${sighting.locationName} (${sighting.regionName})',
            ),
            _DetailRow(icon: Icons.calendar_today_outlined, label: dateStr),
            if (sighting.observerLabel != null && !sighting.isSensitiveSpecies)
              _DetailRow(
                icon: Icons.person_outline_rounded,
                label: 'Observed by ${sighting.observerLabel}',
              ),
            if (sighting.isSensitiveSpecies)
              const _DetailRow(
                icon: Icons.shield_outlined,
                label:
                    'Sensitive species: exact coordinates & observer identity hidden.',
              ),
            if (sighting.notes.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Container(
                width: double.infinity,
                padding: AppSpacing.cardPadding,
                decoration: BoxDecoration(
                  color: AppColors.glacier,
                  borderRadius: AppRadii.cardBorderRadius,
                ),
                child: Text(sighting.notes, style: textTheme.bodyMedium),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  context.push('/species/${sighting.speciesId}');
                },
                child: const Text('View Species Profile'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Icon(icon, size: 16, color: AppColors.slate),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}
