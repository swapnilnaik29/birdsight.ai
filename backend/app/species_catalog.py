"""Authoritative 25-species catalogue loaded directly from ml/configs/species.yaml."""

from __future__ import annotations

from dataclasses import dataclass
from functools import lru_cache
from pathlib import Path
from typing import Any

import yaml

from app.config import settings


_REPO_ROOT = Path(__file__).resolve().parents[2]
SPECIES_ASSETS_DIR = _REPO_ROOT / "backend" / "assets" / "species"
_ALLOWED_IMG_EXTS = (".jpg", ".jpeg", ".png", ".webp")


def find_species_image_path(species_code: str) -> Path | None:
    """Return the thumbnail file path for ``species_code`` if uploaded locally."""
    safe_code = Path(species_code).name.strip()
    if not safe_code or safe_code != species_code.strip():
        return None
    for ext in _ALLOWED_IMG_EXTS:
        candidate = SPECIES_ASSETS_DIR / f"{safe_code}{ext}"
        if candidate.is_file():
            return candidate
    return None


def get_species_image_url(species_code: str) -> str | None:
    """Return the relative backend URL if a thumbnail exists on disk."""
    return f"/api/v1/species/{species_code}/image" if find_species_image_path(species_code) else None


@dataclass(frozen=True)
class SpeciesRecord:
    model_index: int
    species_code: str
    common_name: str
    scientific_name: str
    sensitive: bool
    birds525_label: str | None
    audio_supported: bool
    birdnet_label: str | None
    description: str
    habitat: str
    origin: str
    migration: str
    content_status: str
    image_url: str | None = None

    def to_dict(self) -> dict[str, Any]:
        return {
            "model_index": self.model_index,
            "species_code": self.species_code,
            "common_name": self.common_name,
            "scientific_name": self.scientific_name,
            "sensitive": self.sensitive,
            "birds525_label": self.birds525_label,
            "audio_supported": self.audio_supported,
            "birdnet_label": self.birdnet_label,
            "description": self.description,
            "habitat": self.habitat,
            "origin": self.origin,
            "migration": self.migration,
            "content_status": self.content_status,
            "image_url": get_species_image_url(self.species_code),
        }


# Concise Wikipedia-style field notes: (description, habitat, origin, migration)
SPECIES_FIELD_NOTES: dict[str, tuple[str, str, str, str]] = {
    "demoiselle_crane": (
        "The smallest species of crane, admired for its slender slate-grey body, black neck, sweeping white ear tufts, and expressive red eye. Demoiselle cranes forage calmly in flocks for seeds, grain, and insects, and are famous for their high-altitude flights and loud trumpeting calls.",
        "Open shallow reservoirs, seasonal wetland margins, riverbeds, and neighboring agricultural plains.",
        "Breeds across Central Asia, Mongolia, and parts of Eastern Europe and Kazakhstan.",
        "Long-distance winter migrant. Arrives in India between October and November—forming famous flocks in Rajasthan, Gujarat, and Maharashtra—and departs north by March.",
    ),
    "northern_shoveler": (
        "A distinctive medium-sized dabbling duck instantly identified by its oversized, spatulate bill lined with comb-like lamellae for filter-feeding plankton. Breeding males display an iridescent dark green head, crisp white breast, and rich chestnut flanks.",
        "Nutrient-rich shallow freshwater lakes, marshes, flooded fields, and slow backwaters.",
        "Breeds across northern Eurasia and North America in temperate wetlands and grasslands.",
        "Winter migrant across India from October to March, gathering in large mixed waterfowl flocks on wetlands from Punjab to Tamil Nadu.",
    ),
    "ruddy_shelduck": (
        "A bold, goose-like orange-brown duck with a pale buff head, dark tail, and striking black-and-white wings visible in flight. Pairs are strongly bonded and often announce themselves with resonant, nasal honking calls from exposed mudbanks.",
        "Wide rivers, inland reservoirs, gravel bars, brackish lagoons, and open lake shores.",
        "Breeds in Central Asia, Tibet, Mongolia, and southeastern Europe around high-altitude lakes.",
        "Winter migrant to India from October to April; known locally as the Brahminy Duck and frequently seen in pairs or small flocks.",
    ),
    "mallard_duck": (
        "A large, sturdy dabbling duck and the wild ancestor of most domestic ducks. Males show a glossy bottle-green head, narrow white neck ring, yellow bill, and curled tail feathers, while females wear camouflaged mottled brown plumage.",
        "Freshwater lakes, slow rivers, reed-lined ponds, marshes, and sheltered reservoirs.",
        "Widespread breeder across temperate Europe, Asia, and North America; in India breeds in Kashmir and high Himalayan valleys.",
        "Partial migrant. Northern populations winter across northern, western, and central India between November and February.",
    ),
    "teal_duck": (
        "One of the smallest dabbling ducks, celebrated for its fast, twisting flight in tight flocks. Breeding males carry a rich chestnut head with a gleaming green eye patch bordered in cream, and give crisp, liquid whistling calls.",
        "Sheltered ponds, shallow marsh edges, flooded reeds, and quiet reservoir bays.",
        "Breeds across northern Europe and Asia in boreal marshes and tundra pools.",
        "Abundant winter migrant throughout India from October to March, often resting among dense shoreline vegetation by day.",
    ),
    "glossy_ibis": (
        "A slender dark wading bird with a long downward-curved bill that looks blackish at a distance but gleams metallic bronze, green, and violet in bright sun. It walks steadily in shallow water, probing mud for insects, leeches, and snails.",
        "Shallow marshes, flooded paddy fields, river silt banks, and open wetland edges.",
        "Found naturally across warm regions of Eurasia, Africa, Australia, and the Americas; breeds in scattered colonies in India.",
        "Resident and dispersive mover within India, with winter numbers boosted by visitors from Central and West Asia.",
    ),
    "asian_openbill_stork": (
        "A medium-sized greyish-white stork with black flight feathers and a remarkable gap between the upper and lower mandibles. This specialized bill helps it grip and extract slippery apple snails with precision.",
        "Inland lakes, paddy fields, river floodplains, marshes, and shallow coastal wetlands.",
        "Native to the Indian subcontinent and Southeast Asia, breeding in mixed waterbird colonies.",
        "Mostly resident with local seasonal movements tied to monsoon rainfall and wetland water levels.",
    ),
    "lesser_adjutant": (
        "A towering dark-backed stork with a white belly, bare yellowish head, and massive wedge-shaped bill. Unlike many storks it is usually solitary, stalking fish, frogs, and crustaceans in quiet marshes.",
        "Expansive freshwater marshes, flooded grasslands, mangroves, and undisturbed lake margins.",
        "Native to South and Southeast Asia, with key breeding strongholds in Assam, Bihar, West Bengal, and parts of central India.",
        "Largely resident, performing local post-breeding dispersal in search of receding seasonal pools.",
    ),
    "dalmatian_pelican": (
        "One of the largest flying birds in the world, mostly silvery-white with curly nape feathers, dark wing tips, and an expandable throat pouch. It glides effortlessly on broad wings and fishes cooperatively in open water.",
        "Large inland reservoirs, expansive shallow lakes, coastal lagoons, and wide estuaries.",
        "Breeds from southeastern Europe through Central Asia and Mongolia to western China.",
        "Winter migrant to India (mainly October to March), favoring big open waterbodies in Gujarat, Rajasthan, Andhra Pradesh, and Maharashtra.",
    ),
    "spoon_biled_sandpiper": (
        "A critically endangered, tiny shorebird instantly distinguished by its unique flattened, spoon-shaped bill tip used to sweep through shallow wet silt. Exact sighting locations are always protected to prevent disturbance.",
        "Coastal tidal mudflats, shallow lagoons, and sandy estuarine shores.",
        "Breeds exclusively on a narrow stretch of coastal tundra in northeastern Russia (Chukotka).",
        "Long-distance East Asian–Australasian Flyway migrant. Very rare winter visitor to India's eastern coasts such as Chilika Lake and the Sundarbans.",
    ),
    "bar_tailed_godwit": (
        "A tall, graceful migratory wader with long legs and a slightly upturned bicolored bill. It probes deeply into soft coastal and wetland mud for marine worms, crabs, and small mollusks.",
        "Tidal mudflats, coastal estuaries, saltpans, and occasionally large inland reservoir flats.",
        "Breeds on Arctic tundra across northern Scandinavia, Siberia, and western Alaska.",
        "One of the world's greatest long-distance migrants, arriving along India's coasts and large wetlands from September to April.",
    ),
    "grey_plover": (
        "A stocky, large-headed plover with a stout black bill and cool grey-and-white non-breeding plumage. It hunts with a characteristic run-stop-peck rhythm across wide open flats.",
        "Coastal mudflats, sandy beaches, saltpans, and gravelly inland riverbars.",
        "Breeds on remote Arctic tundra across northern Eurasia and North America.",
        "Winter migrant to Indian coasts and scattered inland wetlands between September and April.",
    ),
    "dunlin": (
        "A compact, lively sandpiper with a gently drooping black bill and pale winter upperparts. It often feeds in tight, nimble groups that flash white-and-grey in synchronized banking flights.",
        "Shallow silt banks, coastal mudflats, estuaries, and receding reservoir shores.",
        "Breeds across Arctic and sub-Arctic tundra of northern Europe, Siberia, and North America.",
        "Regular winter migrant to India (October to March), common along Gujarat and Odisha coasts and occasionally inland.",
    ),
    "black_necked_grebe": (
        "A small diving waterbird with crisp black-and-white winter plumage, puffed cheeks, a tiny upturned bill, and vivid ruby-red eyes. It dives smoothly underwater to catch aquatic insects and small fish.",
        "Calm open freshwater lakes, deep backwaters, and large reservoirs.",
        "Breeds across temperate Europe, Central Asia, parts of Africa, and western North America.",
        "Uncommon winter migrant to India (November to March), appearing mainly in northwestern, western, and central lakes.",
    ),
    "squacco_heron": (
        "A stocky small heron that looks warm buff-brown while hunched patiently among reeds, suddenly flashing dazzling white wings when flushed. Feeds stealthily on frogs, small fish, and aquatic insects.",
        "Dense reed beds, marsh margins, slow canals, and vegetation-fringed ponds.",
        "Native across southern Europe, Africa, and Southwest Asia.",
        "Mostly a passage and winter visitor to western and northwestern India, closely resembling the widespread Indian Pond Heron.",
    ),
    "chinese_pond_heron": (
        "A compact marsh heron showing streaked brown-and-cream non-breeding plumage that blends seamlessly with dried reeds, while displaying pure white wings in flight. Breeding adults turn striking chestnut, slate, and white.",
        "Paddy fields, shallow riverbanks, ponds, marshes, and flooded meadows.",
        "Native to East and Southeast Asia, extending into northeastern India.",
        "Resident in Northeast India with limited seasonal dispersal westward and southward in winter.",
    ),
    "white_breasted_waterhen": (
        "A beloved, bold marsh bird with dark slate upperparts, a clean white face and breast, rich chestnut undertail, and long greenish-yellow toes. Its rhythmic dawn and dusk calls are a classic sound of Indian wetlands.",
        "Reed-lined lakes, village ponds, wet thickets, canals, and leafy garden margins.",
        "Native resident across South and Southeast Asia, from Pakistan and India to Indonesia.",
        "Mostly resident year-round, making short local shifts when seasonal ponds dry out.",
    ),
    "himalayan_bluetail": (
        "A delicate thrush-like songbird recognized by its bright orange-buff flanks, pale throat, and blue-washed tail that it flicks softly from shaded low perches. Males wear deep cobalt-blue upperparts.",
        "Shrubby hill slopes, forest understories, wooded ravines, and cool foothill scrub.",
        "Breeds in high Himalayan and western Chinese montane forests.",
        "Altitudinal migrant. Descends from high mountain breeding grounds to lower foothills, plains, and peninsular hill ranges from November to March.",
    ),
    "forest_wagtail": (
        "A slender olive-brown woodland wagtail patterned with bold black-and-white wing bars and a distinctive double breast band. Unlike other wagtails that bob their tails up and down, it sways its tail from side to side.",
        "Shaded woodland floors, bamboo groves, coffee and spice estates, and mature leafy parks.",
        "Breeds across parts of Northeast India, China, Korea, and southeastern Siberia.",
        "Winter migrant traveling south through peninsular India (including Maharashtra, Karnataka, Kerala, and Tamil Nadu) from September to April.",
    ),
    "barn_swallow": (
        "A sleek, tireless aerial insectivore with glossy steel-blue upperparts, a rusty-red forehead and throat, and long forked tail streamers. It skims gracefully over open water and fields catching flying insects.",
        "Open skies over lakes, rivers, farmlands, meadows, and village rooftops.",
        "One of the world's most widespread breeders across Europe, Asia, North America, and the Himalayas.",
        "Massive winter migrant to India (September to April), forming lively evening roosts in reed beds across the country.",
    ),
    "hoopoes": (
        "An unmistakable cinnamon-pink ground forager with dramatic black-and-white barred wings, a long decurved bill, and a fan-shaped crest that snaps open on landing. Probes lawns and sandy paths for beetle larvae.",
        "Open parkland, gardens, scrubland, orchards, dry fields, and woodland edges.",
        "Native across Europe, Africa, and South, Central, and East Asia.",
        "Resident across much of India, augmented each winter by northern migratory populations arriving from Central Asia.",
    ),
    "indian_roller": (
        "A vivid blue perch-and-swoop hunter that reveals dazzling electric-turquoise wing bands in flight. Named for its dramatic aerobatic rolling display, it watches for beetles, grasshoppers, and small reptiles from exposed perches.",
        "Open scrubland, grassy ridges, dry farmland edges, groves, and roadside lines.",
        "Native to the Indian subcontinent, extending from Oman and Iran through India to Myanmar.",
        "Primarily resident, occasionally moving short distances locally in response to dry-season food availability.",
    ),
    "asian_green_bee_eater": (
        "A jewel-like emerald-green bird with a slim black eye stripe, warm copper-tinged crown, bright blue cheek, and needle-thin central tail feathers. Hawks bees, wasps, and dragonflies mid-air before returning to a favorite twig.",
        "Sunny open scrub, rocky hill slopes, farmland edges, riverbanks, and dry woodland.",
        "Native across sub-Saharan Africa, the Middle East, India, and Southeast Asia.",
        "Mostly resident across peninsular India, with northern populations drifting slightly south during the coldest months.",
    ),
    "indian_bustard": (
        "A critically endangered, towering grassland bird with a black crown, pale upright neck, warm brown wings, and long sturdy legs. It walks deliberately across open arid plains feeding on insects and seeds. Exact locations are always protected.",
        "Undisturbed arid grasslands, dry scrub savanna, and semi-desert plains.",
        "Endemic to the Indian subcontinent; today surviving largely in western Rajasthan and tiny pockets of Gujarat and Maharashtra.",
        "Resident with local seasonal movements around rainfall and breeding grasslands; strictly protected.",
    ),
    "indian_vulture": (
        "A critically endangered large soaring raptor with broad wings, a pale neck ruff, and a dark bare head. It plays a vital ecological role by riding high thermals to locate and clean carrion. Exact nesting locations are always protected.",
        "Steep cliffs, craggy hills, open countryside, and protected wildlife landscapes.",
        "Native to peninsular India and adjacent dry regions south of the Gangetic plain.",
        "Resident scavenger that ranges widely across open skies each day in search of food while nesting on familiar cliffs.",
    ),
}

_PENDING_DESC = "Field notes are being curated for this species."
_PENDING_HABITAT = "Habitat details are being curated for this species."
_PENDING_ORIGIN = "Origin notes are being curated."
_PENDING_MIGRATION = "Migration details are being curated."


@lru_cache(maxsize=4)
def load_species_catalog(
    species_yaml: Path | None = None,
    audio_map_yaml: Path | None = None,
) -> tuple[SpeciesRecord, ...]:
    """Load the exact species list in model order from ml/configs/species.yaml."""
    s_path = species_yaml or settings.species_yaml_path
    a_path = audio_map_yaml or settings.audio_map_yaml_path

    if not s_path.is_file():
        raise FileNotFoundError(f"ML species file not found: {s_path}")

    with s_path.open("r", encoding="utf-8") as fh:
        raw_species = yaml.safe_load(fh) or {}

    raw_audio_map: dict[str, str | None] = {}
    if a_path.is_file():
        with a_path.open("r", encoding="utf-8") as fh:
            raw_audio_map = yaml.safe_load(fh) or {}

    records: list[SpeciesRecord] = []
    for idx, entry in enumerate(raw_species.get("species", [])):
        code = str(entry["species_code"]).strip()
        birdnet_label = raw_audio_map.get(code)
        audio_supported = isinstance(birdnet_label, str) and bool(birdnet_label.strip())
        field_desc, field_habitat, field_origin, field_migration = SPECIES_FIELD_NOTES.get(
            code, (_PENDING_DESC, _PENDING_HABITAT, _PENDING_ORIGIN, _PENDING_MIGRATION)
        )
        records.append(
            SpeciesRecord(
                model_index=idx,
                species_code=code,
                common_name=str(entry["common_name"]).strip(),
                scientific_name=str(entry["scientific_name"]).strip(),
                sensitive=bool(entry.get("sensitive", False)),
                birds525_label=entry.get("birds525_label"),
                audio_supported=audio_supported,
                birdnet_label=birdnet_label if audio_supported else None,
                description=field_desc,
                habitat=field_habitat,
                origin=field_origin,
                migration=field_migration,
                content_status="field_guide_summary",
                image_url=None,
            )
        )

    if len(records) != 25:
        raise ValueError(f"Expected 25 supported species in {s_path}, found {len(records)}.")
    return tuple(records)


def get_species_map() -> dict[str, SpeciesRecord]:
    return {s.species_code: s for s in load_species_catalog()}


def get_species(species_code: str) -> SpeciesRecord | None:
    return get_species_map().get(species_code.strip())
