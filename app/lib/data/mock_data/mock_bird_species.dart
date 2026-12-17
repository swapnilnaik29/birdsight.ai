import '../models/bird_species.dart';

/// Curated sample dataset of Indian migratory and resident bird species.
///
/// Used locally until the FastAPI species catalog endpoint is connected.
const List<BirdSpecies> mockBirdSpecies = [
  BirdSpecies(
    id: 'bar_headed_goose',
    pokedexNumber: 1,
    commonName: 'Bar-headed Goose',
    scientificName: 'Anser indicus',
    category: BirdCategory.migratory,
    isMigratory: true,
    isWetland: true,
    isSensitive: false,
    conservationStatus: ConservationStatus.leastConcern,
    description:
        'A pale grey high-altitude migratory goose famous for crossing the Himalayas each winter to reach Indian wetlands and riverbanks.',
    physicalCharacteristics:
        '71–76 cm length; pale silvery-grey plumage, white head with two distinctive dark brown bars across the nape, bright orange-yellow bill and legs.',
    habitat: 'Freshwater lakes, reservoirs, river sandbars, and agricultural wetlands.',
    diet: 'Grasses, sedges, aquatic vegetation, and winter crop shoots.',
    distribution:
        'Breeds in Central Asia; winters across northern and central India including Bharatpur, Pong Dam, and Bhigwan.',
    interestingFacts: [
      'Recorded flying at altitudes above 7,000 meters over the Himalayan peaks.',
      'Has specialized hemoglobin that binds oxygen more efficiently in thin air.',
      'Often grazes in tight, alert family flocks near water edges.',
    ],
    callDescription:
        'Deep, nasal honking "aang-aang" given frequently in flight and on arrival at roosts.',
    imageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/3/33/Anser_indicus_-Keoladeo_National_Park-8.jpg/800px-Anser_indicus_-Keoladeo_National_Park-8.jpg',
    relatedSpeciesIds: ['northern_pintail', 'demoiselle_crane', 'ruddy_shelduck'],
    isFeatured: true,
  ),
  BirdSpecies(
    id: 'painted_stork',
    pokedexNumber: 2,
    commonName: 'Painted Stork',
    scientificName: 'Mycteria leucocephala',
    category: BirdCategory.wetland,
    isMigratory: false,
    isWetland: true,
    isSensitive: true,
    conservationStatus: ConservationStatus.nearThreatened,
    description:
        'A striking large wading bird with rose-pink wing tertials, a yellow decurved bill, and a bright orange-yellow bare face.',
    physicalCharacteristics:
        '93–102 cm tall; white plumage with black-and-white barred chest band, pink tertial feathers, and long pinkish legs.',
    habitat: 'Shallow freshwater marshes, flooded fields, and coastal lagoons.',
    diet: 'Small fish, frogs, crustaceans, and large aquatic insects caught by tactile sweeping.',
    distribution:
        'Resident and locally nomadic across the Indian subcontinent; abundant at Keoladeo, Ranganathittu, and Vedanthangal.',
    interestingFacts: [
      'Forages by sweeping its partially open bill side-to-side in shallow water.',
      'Nests in large, noisy mixed-species heronries atop flooded trees.',
      'Nesting colonies are sensitive to human disturbance during breeding.',
    ],
    callDescription:
        'Mostly silent away from nests; produces low moans and bill-clattering at breeding colonies.',
    imageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/0/0a/Painted_Stork_%28Mycteria_leucocephala%29_at_Keoladeo_National_Park.jpg/800px-Painted_Stork_%28Mycteria_leucocephala%29_at_Keoladeo_National_Park.jpg',
    relatedSpeciesIds: ['sarus_crane', 'spot_billed_pelican', 'black_headed_ibis'],
    isFeatured: false,
  ),
  BirdSpecies(
    id: 'greater_flamingo',
    pokedexNumber: 3,
    commonName: 'Greater Flamingo',
    scientificName: 'Phoenicopterus roseus',
    category: BirdCategory.wetland,
    isMigratory: true,
    isWetland: true,
    isSensitive: false,
    conservationStatus: ConservationStatus.leastConcern,
    description:
        'The tallest and most widespread flamingo, gathering in shimmering pink congregations across shallow brackish lakes in winter.',
    physicalCharacteristics:
        '110–150 cm tall; pale pink-white body, vivid crimson-and-black underwings, long slender neck, and hooked pink bill with black tip.',
    habitat: 'Brackish lagoons, salt pans, mudflats, and large alkaline lakes.',
    diet: 'Brine shrimp, small mollusks, insect larvae, and blue-green algae filtered upside-down.',
    distribution:
        'Breeds in the Rann of Kutch; winters widely at Chilika Lake, Pulicat, Bhigwan, and Sewri mudflats.',
    interestingFacts: [
      'Filters food with its head upside-down using comb-like lamellae inside its bill.',
      'Stands on one leg to conserve body heat in cool wetland water.',
      'Flocks perform synchronized head-flagging courtship displays.',
    ],
    callDescription:
        'Loud, goose-like nasal honking "ka-haank" echoing across open mudflats.',
    imageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/b/b7/Greater_flamingo_%28Phoenicopterus_roseus%29_in_flight.jpg/800px-Greater_flamingo_%28Phoenicopterus_roseus%29_in_flight.jpg',
    relatedSpeciesIds: ['painted_stork', 'pied_avocet', 'spot_billed_pelican'],
    isFeatured: true,
  ),
  BirdSpecies(
    id: 'sarus_crane',
    pokedexNumber: 4,
    commonName: 'Sarus Crane',
    scientificName: 'Antigone antigone',
    category: BirdCategory.wetland,
    isMigratory: false,
    isWetland: true,
    isSensitive: true,
    conservationStatus: ConservationStatus.vulnerable,
    description:
        'The world’s tallest flying bird, revered in India for its lifelong pair bonds and graceful unison calls across open marshes.',
    physicalCharacteristics:
        '152–156 cm tall; silver-grey plumage, bare crimson-red head and upper neck, pale crown, and long reddish legs.',
    habitat: 'Natural marshes, flooded paddy fields, and shallow village wetlands.',
    diet: 'Tubers, aquatic plants, grains, frogs, insects, and small reptiles.',
    distribution:
        'Uttar Pradesh, Rajasthan, Gujarat, and parts of central India.',
    interestingFacts: [
      'Pairs mate for life and perform synchronized trumpeting duets.',
      'Builds large floating platform nests in shallow marsh vegetation.',
      'Exact nest locations are kept private to protect vulnerable chicks.',
    ],
    callDescription:
        'Far-carrying, resonant trumpeting duet audible over two kilometers away.',
    imageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/c/c8/Sarus_Crane_%28Antigone_antigone%29_at_Keoladeo.jpg/800px-Sarus_Crane_%28Antigone_antigone%29_at_Keoladeo.jpg',
    relatedSpeciesIds: ['demoiselle_crane', 'painted_stork', 'bar_headed_goose'],
  ),
  BirdSpecies(
    id: 'white_throated_kingfisher',
    pokedexNumber: 5,
    commonName: 'White-throated Kingfisher',
    scientificName: 'Halcyon smyrnensis',
    category: BirdCategory.resident,
    isMigratory: false,
    isWetland: false,
    isSensitive: false,
    conservationStatus: ConservationStatus.leastConcern,
    description:
        'A brilliant turquoise-and-chestnut kingfisher commonly seen perched on wires, reeds, and garden branches far from water as well as near wetlands.',
    physicalCharacteristics:
        '27–28 cm; electric turquoise-blue back and wings, rich chocolate-brown head and belly, crisp white throat, and heavy coral-red bill.',
    habitat: 'Wetlands, ponds, agricultural fields, parks, and open woodland.',
    diet: 'Large insects, frogs, lizards, crabs, and small fish.',
    distribution:
        'Widespread resident throughout India from plains to foothills.',
    interestingFacts: [
      'Unlike many kingfishers, it hunts terrestrial prey as often as fish.',
      'Flashes bold white wing patches during rapid, direct flight.',
      'Nests in excavated tunnels along earthen riverbanks.',
    ],
    callDescription:
        'Loud, rattling descending laugh "kil-il-il-il-il" often given from an exposed perch.',
    imageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/e/e5/White-throated_Kingfisher_%28Halcyon_smyrnensis%29_photograph_by_Shantanu_Kuveskar.jpg/800px-White-throated_Kingfisher_%28Halcyon_smyrnensis%29_photograph_by_Shantanu_Kuveskar.jpg',
    relatedSpeciesIds: ['common_kingfisher', 'pied_kingfisher', 'green_bee_eater'],
  ),
  BirdSpecies(
    id: 'northern_pintail',
    pokedexNumber: 6,
    commonName: 'Northern Pintail',
    scientificName: 'Anas acuta',
    category: BirdCategory.waterfowl,
    isMigratory: true,
    isWetland: true,
    isSensitive: false,
    conservationStatus: ConservationStatus.leastConcern,
    description:
        'An elegant, slender dabbling duck with a long pointed tail and graceful neck, arriving in large winter flocks across Indian lakes.',
    physicalCharacteristics:
        '51–66 cm; breeding male has chocolate-brown head, crisp white breast and neck stripe, grey body, and long pin-like tail feathers.',
    habitat: 'Shallow freshwater lakes, marshes, flooded grasslands, and estuaries.',
    diet: 'Aquatic seeds, pondweeds, grains, and small invertebrates.',
    distribution:
        'Widespread winter visitor across India including Sultanpur, Chilika, and Bharatpur.',
    interestingFacts: [
      'One of the earliest migratory ducks to arrive in Indian wetlands each autumn.',
      'Can travel over 3,000 km non-stop during seasonal migration.',
      'Its long slender neck lets it reach deeper submerged vegetation than shorter ducks.',
    ],
    callDescription:
        'Male gives a soft, fluted whistle "proop-proop"; female gives a descending quack.',
    imageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/8/87/Northern_Pintail_Male.jpg/800px-Northern_Pintail_Male.jpg',
    relatedSpeciesIds: ['bar_headed_goose', 'ruddy_shelduck', 'common_teal'],
  ),
  BirdSpecies(
    id: 'demoiselle_crane',
    pokedexNumber: 7,
    commonName: 'Demoiselle Crane',
    scientificName: 'Grus virgo',
    category: BirdCategory.migratory,
    isMigratory: true,
    isWetland: true,
    isSensitive: false,
    conservationStatus: ConservationStatus.leastConcern,
    description:
        'The smallest crane species, celebrated in western India for its sweeping white ear plumes and dramatic winter gatherings at Khichan.',
    physicalCharacteristics:
        '85–100 cm tall; slate-grey body, black neck and breast plumes, red eye, and delicate white tufts sweeping behind each eye.',
    habitat: 'Open grasslands, sandy riverbanks, fallow fields, and shallow lakes.',
    diet: 'Grains, seeds, shoots, insects, and small reptiles.',
    distribution:
        'Winters massively in Rajasthan (Khichan, Tal Chhapar) and Gujarat (Kutch, Saurashtra).',
    interestingFacts: [
      'Crosses the Himalayas in soaring V-formations every October.',
      'Known locally in Rajasthan as "Kurja", celebrated in folk songs.',
      'Performs energetic leaping dances even outside the breeding season.',
    ],
    callDescription:
        'High-pitched, musical bugling "krr-krr" slightly higher than the Common Crane.',
    imageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/7/7c/Demoiselle_crane_%28Anthropoides_virgo%29_at_Khichan.jpg/800px-Demoiselle_crane_%28Anthropoides_virgo%29_at_Khichan.jpg',
    relatedSpeciesIds: ['sarus_crane', 'bar_headed_goose', 'greater_flamingo'],
  ),
  BirdSpecies(
    id: 'common_kingfisher',
    pokedexNumber: 8,
    commonName: 'Common Kingfisher',
    scientificName: 'Alcedo atthis',
    category: BirdCategory.resident,
    isMigratory: false,
    isWetland: true,
    isSensitive: false,
    conservationStatus: ConservationStatus.leastConcern,
    description:
        'A jewel-like, compact kingfisher that darts like a blue arrow just above the water surface before plunging vertically for minnows.',
    physicalCharacteristics:
        '16 cm; brilliant cobalt-blue upperparts, warm rufous-orange underparts and ear patches, white neck patch, and dagger-like black bill.',
    habitat: 'Clear streams, reed-lined ponds, canals, and mangrove creeks.',
    diet: 'Small fish, tadpoles, and aquatic insect larvae.',
    distribution: 'Throughout India wherever clean, slow-moving water is found.',
    interestingFacts: [
      'Compensates for light refraction in water the instant it dives.',
      'Protects its eyes underwater with a translucent third eyelid.',
      'Can hover briefly above water before plunging.',
    ],
    callDescription:
        'Sharp, high-pitched whistling "chee-kee" usually heard as it zips past.',
    imageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/c/c8/Alcedo_atthis_-_01.jpg/800px-Alcedo_atthis_-_01.jpg',
    relatedSpeciesIds: ['white_throated_kingfisher', 'pied_kingfisher'],
  ),
  BirdSpecies(
    id: 'pied_avocet',
    pokedexNumber: 9,
    commonName: 'Pied Avocet',
    scientificName: 'Recurvirostra avosetta',
    category: BirdCategory.migratory,
    isMigratory: true,
    isWetland: true,
    isSensitive: false,
    conservationStatus: ConservationStatus.leastConcern,
    description:
        'An unmistakable black-and-white shorebird with a slender, gracefully upturned bill that sweeps through shallow lagoons.',
    physicalCharacteristics:
        '42–45 cm; crisp white plumage with bold black cap and wing bars, long slate-blue legs, and finely upturned black bill.',
    habitat: 'Mudflats, brackish lagoons, salt pans, and shallow estuaries.',
    diet: 'Aquatic insects, small crustaceans, and worms.',
    distribution:
        'Winter visitor to Gujarat, Maharashtra, Chilika, Pulicat, and inland wetlands.',
    interestingFacts: [
      'Webbed feet allow it to swim effortlessly when water deepens.',
      'Sweeps its upturned bill from side to side just below the water surface.',
      'Flocks often forage in synchronized lines.',
    ],
    callDescription:
        'Clear, melodic piping "kluit-kluit" heard over quiet mudflats.',
    imageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/d/d3/Recurvirostra_avosetta_-_01.jpg/800px-Recurvirostra_avosetta_-_01.jpg',
    relatedSpeciesIds: ['greater_flamingo', 'black_winged_stilt'],
  ),
  BirdSpecies(
    id: 'ruddy_shelduck',
    pokedexNumber: 10,
    commonName: 'Ruddy Shelduck',
    scientificName: 'Tadorna ferruginea',
    category: BirdCategory.waterfowl,
    isMigratory: true,
    isWetland: true,
    isSensitive: false,
    conservationStatus: ConservationStatus.leastConcern,
    description:
        'Known as the Brahminy Duck in India, this striking orange-chestnut duck winters in pairs along sandy riverbanks and highland lakes.',
    physicalCharacteristics:
        '61–67 cm; warm golden-orange body, paler buff head, black tail and flight feathers, and contrasting white wing coverts in flight.',
    habitat: 'Large rivers with sandbars, reservoirs, and open lakes.',
    diet: 'Grasses, shoots, grains, aquatic invertebrates, and small crustaceans.',
    distribution:
        'Widespread winter migrant across northern, central, and peninsular India.',
    interestingFacts: [
      'Almost always seen in devoted pairs rather than large dense rafts.',
      'Breeds in high-altitude Ladakh and Tibet before descending for winter.',
      'Celebrated in classical Indian poetry as the "Chakravaka".',
    ],
    callDescription:
        'Loud, resonant nasal honk "aang-oong" resembling a distant trumpet.',
    imageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/5/5f/Tadorna_ferruginea_-_01.jpg/800px-Tadorna_ferruginea_-_01.jpg',
    relatedSpeciesIds: ['bar_headed_goose', 'northern_pintail'],
  ),
  BirdSpecies(
    id: 'indian_roller',
    pokedexNumber: 11,
    commonName: 'Indian Roller',
    scientificName: 'Coracias benghalensis',
    category: BirdCategory.resident,
    isMigratory: false,
    isWetland: false,
    isSensitive: false,
    conservationStatus: ConservationStatus.leastConcern,
    description:
        'A stocky, vibrant bird of open countryside that reveals dazzling bands of azure and cobalt blue every time it takes flight.',
    physicalCharacteristics:
        '30–34 cm; lilac-brown breast, turquoise-blue crown and belly, and brilliant two-tone blue wings.',
    habitat: 'Open cultivation, grassland edges, roadside wires, and scrub.',
    diet: 'Beetles, grasshoppers, crickets, and small frogs.',
    distribution: 'Common resident across almost all of mainland India.',
    interestingFacts: [
      'Named for its acrobatic rolling and tumbling courtship flights.',
      'State bird of several Indian states including Karnataka and Odisha.',
      'Perches motionless scanning the ground before swooping on insects.',
    ],
    callDescription:
        'Harsh, metallic rasping "chack-chack" during territorial chases.',
    imageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/8/87/Indian_Roller_%28Coracias_benghalensis%29_at_Hodal_I_IMG_5524.jpg/800px-Indian_Roller_%28Coracias_benghalensis%29_at_Hodal_I_IMG_5524.jpg',
    relatedSpeciesIds: ['white_throated_kingfisher', 'green_bee_eater'],
  ),
  BirdSpecies(
    id: 'osprey',
    pokedexNumber: 12,
    commonName: 'Osprey',
    scientificName: 'Pandion haliaetus',
    category: BirdCategory.raptor,
    isMigratory: true,
    isWetland: true,
    isSensitive: false,
    conservationStatus: ConservationStatus.leastConcern,
    description:
        'A specialized fish-eating raptor that hovers over winter reservoirs before plunging feet-first into the water to seize prey.',
    physicalCharacteristics:
        '55–58 cm; dark brown upperparts, crisp white underparts, white head with bold dark eye-stripe, and long angled wings.',
    habitat: 'Large reservoirs, coastal lagoons, estuaries, and wide rivers.',
    diet: 'Almost exclusively live fish.',
    distribution:
        'Winter visitor across Indian reservoirs, Chilika Lake, Pulicat, and Kabini.',
    interestingFacts: [
      'Has a reversible outer toe to grip slippery fish securely.',
      'Always turns captured fish head-first in flight to reduce aerodynamic drag.',
      'Spiny pads (spicules) on its feet help hold onto wet scales.',
    ],
    callDescription:
        'Series of sharp, whistling "cheep-cheep-cheep" calls near perches.',
    imageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/4/45/Osprey_mg_9705.jpg/800px-Osprey_mg_9705.jpg',
    relatedSpeciesIds: ['greater_flamingo', 'spot_billed_pelican'],
  ),
  BirdSpecies(
    id: 'spot_billed_pelican',
    pokedexNumber: 13,
    commonName: 'Spot-billed Pelican',
    scientificName: 'Pelecanus philippensis',
    category: BirdCategory.wetland,
    isMigratory: false,
    isWetland: true,
    isSensitive: true,
    conservationStatus: ConservationStatus.nearThreatened,
    description:
        'A massive, gentle-looking waterbird with a spotted pink-orange bill pouch that works cooperatively in groups to herd fish.',
    physicalCharacteristics:
        '125–152 cm; grey-white plumage, crest on nape, pinkish-yellow bill lined with dark spots, and pale grey-pink pouch.',
    habitat: 'Large freshwater lakes, tanks, coastal lagoons, and flooded marshes.',
    diet: 'Medium to large fish.',
    distribution:
        'Peninsular India (Kokkare Bellur, Pulicat, Vedanthangal) and Assam.',
    interestingFacts: [
      'Swims in semi-circles to drive fish into shallow water together.',
      'Protected by villagers in Karnataka’s Kokkare Bellur for generations.',
      'Sensitive to disturbance at traditional tree-nesting colonies.',
    ],
    callDescription: 'Low grunts and bill snaps at roosting and nesting trees.',
    imageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/7/75/Spot-billed_pelican_%28Pelecanus_philippensis%29_at_Uppalapadu.jpg/800px-Spot-billed_pelican_%28Pelecanus_philippensis%29_at_Uppalapadu.jpg',
    relatedSpeciesIds: ['painted_stork', 'greater_flamingo'],
  ),
  BirdSpecies(
    id: 'green_bee_eater',
    pokedexNumber: 14,
    commonName: 'Asian Green Bee-eater',
    scientificName: 'Merops orientalis',
    category: BirdCategory.songbird,
    isMigratory: false,
    isWetland: false,
    isSensitive: false,
    conservationStatus: ConservationStatus.leastConcern,
    description:
        'A slender emerald-green aerialist that sallies from twigs to catch dragonflies and bees in mid-air before returning to the same perch.',
    physicalCharacteristics:
        '16–18 cm; bright grass-green plumage, golden-rufous crown, turquoise cheeks, thin black eye-mask, and elongated central tail feathers.',
    habitat: 'Open scrub, wetland edges, farmland, and sandy riverbanks.',
    diet: 'Bees, wasps, dragonflies, and flying beetles.',
    distribution: 'Abundant resident throughout India except high mountains.',
    interestingFacts: [
      'Rubs stinging insects against its perch to remove the venom sac before eating.',
      'Roosts side-by-side in tightly packed rows on thin branches at dusk.',
      'Nests in horizontal burrows dug into sandy banks.',
    ],
    callDescription:
        'Pleasant, liquid trilling "tree-tree-tree" heard continuously in flight.',
    imageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/9/93/Little_Green_Bee-eater_%28Merops_orientalis%29_in_Hyderabad%2C_AP_W_IMG_7225.jpg/800px-Little_Green_Bee-eater_%28Merops_orientalis%29_in_Hyderabad%2C_AP_W_IMG_7225.jpg',
    relatedSpeciesIds: ['white_throated_kingfisher', 'indian_roller'],
  ),
];
