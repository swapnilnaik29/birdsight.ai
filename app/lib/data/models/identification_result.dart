import 'package:flutter/foundation.dart';

import 'bird_species.dart';

enum IdentificationSource { visual, audio }

@immutable
class AlternativeSpeciesMatch {
  const AlternativeSpeciesMatch({
    required this.species,
    required this.confidence,
  });

  final BirdSpecies species;
  final double confidence;
}

@immutable
class IdentificationResult {
  const IdentificationResult({
    required this.id,
    required this.species,
    required this.confidence,
    required this.isSimulated,
    required this.statusLabel,
    required this.alternatives,
    required this.analyzedAt,
    required this.sourceType,
    this.callMatchInfo,
    this.capturedImagePath,
  });

  final String id;
  final BirdSpecies species;
  final double confidence;
  final bool isSimulated;
  final String statusLabel;
  final List<AlternativeSpeciesMatch> alternatives;
  final DateTime analyzedAt;
  final IdentificationSource sourceType;
  final String? callMatchInfo;
  final String? capturedImagePath;

  int get confidencePercent => (confidence * 100).round();
}
