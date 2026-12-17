import 'package:flutter/foundation.dart';

enum VerificationStatus {
  pendingVerification('Pending Verification'),
  communityVerified('Community Verified'),
  needsReview('Needs Review');

  const VerificationStatus(this.label);
  final String label;
}

enum SightingSource { community, userSubmission }

@immutable
class BirdSighting {
  const BirdSighting({
    required this.id,
    required this.speciesId,
    required this.speciesCommonName,
    required this.speciesScientificName,
    required this.imageUrl,
    required this.approximateLatitude,
    required this.approximateLongitude,
    required this.locationName,
    required this.regionName,
    required this.sightedAt,
    required this.verificationStatus,
    required this.notes,
    required this.isSensitiveSpecies,
    this.localImagePath,
    this.observerLabel,
    this.source = SightingSource.community,
  });

  final String id;
  final String speciesId;
  final String speciesCommonName;
  final String speciesScientificName;
  final String imageUrl;
  final String? localImagePath;
  final double approximateLatitude;
  final double approximateLongitude;
  final String locationName;
  final String regionName;
  final DateTime sightedAt;
  final VerificationStatus verificationStatus;
  final String notes;
  final bool isSensitiveSpecies;

  /// Only populated when publicly appropriate and never reveals identity for
  /// sensitive species or private profiles.
  final String? observerLabel;
  final SightingSource source;

  Map<String, dynamic> toJson() => {
        'id': id,
        'speciesId': speciesId,
        'speciesCommonName': speciesCommonName,
        'speciesScientificName': speciesScientificName,
        'imageUrl': imageUrl,
        'localImagePath': localImagePath,
        'approximateLatitude': approximateLatitude,
        'approximateLongitude': approximateLongitude,
        'locationName': locationName,
        'regionName': regionName,
        'sightedAt': sightedAt.toIso8601String(),
        'verificationStatus': verificationStatus.name,
        'notes': notes,
        'isSensitiveSpecies': isSensitiveSpecies,
        'observerLabel': observerLabel,
        'source': source.name,
      };

  factory BirdSighting.fromJson(Map<String, dynamic> json) => BirdSighting(
        id: json['id'] as String,
        speciesId: json['speciesId'] as String,
        speciesCommonName: json['speciesCommonName'] as String,
        speciesScientificName: json['speciesScientificName'] as String,
        imageUrl: json['imageUrl'] as String,
        localImagePath: json['localImagePath'] as String?,
        approximateLatitude: (json['approximateLatitude'] as num).toDouble(),
        approximateLongitude: (json['approximateLongitude'] as num).toDouble(),
        locationName: json['locationName'] as String,
        regionName: json['regionName'] as String,
        sightedAt: DateTime.parse(json['sightedAt'] as String),
        verificationStatus: VerificationStatus.values.firstWhere(
          (e) => e.name == json['verificationStatus'],
          orElse: () => VerificationStatus.pendingVerification,
        ),
        notes: json['notes'] as String? ?? '',
        isSensitiveSpecies: json['isSensitiveSpecies'] as bool? ?? false,
        observerLabel: json['observerLabel'] as String?,
        source: SightingSource.values.firstWhere(
          (e) => e.name == json['source'],
          orElse: () => SightingSource.community,
        ),
      );
}

@immutable
class BirdingHotspot {
  const BirdingHotspot({
    required this.id,
    required this.name,
    required this.state,
    required this.latitude,
    required this.longitude,
    required this.description,
    required this.bestSeason,
    required this.notableSpeciesIds,
  });

  final String id;
  final String name;
  final String state;
  final double latitude;
  final double longitude;
  final String description;
  final String bestSeason;
  final List<String> notableSpeciesIds;
}
