class UserProfile {
  const UserProfile({
    required this.id,
    required this.displayName,
    required this.email,
    required this.createdAt,
  });

  final String id;
  final String displayName;
  final String email;
  final String createdAt;

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
        id: json['id'] as String,
        displayName: json['display_name'] as String,
        email: json['email'] as String,
        createdAt: json['created_at'] as String? ?? '',
      );
}

class SpeciesEntry {
  const SpeciesEntry({
    required this.modelIndex,
    required this.speciesCode,
    required this.commonName,
    required this.scientificName,
    required this.sensitive,
    required this.audioSupported,
    required this.description,
    required this.habitat,
    this.origin = '',
    this.migration = '',
    required this.contentStatus,
    this.birds525Label,
    this.birdnetLabel,
    this.imageUrl,
    this.discovered = false,
    this.discoveredAt,
    this.discoverySource,
  });

  final int modelIndex;
  final String speciesCode;
  final String commonName;
  final String scientificName;
  final bool sensitive;
  final bool audioSupported;
  final String description;
  final String habitat;
  final String origin;
  final String migration;
  final String contentStatus;
  final String? birds525Label;
  final String? birdnetLabel;
  final String? imageUrl;
  final bool discovered;
  final String? discoveredAt;
  final String? discoverySource;

  String? resolvedImageUrl(String baseUrl) {
    final raw = imageUrl;
    if (raw == null || raw.isEmpty) return null;
    if (raw.startsWith('http://') || raw.startsWith('https://')) return raw;
    final cleanBase = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    return '$cleanBase${raw.startsWith('/') ? '' : '/'}$raw';
  }

  factory SpeciesEntry.fromJson(Map<String, dynamic> json) => SpeciesEntry(
        modelIndex: (json['model_index'] as num).toInt(),
        speciesCode: json['species_code'] as String,
        commonName: json['common_name'] as String,
        scientificName: json['scientific_name'] as String,
        sensitive: json['sensitive'] as bool? ?? false,
        audioSupported: json['audio_supported'] as bool? ?? false,
        description: json['description'] as String? ?? '',
        habitat: json['habitat'] as String? ?? '',
        origin: json['origin'] as String? ?? '',
        migration: json['migration'] as String? ?? '',
        contentStatus: json['content_status'] as String? ?? '',
        birds525Label: json['birds525_label'] as String?,
        birdnetLabel: json['birdnet_label'] as String?,
        imageUrl: json['image_url'] as String?,
        discovered: json['discovered'] as bool? ?? false,
        discoveredAt: json['discovered_at'] as String?,
        discoverySource: json['discovery_source'] as String?,
      );
}

class PredictionCandidate {
  const PredictionCandidate({
    required this.commonName,
    required this.scientificName,
    required this.confidence,
    this.speciesCode,
    this.sensitive = false,
    this.inCollection = true,
    this.timeWindowS,
    this.imageUrl,
  });

  final String? speciesCode;
  final String commonName;
  final String scientificName;
  final double confidence;
  final bool sensitive;
  final bool inCollection;
  final List<double>? timeWindowS;
  final String? imageUrl;

  String? resolvedImageUrl(String baseUrl) {
    final raw = imageUrl;
    if (raw == null || raw.isEmpty) return null;
    if (raw.startsWith('http://') || raw.startsWith('https://')) return raw;
    final cleanBase = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    return '$cleanBase${raw.startsWith('/') ? '' : '/'}$raw';
  }

  factory PredictionCandidate.fromJson(Map<String, dynamic> json) {
    final winRaw = json['time_window_s'];
    List<double>? win;
    if (winRaw is List && winRaw.length == 2) {
      win = [
        (winRaw[0] as num).toDouble(),
        (winRaw[1] as num).toDouble(),
      ];
    }
    return PredictionCandidate(
      speciesCode: json['species_code'] as String?,
      commonName: json['common_name'] as String,
      scientificName: json['scientific_name'] as String,
      confidence: (json['confidence'] as num).toDouble(),
      sensitive: json['sensitive'] as bool? ?? false,
      inCollection: json['in_collection'] as bool? ?? true,
      timeWindowS: win,
      imageUrl: json['image_url'] as String?,
    );
  }
}

class IdentificationResponse {
  const IdentificationResponse({
    required this.source,
    required this.candidates,
    required this.confidence,
    required this.status,
    required this.confidenceTier,
    required this.verified,
    required this.sensitive,
    required this.modelName,
    required this.latencyMs,
    this.top1,
    this.message,
    this.newlyAwardedBadges = const [],
  });

  final String source;
  final PredictionCandidate? top1;
  final List<PredictionCandidate> candidates;
  final double confidence;
  final String status;
  final String confidenceTier;
  final bool verified;
  final bool sensitive;
  final String modelName;
  final double latencyMs;
  final String? message;
  final List<Map<String, dynamic>> newlyAwardedBadges;

  factory IdentificationResponse.fromJson(Map<String, dynamic> json) {
    final listRaw = (json['candidates'] ?? json['top3'] ?? []) as List<dynamic>;
    final candidates = listRaw
        .whereType<Map<String, dynamic>>()
        .map(PredictionCandidate.fromJson)
        .toList();
    final badgesRaw = (json['newly_awarded_badges'] ?? []) as List<dynamic>;
    return IdentificationResponse(
      source: json['source'] as String? ?? 'image',
      top1: json['top1'] is Map<String, dynamic>
          ? PredictionCandidate.fromJson(json['top1'] as Map<String, dynamic>)
          : null,
      candidates: candidates,
      confidence: (json['confidence'] as num? ?? 0).toDouble(),
      status: json['status'] as String? ?? 'no_detection',
      confidenceTier: json['confidence_tier'] as String? ?? 'not_sure',
      verified: json['verified'] as bool? ?? false,
      sensitive: json['sensitive'] as bool? ?? false,
      modelName: json['model_name'] as String? ?? 'unknown',
      latencyMs: (json['latency_ms'] as num? ?? 0).toDouble(),
      message: json['message'] as String?,
      newlyAwardedBadges: badgesRaw.whereType<Map<String, dynamic>>().toList(),
    );
  }
}

class SightingRecord {
  const SightingRecord({
    required this.id,
    required this.speciesCode,
    required this.commonName,
    required this.scientificName,
    required this.source,
    required this.verificationStatus,
    required this.observedAt,
    required this.locationLabel,
    required this.isSensitive,
    required this.locationSuppressed,
    required this.isDelayed,
    this.confidence,
    this.approxLatitude,
    this.approxLongitude,
    this.habitatTag,
    this.notes,
    this.imageUrl,
  });

  final String id;
  final String speciesCode;
  final String commonName;
  final String scientificName;
  final String source;
  final String verificationStatus;
  final String observedAt;
  final String locationLabel;
  final bool isSensitive;
  final bool locationSuppressed;
  final bool isDelayed;
  final double? confidence;
  final double? approxLatitude;
  final double? approxLongitude;
  final String? habitatTag;
  final String? notes;
  final String? imageUrl;

  String? resolvedImageUrl(String baseUrl) {
    final raw = imageUrl;
    if (raw == null || raw.isEmpty) return null;
    if (raw.startsWith('http://') || raw.startsWith('https://')) return raw;
    final cleanBase = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    return '$cleanBase${raw.startsWith('/') ? '' : '/'}$raw';
  }

  factory SightingRecord.fromJson(Map<String, dynamic> json) => SightingRecord(
        id: json['id'] as String,
        speciesCode: json['species_code'] as String,
        commonName: json['common_name'] as String,
        scientificName: json['scientific_name'] as String? ?? '',
        source: json['source'] as String? ?? 'manual',
        verificationStatus:
            json['verification_status'] as String? ?? 'community_unverified',
        observedAt: json['observed_at'] as String? ?? '',
        locationLabel: json['location_label'] as String? ?? 'Unknown area',
        isSensitive: json['is_sensitive'] as bool? ?? false,
        locationSuppressed: json['location_suppressed'] as bool? ?? false,
        isDelayed: json['is_delayed'] as bool? ?? false,
        confidence: (json['confidence'] as num?)?.toDouble(),
        approxLatitude: (json['approx_latitude'] as num?)?.toDouble(),
        approxLongitude: (json['approx_longitude'] as num?)?.toDouble(),
        habitatTag: json['habitat_tag'] as String?,
        notes: json['notes'] as String?,
        imageUrl: json['image_url'] as String?,
      );
}

class BadgeRecord {
  const BadgeRecord({
    required this.code,
    required this.title,
    required this.description,
    required this.iconKey,
    required this.category,
    required this.threshold,
    required this.currentValue,
    required this.earned,
    this.awardedAt,
  });

  final String code;
  final String title;
  final String description;
  final String iconKey;
  final String category;
  final int threshold;
  final int currentValue;
  final bool earned;
  final String? awardedAt;

  factory BadgeRecord.fromJson(Map<String, dynamic> json) => BadgeRecord(
        code: json['code'] as String,
        title: json['title'] as String,
        description: json['description'] as String,
        iconKey: json['icon_key'] as String? ?? 'feather',
        category: json['category'] as String? ?? 'collection',
        threshold: (json['threshold'] as num).toInt(),
        currentValue: (json['current_value'] as num).toInt(),
        earned: json['earned'] as bool? ?? false,
        awardedAt: json['awarded_at'] as String?,
      );
}

class ProfileSummary {
  const ProfileSummary({
    required this.user,
    required this.birddexDiscovered,
    required this.birddexTotal,
    required this.sightingsSubmitted,
    required this.hearSessionsCount,
    required this.badgesEarned,
    required this.badgesTotal,
    required this.badges,
    required this.recentSightings,
  });

  final UserProfile user;
  final int birddexDiscovered;
  final int birddexTotal;
  final int sightingsSubmitted;
  final int hearSessionsCount;
  final int badgesEarned;
  final int badgesTotal;
  final List<BadgeRecord> badges;
  final List<SightingRecord> recentSightings;

  factory ProfileSummary.fromJson(Map<String, dynamic> json) => ProfileSummary(
        user: UserProfile.fromJson(json['user'] as Map<String, dynamic>),
        birddexDiscovered: (json['birddex_discovered'] as num).toInt(),
        birddexTotal: (json['birddex_total'] as num).toInt(),
        sightingsSubmitted: (json['sightings_submitted'] as num).toInt(),
        hearSessionsCount: (json['hear_sessions_count'] as num).toInt(),
        badgesEarned: (json['badges_earned'] as num).toInt(),
        badgesTotal: (json['badges_total'] as num).toInt(),
        badges: ((json['badges'] ?? []) as List<dynamic>)
            .whereType<Map<String, dynamic>>()
            .map(BadgeRecord.fromJson)
            .toList(),
        recentSightings: ((json['recent_sightings'] ?? []) as List<dynamic>)
            .whereType<Map<String, dynamic>>()
            .map(SightingRecord.fromJson)
            .toList(),
      );
}
