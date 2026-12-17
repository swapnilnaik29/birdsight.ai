import 'package:flutter/foundation.dart';

enum DiscoveryMethod {
  visual('Visual ID'),
  audio('Hear Mode'),
  manual('Field Log');

  const DiscoveryMethod(this.label);
  final String label;
}

@immutable
class CollectedBird {
  const CollectedBird({
    required this.speciesId,
    required this.discoveredAt,
    required this.discoveryMethod,
    this.confidence,
    this.localPhotoPath,
    this.notes,
  });

  final String speciesId;
  final DateTime discoveredAt;
  final DiscoveryMethod discoveryMethod;
  final double? confidence;
  final String? localPhotoPath;
  final String? notes;

  Map<String, dynamic> toJson() => {
        'speciesId': speciesId,
        'discoveredAt': discoveredAt.toIso8601String(),
        'discoveryMethod': discoveryMethod.name,
        'confidence': confidence,
        'localPhotoPath': localPhotoPath,
        'notes': notes,
      };

  factory CollectedBird.fromJson(Map<String, dynamic> json) => CollectedBird(
        speciesId: json['speciesId'] as String,
        discoveredAt: DateTime.parse(json['discoveredAt'] as String),
        discoveryMethod: DiscoveryMethod.values.firstWhere(
          (e) => e.name == json['discoveryMethod'],
          orElse: () => DiscoveryMethod.manual,
        ),
        confidence: (json['confidence'] as num?)?.toDouble(),
        localPhotoPath: json['localPhotoPath'] as String?,
        notes: json['notes'] as String?,
      );
}
