import '../datasources/local_storage_datasource.dart';
import '../mock_data/mock_sightings.dart';
import '../models/bird_sighting.dart';

abstract class SightingRepository {
  List<BirdSighting> getAllSightings();
  List<BirdingHotspot> getHotspots();
  Future<BirdSighting> submitSighting(BirdSighting sighting);
}

class LocalSightingRepository implements SightingRepository {
  LocalSightingRepository(this._localStorage)
      : _communitySightings = buildInitialMockSightings();

  final LocalStorageDataSource _localStorage;
  final List<BirdSighting> _communitySightings;

  @override
  List<BirdSighting> getAllSightings() {
    final userSightings = _localStorage.loadUserSightings();
    final combined = [...userSightings, ..._communitySightings];
    combined.sort((a, b) => b.sightedAt.compareTo(a.sightedAt));
    return combined;
  }

  @override
  List<BirdingHotspot> getHotspots() => mockBirdingHotspots;

  @override
  Future<BirdSighting> submitSighting(BirdSighting sighting) async {
    // Responsible wildlife observation:
    // Never expose exact coordinates for sensitive species, and never
    // automatically mark user submissions as verified.
    final sanitizedLat = sighting.isSensitiveSpecies
        ? double.parse(sighting.approximateLatitude.toStringAsFixed(1))
        : double.parse(sighting.approximateLatitude.toStringAsFixed(2));
    final sanitizedLng = sighting.isSensitiveSpecies
        ? double.parse(sighting.approximateLongitude.toStringAsFixed(1))
        : double.parse(sighting.approximateLongitude.toStringAsFixed(2));

    final sanitized = BirdSighting(
      id: sighting.id,
      speciesId: sighting.speciesId,
      speciesCommonName: sighting.speciesCommonName,
      speciesScientificName: sighting.speciesScientificName,
      imageUrl: sighting.imageUrl,
      localImagePath: sighting.localImagePath,
      approximateLatitude: sanitizedLat,
      approximateLongitude: sanitizedLng,
      locationName: sighting.isSensitiveSpecies
          ? '${sighting.regionName} (Approximate)'
          : sighting.locationName,
      regionName: sighting.regionName,
      sightedAt: sighting.sightedAt,
      verificationStatus: VerificationStatus.pendingVerification,
      notes: sighting.notes,
      isSensitiveSpecies: sighting.isSensitiveSpecies,
      observerLabel: sighting.isSensitiveSpecies ? null : sighting.observerLabel,
      source: SightingSource.userSubmission,
    );

    final existing = _localStorage.loadUserSightings();
    await _localStorage.saveUserSightings([sanitized, ...existing]);
    return sanitized;
  }
}
