import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/theme/app_tokens.dart';
import '../core/widgets/common_widgets.dart';
import '../models/app_models.dart';
import '../state/app_state.dart';
import 'species_detail_screen.dart';

/// Optional custom India-focused tile server via `--dart-define=MAP_TILE_URL=...`.
const String _kOverrideTileUrl = String.fromEnvironment('MAP_TILE_URL');

enum _MapStyle {
  esriTopo('Topology', 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Topo_Map/MapServer/tile/{z}/{y}/{x}'),
  satellite('Satellite', 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}');

  const _MapStyle(this.label, this.urlTemplate);
  final String label;
  final String urlTemplate;
}

/// Default nearby center around Pune wetlands when GPS is unavailable or denied.
const LatLng _kPuneCenter = LatLng(18.5204, 73.8567);

class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  final MapController _mapController = MapController();
  bool _showMap = true;
  bool _nearMeOnly = false;
  _MapStyle _mapStyle = _MapStyle.esriTopo;
  LatLng _center = _kPuneCenter;
  bool _usingLiveGps = false;
  bool _locating = false;
  String? _selectedSightingId;

  @override
  void initState() {
    super.initState();
    _locateNearby(silent: true);
  }

  Future<void> _locateNearby({bool silent = false}) async {
    setState(() => _locating = true);
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied && !silent) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.always ||
          perm == LocationPermission.whileInUse) {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.low,
            timeLimit: Duration(seconds: 6),
          ),
        );
        if (!mounted) return;
        final target = LatLng(pos.latitude, pos.longitude);
        setState(() {
          _center = target;
          _usingLiveGps = true;
        });
        if (_showMap) {
          _mapController.move(target, 11.4);
        }
      } else if (!silent && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Showing Pune birding habitats (location off).'),
          ),
        );
      }
    } catch (_) {
      // Fall back gracefully to Pune birding habitats.
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  double? _distanceKm(SightingRecord s) {
    if (s.approxLatitude == null || s.approxLongitude == null) return null;
    final meters = Geolocator.distanceBetween(
      _center.latitude,
      _center.longitude,
      s.approxLatitude!,
      s.approxLongitude!,
    );
    return meters / 1000.0;
  }

  String _formatDistance(double km) {
    if (km < 1.0) return '${(km * 1000).round()} m away';
    if (km < 10.0) return '${km.toStringAsFixed(1)} km away';
    return '${km.round()} km away';
  }

  Future<void> _openInGoogleMaps(SightingRecord s) async {
    if (s.locationSuppressed ||
        s.approxLatitude == null ||
        s.approxLongitude == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Exact location is protected for this sensitive species.'),
        ),
      );
      return;
    }
    final lat = s.approxLatitude!.toStringAsFixed(5);
    final lon = s.approxLongitude!.toStringAsFixed(5);
    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=$lat,$lon',
    );
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open Google Maps.')),
      );
    }
  }

  void _openMarkerPopup(
    BuildContext context,
    SightingRecord s,
    String baseUrl,
    SpeciesEntry? speciesEntry,
  ) {
    setState(() => _selectedSightingId = s.id);
    final dist = _distanceKm(s);
    final resolvedImg = s.resolvedImageUrl(baseUrl);
    final theme = Theme.of(context);

    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppColors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.radiusCardLarge),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppTokens.space5),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header + close button
                Row(
                  children: [
                    if (speciesEntry != null)
                      StatusPill(
                        label: '#${(speciesEntry.modelIndex + 1).toString().padLeft(2, '0')} • Birddex',
                        icon: Icons.menu_book_outlined,
                        backgroundColor: AppColors.frost,
                      ),
                    const Spacer(),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: AppTokens.space2),
                SpeciesVisualTile(
                  commonName: s.commonName,
                  imageUrl: resolvedImg,
                  discovered: speciesEntry?.discovered ?? true,
                  sensitive: s.isSensitive,
                  height: 170,
                  borderRadius: AppTokens.radiusCard,
                ),
                const SizedBox(height: AppTokens.space3),
                Text(s.commonName, style: theme.textTheme.headlineSmall),
                Text(
                  s.scientificName,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: AppColors.slate,
                    fontStyle: FontStyle.italic,
                  ),
                ),
                const SizedBox(height: AppTokens.space3),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    StatusPill(
                      label: s.source == 'audio_ai' ? 'Call ID' : 'Photo ID',
                      icon: s.source == 'audio_ai'
                          ? Icons.graphic_eq_rounded
                          : Icons.photo_camera_outlined,
                      backgroundColor: AppColors.frostLight,
                    ),
                    if (s.habitatTag != null && s.habitatTag!.isNotEmpty)
                      StatusPill(
                        label: s.habitatTag!,
                        icon: Icons.park_outlined,
                        backgroundColor: AppColors.frostLight,
                      ),
                    if (s.isSensitive) StatusPill.sensitive(),
                  ],
                ),
                const SizedBox(height: AppTokens.space4),
                Container(
                  padding: const EdgeInsets.all(AppTokens.space3),
                  decoration: BoxDecoration(
                    color: AppColors.frostLight,
                    borderRadius: BorderRadius.circular(AppTokens.radiusMedium),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.location_on_outlined,
                              size: 18, color: AppColors.arcticTealDark),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              s.locationLabel,
                              style: theme.textTheme.titleSmall,
                            ),
                          ),
                        ],
                      ),
                      if (dist != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          _formatDistance(dist),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppColors.arcticTealDark,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      const SizedBox(height: 4),
                      Text(
                        s.locationSuppressed
                            ? 'Location protected for wildlife safety.'
                            : 'Tap Go There to open this exact spot in Google Maps.',
                        style: theme.textTheme.labelSmall,
                      ),
                    ],
                  ),
                ),
                if (speciesEntry != null) ...[
                  const SizedBox(height: AppTokens.space3),
                  Container(
                    padding: const EdgeInsets.all(AppTokens.space3),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius:
                          BorderRadius.circular(AppTokens.radiusMedium),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Birddex Info',
                            style: theme.textTheme.titleSmall),
                        const SizedBox(height: 4),
                        Text(
                          speciesEntry.description,
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Habitat: ${speciesEntry.habitat}',
                          style: theme.textTheme.labelSmall,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          speciesEntry.discovered
                              ? 'Status: In your Birddex'
                              : 'Status: Not yet discovered',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: speciesEntry.discovered
                                ? AppColors.arcticTealDark
                                : AppColors.slate,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: AppTokens.space4),
                Row(
                  children: [
                    if (!s.locationSuppressed &&
                        s.approxLatitude != null &&
                        s.approxLongitude != null)
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            _openInGoogleMaps(s);
                          },
                          icon: const Icon(Icons.directions_rounded, size: 18),
                          label: const Text('Go There'),
                        ),
                      ),
                    if (!s.locationSuppressed &&
                        s.approxLatitude != null &&
                        speciesEntry != null)
                      const SizedBox(width: AppTokens.space2),
                    if (speciesEntry != null)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            Navigator.of(context).push(
                              PageRouteBuilder(
                                transitionDuration: AppTokens.motionDuration(
                                    context, AppTokens.animMedium),
                                pageBuilder: (_, anim, __) => FadeTransition(
                                  opacity: anim,
                                  child: SpeciesDetailScreen(
                                    species: speciesEntry,
                                  ),
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.menu_book_outlined, size: 18),
                          label: const Text('Birddex'),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sightingsAsync = ref.watch(communitySightingsProvider);
    final speciesAsync = ref.watch(speciesCatalogProvider);
    final baseUrl = ref.watch(apiBaseUrlProvider);
    final theme = Theme.of(context);

    final speciesByCode = <String, SpeciesEntry>{
      for (final s in (speciesAsync.valueOrNull?.$3 ?? const <SpeciesEntry>[]))
        s.speciesCode: s,
    };

    final activeTileUrl = _kOverrideTileUrl.isNotEmpty
        ? _kOverrideTileUrl
        : _mapStyle.urlTemplate;

    return Scaffold(
      backgroundColor: AppColors.glacier,
      appBar: AppBar(
        title: const Text('Explore Sightings'),
        actions: [
          IconButton(
            tooltip: 'Center on nearby area',
            onPressed: _locating ? null : () => _locateNearby(silent: false),
            icon: _locating
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.arcticTealDark,
                    ),
                  )
                : const Icon(Icons.my_location_rounded,
                    color: AppColors.deepFjord),
          ),
          IconButton(
            tooltip: _showMap ? 'Show list only' : 'Show map view',
            onPressed: () => setState(() => _showMap = !_showMap),
            icon: Icon(
              _showMap ? Icons.view_list_rounded : Icons.map_outlined,
              color: AppColors.deepFjord,
            ),
          ),
        ],
      ),
      body: sightingsAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.arcticTeal),
        ),
        error: (err, _) => Padding(
          padding: const EdgeInsets.all(AppTokens.space5),
          child: ErrorStateCard(
            message: err.toString(),
            onRetry: () => ref.invalidate(communitySightingsProvider),
          ),
        ),
        data: (rawSightings) {
          final sorted = [...rawSightings];
          sorted.sort((a, b) {
            final da = _distanceKm(a) ?? double.infinity;
            final db = _distanceKm(b) ?? double.infinity;
            return da.compareTo(db);
          });

          final displayed = _nearMeOnly
              ? sorted.where((s) => (_distanceKm(s) ?? 9999) <= 50.0).toList()
              : sorted;

          final mappable = displayed
              .where((s) =>
                  !s.locationSuppressed &&
                  s.approxLatitude != null &&
                  s.approxLongitude != null)
              .toList();

          return RefreshIndicator(
            color: AppColors.arcticTeal,
            onRefresh: () async => ref.invalidate(communitySightingsProvider),
            child: ListView(
              padding: const EdgeInsets.all(AppTokens.space5),
              children: [
                // Info banner
                Container(
                  padding: const EdgeInsets.all(AppTokens.space3),
                  decoration: BoxDecoration(
                    color: AppColors.frost,
                    borderRadius: BorderRadius.circular(AppTokens.radiusMedium),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.verified_user_outlined,
                          size: 18, color: AppColors.arcticTealDark),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Share new sightings directly from Identify (photo) or Hear Mode (call).',
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: AppColors.deepFjord),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppTokens.space3),
                // Near Me & Map Style chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          avatar: const Icon(Icons.near_me_outlined, size: 16),
                          label: Text(_usingLiveGps
                              ? 'Near Me (≤50 km)'
                              : 'Near Pune (≤50 km)'),
                          selected: _nearMeOnly,
                          onSelected: (v) {
                            setState(() => _nearMeOnly = v);
                            if (v && !_usingLiveGps) _locateNearby(silent: false);
                          },
                        ),
                      ),
                      if (_showMap && _kOverrideTileUrl.isEmpty)
                        ..._MapStyle.values.map(
                          (style) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(style.label),
                              selected: _mapStyle == style,
                              onSelected: (_) =>
                                  setState(() => _mapStyle = style),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppTokens.space3),
                if (_showMap) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppTokens.radiusCard),
                    child: Container(
                      height: 320,
                      decoration: BoxDecoration(
                        color: AppColors.frost,
                        border: Border.all(color: AppColors.border),
                      ),
                      child: FlutterMap(
                        mapController: _mapController,
                        options: MapOptions(
                          initialCenter: _center,
                          initialZoom: 11.0,
                          minZoom: 4.0,
                          maxZoom: 18.0,
                          interactionOptions: const InteractionOptions(
                            flags: InteractiveFlag.all,
                          ),
                          cameraConstraint: CameraConstraint.contain(
                            bounds: LatLngBounds(
                              const LatLng(5.0, 66.0),
                              const LatLng(38.0, 99.0),
                            ),
                          ),
                        ),
                        children: [
                          TileLayer(
                            urlTemplate: activeTileUrl,
                            userAgentPackageName: 'ai.birdsight.app',
                          ),
                          MarkerLayer(
                            markers: mappable.map((s) {
                              final imgUrl = s.resolvedImageUrl(baseUrl);
                              final selected = _selectedSightingId == s.id;
                              return Marker(
                                point: LatLng(
                                  s.approxLatitude!,
                                  s.approxLongitude!,
                                ),
                                width: selected ? 54 : 44,
                                height: selected ? 54 : 44,
                                child: GestureDetector(
                                  onTap: () => _openMarkerPopup(
                                    context,
                                    s,
                                    baseUrl,
                                    speciesByCode[s.speciesCode],
                                  ),
                                  child: AnimatedContainer(
                                    duration: AppTokens.motionDuration(
                                        context, AppTokens.animFast),
                                    decoration: BoxDecoration(
                                      color: s.source == 'audio_ai'
                                          ? AppColors.sky
                                          : AppColors.arcticTeal,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: AppColors.white,
                                        width: selected ? 3.0 : 2.2,
                                      ),
                                      boxShadow: AppTokens.subtleShadow,
                                    ),
                                    child: imgUrl != null
                                        ? ClipOval(
                                            child: Image.network(
                                              imgUrl,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, __, ___) =>
                                                  _markerFallbackIcon(s),
                                            ),
                                          )
                                        : _markerFallbackIcon(s),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Tap any bird pin for details & Google Maps. Pinch to zoom.',
                          style: theme.textTheme.labelSmall,
                        ),
                      ),
                      TextButton(
                        onPressed: () => _mapController.move(_kPuneCenter, 10.6),
                        child: const Text('Pune'),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.space4),
                ],
                SectionHeader(
                  title: _nearMeOnly
                      ? 'Birds Near You (${displayed.length})'
                      : 'Recent Sightings (${displayed.length})',
                  subtitle: _usingLiveGps
                      ? 'Sorted closest to your current GPS'
                      : 'Sorted closest to Pune birding habitats',
                ),
                const SizedBox(height: AppTokens.space3),
                if (displayed.isEmpty)
                  EmptyStateCard(
                    icon: Icons.explore_outlined,
                    title: 'No sightings within 50 km',
                    message:
                        'Turn off the Near Me filter to browse all recent sightings.',
                    actionLabel: 'Show all',
                    onAction: () => setState(() => _nearMeOnly = false),
                  )
                else
                  ...displayed.map(
                    (s) => Padding(
                      padding: const EdgeInsets.only(bottom: AppTokens.space3),
                      child: InkWell(
                        borderRadius:
                            BorderRadius.circular(AppTokens.radiusCard),
                        onTap: () => _openMarkerPopup(
                          context,
                          s,
                          baseUrl,
                          speciesByCode[s.speciesCode],
                        ),
                        child: _SightingCard(
                          sighting: s,
                          imageUrl: s.resolvedImageUrl(baseUrl),
                          distanceLabel: _distanceKm(s) != null
                              ? _formatDistance(_distanceKm(s)!)
                              : null,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _markerFallbackIcon(SightingRecord s) => Icon(
        s.source == 'audio_ai'
            ? Icons.graphic_eq_rounded
            : Icons.air_rounded,
        color: AppColors.white,
        size: 18,
      );
}

class _SightingCard extends StatelessWidget {
  const _SightingCard({
    required this.sighting,
    this.imageUrl,
    this.distanceLabel,
  });

  final SightingRecord sighting;
  final String? imageUrl;
  final String? distanceLabel;

  String _formatDate(String iso) {
    try {
      final dt = DateTime.parse(iso).toLocal();
      return DateFormat('d MMM, h:mm a').format(dt);
    } catch (_) {
      return iso;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isAudio = sighting.source == 'audio_ai';

    return Container(
      padding: const EdgeInsets.all(AppTokens.space4),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppTokens.radiusCard),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Small bird thumbnail
          SizedBox(
            width: 56,
            height: 56,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppTokens.radiusMedium),
              child: imageUrl != null
                  ? Image.network(
                      imageUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _thumbFallback(isAudio),
                    )
                  : _thumbFallback(isAudio),
            ),
          ),
          const SizedBox(width: AppTokens.space3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(sighting.commonName,
                          style: theme.textTheme.titleMedium),
                    ),
                    Text(
                      _formatDate(sighting.observedAt),
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
                Text(
                  sighting.locationLabel,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: AppColors.deepFjord),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (distanceLabel != null)
                      StatusPill.confident(distanceLabel!),
                    StatusPill(
                      label: isAudio ? 'Call ID' : 'Photo ID',
                      icon: isAudio
                          ? Icons.graphic_eq_rounded
                          : Icons.photo_camera_outlined,
                      backgroundColor: AppColors.frostLight,
                    ),
                    if (sighting.isSensitive) StatusPill.sensitive(),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _thumbFallback(bool isAudio) => Container(
        color: AppColors.frost,
        child: Icon(
          isAudio ? Icons.graphic_eq_rounded : Icons.air_rounded,
          color: AppColors.arcticTealDark,
          size: 24,
        ),
      );
}
