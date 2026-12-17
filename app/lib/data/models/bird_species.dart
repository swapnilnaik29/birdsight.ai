import 'package:flutter/foundation.dart';

enum BirdCategory {
  migratory('Migratory'),
  resident('Resident'),
  wetland('Wetland'),
  raptor('Raptor'),
  waterfowl('Waterfowl'),
  songbird('Songbird');

  const BirdCategory(this.label);
  final String label;
}

enum ConservationStatus {
  leastConcern('Least Concern', 'LC'),
  nearThreatened('Near Threatened', 'NT'),
  vulnerable('Vulnerable', 'VU'),
  endangered('Endangered', 'EN');

  const ConservationStatus(this.label, this.code);
  final String label;
  final String code;
}

@immutable
class BirdSpecies {
  const BirdSpecies({
    required this.id,
    required this.commonName,
    required this.scientificName,
    required this.category,
    required this.isMigratory,
    required this.isWetland,
    required this.isSensitive,
    required this.conservationStatus,
    required this.description,
    required this.physicalCharacteristics,
    required this.habitat,
    required this.diet,
    required this.distribution,
    required this.interestingFacts,
    required this.callDescription,
    required this.imageUrl,
    required this.relatedSpeciesIds,
    this.isFeatured = false,
    this.pokedexNumber = 1,
  });

  final String id;
  final String commonName;
  final String scientificName;
  final BirdCategory category;
  final bool isMigratory;
  final bool isWetland;
  final bool isSensitive;
  final ConservationStatus conservationStatus;
  final String description;
  final String physicalCharacteristics;
  final String habitat;
  final String diet;
  final String distribution;
  final List<String> interestingFacts;
  final String callDescription;
  final String imageUrl;
  final List<String> relatedSpeciesIds;
  final bool isFeatured;
  final int pokedexNumber;

  String get formattedNumber => '#${pokedexNumber.toString().padLeft(3, '0')}';
}
