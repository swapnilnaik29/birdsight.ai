import '../models/bird_sighting.dart';

/// Popular Indian winter birdwatching sanctuaries and wetlands.
const List<BirdingHotspot> mockBirdingHotspots = [
  BirdingHotspot(
    id: 'keoladeo',
    name: 'Keoladeo National Park',
    state: 'Rajasthan',
    latitude: 27.1592,
    longitude: 77.5230,
    description:
        'UNESCO World Heritage wetland famed for winter waterfowl, storks, and cranes.',
    bestSeason: 'November – February',
    notableSpeciesIds: ['bar_headed_goose', 'painted_stork', 'sarus_crane'],
  ),
  BirdingHotspot(
    id: 'chilika',
    name: 'Chilika Lake (Nalabana)',
    state: 'Odisha',
    latitude: 19.6890,
    longitude: 85.3180,
    description:
        'Asia’s largest brackish water lagoon hosting over a million migratory waterbirds.',
    bestSeason: 'December – February',
    notableSpeciesIds: ['greater_flamingo', 'northern_pintail', 'osprey'],
  ),
  BirdingHotspot(
    id: 'bhigwan',
    name: 'Bhigwan Bird Sanctuary',
    state: 'Maharashtra',
    latitude: 18.2960,
    longitude: 74.7490,
    description:
        'Backwaters of Ujani Dam known for Greater Flamingos, Bar-headed Geese, and gulls.',
    bestSeason: 'December – March',
    notableSpeciesIds: ['greater_flamingo', 'bar_headed_goose', 'pied_avocet'],
  ),
  BirdingHotspot(
    id: 'sultanpur',
    name: 'Sultanpur National Park',
    state: 'Haryana',
    latitude: 28.4630,
    longitude: 76.8920,
    description:
        'Accessible northern wetland sanctuary rich in winter ducks, kingfishers, and raptors.',
    bestSeason: 'November – February',
    notableSpeciesIds: ['northern_pintail', 'ruddy_shelduck', 'common_kingfisher'],
  ),
  BirdingHotspot(
    id: 'pulicat',
    name: 'Pulicat Lake Sanctuary',
    state: 'Andhra Pradesh / Tamil Nadu',
    latitude: 13.5620,
    longitude: 80.1810,
    description:
        'Coastal lagoon supporting wintering flamingos, pelicans, and shorebirds.',
    bestSeason: 'November – February',
    notableSpeciesIds: ['greater_flamingo', 'spot_billed_pelican', 'pied_avocet'],
  ),
  BirdingHotspot(
    id: 'ranganathittu',
    name: 'Ranganathittu Bird Sanctuary',
    state: 'Karnataka',
    latitude: 12.4240,
    longitude: 76.6560,
    description:
        'Riverine islands along the Kaveri famous for Painted Storks and pelicans.',
    bestSeason: 'December – May',
    notableSpeciesIds: ['painted_stork', 'spot_billed_pelican', 'white_throated_kingfisher'],
  ),
];

/// Sample community sightings across Indian wetlands.
///
/// Coordinates are intentionally rounded/approximate to protect sensitive
/// species and respect observer privacy.
List<BirdSighting> buildInitialMockSightings() {
  final now = DateTime.now();
  return [
    BirdSighting(
      id: 'sighting_01',
      speciesId: 'bar_headed_goose',
      speciesCommonName: 'Bar-headed Goose',
      speciesScientificName: 'Anser indicus',
      imageUrl:
          'https://upload.wikimedia.org/wikipedia/commons/thumb/3/33/Anser_indicus_-Keoladeo_National_Park-8.jpg/800px-Anser_indicus_-Keoladeo_National_Park-8.jpg',
      approximateLatitude: 27.16,
      approximateLongitude: 77.52,
      locationName: 'Keoladeo Marsh Zone',
      regionName: 'Bharatpur, Rajasthan',
      sightedAt: now.subtract(const Duration(hours: 3)),
      verificationStatus: VerificationStatus.communityVerified,
      notes: 'Flock of ~35 individuals grazing along the shallow bund at dawn.',
      isSensitiveSpecies: false,
      observerLabel: 'Community Member',
    ),
    BirdSighting(
      id: 'sighting_02',
      speciesId: 'greater_flamingo',
      speciesCommonName: 'Greater Flamingo',
      speciesScientificName: 'Phoenicopterus roseus',
      imageUrl:
          'https://upload.wikimedia.org/wikipedia/commons/thumb/b/b7/Greater_flamingo_%28Phoenicopterus_roseus%29_in_flight.jpg/800px-Greater_flamingo_%28Phoenicopterus_roseus%29_in_flight.jpg',
      approximateLatitude: 18.30,
      approximateLongitude: 74.75,
      locationName: 'Bhigwan Backwaters',
      regionName: 'Pune District, Maharashtra',
      sightedAt: now.subtract(const Duration(hours: 8)),
      verificationStatus: VerificationStatus.communityVerified,
      notes: 'Large pink congregation feeding in calm morning backwaters.',
      isSensitiveSpecies: false,
      observerLabel: 'Wetland Volunteer',
    ),
    BirdSighting(
      id: 'sighting_03',
      speciesId: 'sarus_crane',
      speciesCommonName: 'Sarus Crane',
      speciesScientificName: 'Antigone antigone',
      imageUrl:
          'https://upload.wikimedia.org/wikipedia/commons/thumb/c/c8/Sarus_Crane_%28Antigone_antigone%29_at_Keoladeo.jpg/800px-Sarus_Crane_%28Antigone_antigone%29_at_Keoladeo.jpg',
      approximateLatitude: 27.15,
      approximateLongitude: 77.51,
      locationName: 'Bharatpur Region (Approximate)',
      regionName: 'Eastern Rajasthan',
      sightedAt: now.subtract(const Duration(days: 1, hours: 2)),
      verificationStatus: VerificationStatus.communityVerified,
      notes: 'Adult pair calling at sunrise. Exact coordinates masked for species safety.',
      isSensitiveSpecies: true,
      observerLabel: null,
    ),
    BirdSighting(
      id: 'sighting_04',
      speciesId: 'northern_pintail',
      speciesCommonName: 'Northern Pintail',
      speciesScientificName: 'Anas acuta',
      imageUrl:
          'https://upload.wikimedia.org/wikipedia/commons/thumb/8/87/Northern_Pintail_Male.jpg/800px-Northern_Pintail_Male.jpg',
      approximateLatitude: 28.46,
      approximateLongitude: 76.89,
      locationName: 'Sultanpur Main Jheel',
      regionName: 'Gurugram, Haryana',
      sightedAt: now.subtract(const Duration(days: 1, hours: 10)),
      verificationStatus: VerificationStatus.communityVerified,
      notes: 'Mixed raft with Garganey and Gadwall near the central island.',
      isSensitiveSpecies: false,
      observerLabel: 'Community Member',
    ),
    BirdSighting(
      id: 'sighting_05',
      speciesId: 'osprey',
      speciesCommonName: 'Osprey',
      speciesScientificName: 'Pandion haliaetus',
      imageUrl:
          'https://upload.wikimedia.org/wikipedia/commons/thumb/4/45/Osprey_mg_9705.jpg/800px-Osprey_mg_9705.jpg',
      approximateLatitude: 19.69,
      approximateLongitude: 85.32,
      locationName: 'Nalabana Sector',
      regionName: 'Chilika Lake, Odisha',
      sightedAt: now.subtract(const Duration(days: 2)),
      verificationStatus: VerificationStatus.communityVerified,
      notes: 'Perched on channel marker after a successful dive.',
      isSensitiveSpecies: false,
      observerLabel: 'Lagoon Survey',
    ),
    BirdSighting(
      id: 'sighting_06',
      speciesId: 'painted_stork',
      speciesCommonName: 'Painted Stork',
      speciesScientificName: 'Mycteria leucocephala',
      imageUrl:
          'https://upload.wikimedia.org/wikipedia/commons/thumb/0/0a/Painted_Stork_%28Mycteria_leucocephala%29_at_Keoladeo_National_Park.jpg/800px-Painted_Stork_%28Mycteria_leucocephala%29_at_Keoladeo_National_Park.jpg',
      approximateLatitude: 12.42,
      approximateLongitude: 76.66,
      locationName: 'Ranganathittu Region (Approximate)',
      regionName: 'Mandya, Karnataka',
      sightedAt: now.subtract(const Duration(days: 2, hours: 6)),
      verificationStatus: VerificationStatus.communityVerified,
      notes: 'Foraging in shallow river channel; nesting island coordinates generalized.',
      isSensitiveSpecies: true,
      observerLabel: null,
    ),
    BirdSighting(
      id: 'sighting_07',
      speciesId: 'spot_billed_pelican',
      speciesCommonName: 'Spot-billed Pelican',
      speciesScientificName: 'Pelecanus philippensis',
      imageUrl:
          'https://upload.wikimedia.org/wikipedia/commons/thumb/7/75/Spot-billed_pelican_%28Pelecanus_philippensis%29_at_Uppalapadu.jpg/800px-Spot-billed_pelican_%28Pelecanus_philippensis%29_at_Uppalapadu.jpg',
      approximateLatitude: 13.56,
      approximateLongitude: 80.18,
      locationName: 'Pulicat Lagoon (Approximate)',
      regionName: 'Andhra Pradesh',
      sightedAt: now.subtract(const Duration(days: 3)),
      verificationStatus: VerificationStatus.pendingVerification,
      notes: 'Group of 12 gliding low over shallow brackish water.',
      isSensitiveSpecies: true,
      observerLabel: null,
    ),
    BirdSighting(
      id: 'sighting_08',
      speciesId: 'demoiselle_crane',
      speciesCommonName: 'Demoiselle Crane',
      speciesScientificName: 'Grus virgo',
      imageUrl:
          'https://upload.wikimedia.org/wikipedia/commons/thumb/7/7c/Demoiselle_crane_%28Anthropoides_virgo%29_at_Khichan.jpg/800px-Demoiselle_crane_%28Anthropoides_virgo%29_at_Khichan.jpg',
      approximateLatitude: 27.14,
      approximateLongitude: 72.42,
      locationName: 'Khichan Wetlands',
      regionName: 'Phalodi, Rajasthan',
      sightedAt: now.subtract(const Duration(days: 4)),
      verificationStatus: VerificationStatus.communityVerified,
      notes: 'Morning flock circling down to winter feeding grounds.',
      isSensitiveSpecies: false,
      observerLabel: 'Community Member',
    ),
  ];
}
