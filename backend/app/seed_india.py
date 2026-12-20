"""Idempotent pan-India seed data covering all 25 supported bird species.

Uses real-world Indian birding habitats across north, south, east, west, and
central India. Sensitive species are inserted with generalized region-level
metadata only (no exact nest/roost coordinates exposed publicly).
"""

from __future__ import annotations

import sqlite3
import uuid
from datetime import datetime, timedelta, timezone

from app.privacy import round_coordinate
from app.security import hash_password
from app.species_catalog import get_species_map

SEED_USER_EMAIL = "india-seed@birdsight.local"

# (species_code, location_label, habitat_tag, latitude, longitude, source, confidence, hours_ago)
INDIA_HABITAT_SIGHTINGS: tuple[tuple[str, str, str, float, float, str, float, int], ...] = (
    # Demoiselle Crane
    ("demoiselle_crane", "Khichan Wetlands, Rajasthan", "Wetland", 27.1360, 72.4260, "image_ai", 0.98, 2),
    ("demoiselle_crane", "Bhigwan — Ujani Backwaters, Maharashtra", "Wetland", 18.2905, 74.7632, "image_ai", 0.97, 5),
    ("demoiselle_crane", "Little Rann of Kutch, Gujarat", "Saltpan", 23.2250, 71.3800, "image_ai", 0.96, 12),
    # Northern Shoveler
    ("northern_shoveler", "Keoladeo National Park, Bharatpur", "Wetland", 27.1590, 77.5220, "image_ai", 0.97, 3),
    ("northern_shoveler", "Nalsarovar Bird Sanctuary, Gujarat", "Lake", 22.7850, 72.0350, "image_ai", 0.96, 8),
    ("northern_shoveler", "Bhigwan — Kumbhargaon Marsh, Maharashtra", "Wetland", 18.2981, 74.7564, "image_ai", 0.95, 14),
    # Ruddy Shelduck
    ("ruddy_shelduck", "Pong Dam Lake, Himachal Pradesh", "Reservoir", 32.0400, 76.0200, "image_ai", 0.98, 4),
    ("ruddy_shelduck", "Bhigwan — Diksal Backwaters, Maharashtra", "Wetland", 18.3040, 74.7705, "image_ai", 0.97, 7),
    ("ruddy_shelduck", "Chilika Lake, Odisha", "Lagoon", 19.7200, 85.3200, "image_ai", 0.96, 18),
    # Mallard
    ("mallard_duck", "Wular Lake, Jammu & Kashmir", "Lake", 34.3600, 74.5600, "image_ai", 0.97, 6),
    ("mallard_duck", "Sultanpur National Park, Haryana", "Wetland", 28.4630, 76.8900, "image_ai", 0.95, 11),
    ("mallard_duck", "Khadakwasla Lake, Pune", "Lake", 18.4412, 73.7624, "image_ai", 0.94, 15),
    # Common Teal
    ("teal_duck", "Harike Wetland, Punjab", "Wetland", 31.1400, 74.9800, "audio_ai", 0.86, 5),
    ("teal_duck", "Khadakwasla Backwaters, Pune", "Lake", 18.4320, 73.7488, "audio_ai", 0.82, 9),
    ("teal_duck", "Kolleru Lake, Andhra Pradesh", "Lake", 16.6200, 81.2000, "image_ai", 0.95, 20),
    # Glossy Ibis
    ("glossy_ibis", "Kavadi Pat — Mula-Mutha River, Pune", "Riverine", 18.5015, 73.9942, "image_ai", 0.97, 2),
    ("glossy_ibis", "Pulicat Lake, Andhra Pradesh / Tamil Nadu", "Lagoon", 13.5600, 80.1900, "image_ai", 0.96, 10),
    ("glossy_ibis", "Nalsarovar Bird Sanctuary, Gujarat", "Wetland", 22.8100, 72.0700, "image_ai", 0.95, 19),
    # Asian Openbill
    ("asian_openbill_stork", "Vedanthangal Bird Sanctuary, Tamil Nadu", "Wetland", 12.5450, 79.8560, "image_ai", 0.98, 4),
    ("asian_openbill_stork", "Bhigwan Reed Margin, Maharashtra", "Wetland", 18.2862, 74.7510, "image_ai", 0.96, 13),
    ("asian_openbill_stork", "Keoladeo National Park, Rajasthan", "Wetland", 27.1690, 77.5150, "image_ai", 0.97, 17),
    # Lesser Adjutant (image-only)
    ("lesser_adjutant", "Kaziranga National Park, Assam", "Marsh", 26.6600, 93.3600, "image_ai", 0.96, 7),
    ("lesser_adjutant", "Sundarbans Reserve, West Bengal", "Mangrove", 21.9500, 88.8800, "image_ai", 0.95, 16),
    # Dalmatian Pelican
    ("dalmatian_pelican", "Ujani Reservoir, Maharashtra", "Reservoir", 18.2788, 74.7820, "image_ai", 0.96, 8),
    ("dalmatian_pelican", "Rann of Kutch Wetlands, Gujarat", "Lagoon", 23.1800, 70.1200, "image_ai", 0.97, 14),
    ("dalmatian_pelican", "Uppalapadu Sanctuary, Andhra Pradesh", "Lake", 16.2500, 80.5000, "image_ai", 0.95, 22),
    # Spoon-billed Sandpiper (sensitive — location suppressed in public API)
    ("spoon_biled_sandpiper", "Eastern Coast — Odisha / Bengal Estuaries", "Coastal", 19.7200, 85.4500, "image_ai", 0.95, 11),
    # Bar-tailed Godwit
    ("bar_tailed_godwit", "Marine National Park, Jamnagar, Gujarat", "Mudflat", 22.4600, 69.9800, "image_ai", 0.96, 6),
    ("bar_tailed_godwit", "Ujani Mudflats, Maharashtra", "Wetland", 18.2715, 74.7760, "image_ai", 0.94, 15),
    ("bar_tailed_godwit", "Chilika Lake Flats, Odisha", "Mudflat", 19.6800, 85.2700, "image_ai", 0.95, 21),
    # Grey Plover
    ("grey_plover", "Point Calimere, Tamil Nadu", "Coastal", 10.2900, 79.8500, "image_ai", 0.95, 5),
    ("grey_plover", "Kavadi Pat Gravel Bar, Pune", "Riverine", 18.5048, 73.9895, "image_ai", 0.93, 12),
    ("grey_plover", "Gulf of Khambhat, Gujarat", "Mudflat", 21.6500, 72.3000, "image_ai", 0.94, 19),
    # Dunlin
    ("dunlin", "Khijadia Bird Sanctuary, Gujarat", "Coastal", 22.5200, 70.1400, "image_ai", 0.94, 4),
    ("dunlin", "Kavadi Pat Shallow Silt, Pune", "Riverine", 18.5002, 73.9912, "image_ai", 0.92, 10),
    ("dunlin", "Chilika Lagoon, Odisha", "Lagoon", 19.7600, 85.3900, "image_ai", 0.95, 18),
    # Black-necked Grebe
    ("black_necked_grebe", "Kavadi Pat Backwaters, Pune", "Riverine", 18.4980, 73.9990, "image_ai", 0.95, 6),
    ("black_necked_grebe", "Okhla Bird Sanctuary, Noida / Delhi", "Wetland", 28.5670, 77.3100, "image_ai", 0.94, 13),
    ("black_necked_grebe", "Thol Lake, Gujarat", "Lake", 23.1400, 72.4000, "image_ai", 0.93, 22),
    # Squacco Heron
    ("squacco_heron", "Kavadi Pat Reeds, Pune", "Riverine", 18.5030, 73.9968, "image_ai", 0.95, 9),
    ("squacco_heron", "Nawabganj Bird Sanctuary, Uttar Pradesh", "Wetland", 26.6200, 80.6600, "image_ai", 0.94, 16),
    # Chinese Pond Heron
    ("chinese_pond_heron", "Manas / Kaziranga Floodplains, Assam", "Marsh", 26.7200, 91.0200, "image_ai", 0.95, 5),
    ("chinese_pond_heron", "Loktak Lake, Manipur", "Lake", 24.5300, 93.8100, "image_ai", 0.94, 11),
    ("chinese_pond_heron", "Kavadi Pat South Bank, Pune", "Riverine", 18.4962, 73.9935, "image_ai", 0.93, 20),
    # White-breasted Waterhen
    ("white_breasted_waterhen", "Pashan Lake Trail, Pune", "Lake", 18.5335, 73.7862, "audio_ai", 0.89, 2),
    ("white_breasted_waterhen", "Kumarakom Bird Sanctuary, Kerala", "Backwater", 9.6260, 76.4280, "audio_ai", 0.87, 8),
    ("white_breasted_waterhen", "Santragachi Jheel, Kolkata", "Wetland", 22.5800, 88.2800, "image_ai", 0.96, 17),
    # Himalayan Bluetail
    ("himalayan_bluetail", "Jim Corbett Foothills, Uttarakhand", "Forest", 29.5300, 78.7700, "image_ai", 0.96, 4),
    ("himalayan_bluetail", "Sinhagad Foothills, Pune", "Hill Scrub", 18.3950, 73.7580, "image_ai", 0.94, 12),
    ("himalayan_bluetail", "Namdapha Forest Edge, Arunachal Pradesh", "Forest", 27.4900, 96.3900, "image_ai", 0.95, 21),
    # Forest Wagtail
    ("forest_wagtail", "Empress Garden / Koregaon Trees, Pune", "Woodland", 18.5180, 73.8730, "audio_ai", 0.83, 5),
    ("forest_wagtail", "Thattekad Bird Sanctuary, Kerala", "Forest", 10.1300, 76.6900, "image_ai", 0.96, 10),
    ("forest_wagtail", "Ranganathittu / Mysuru Groves, Karnataka", "Woodland", 12.4240, 76.6560, "audio_ai", 0.84, 18),
    # Barn Swallow
    ("barn_swallow", "Pashan Lake Overwater, Pune", "Lake", 18.5349, 73.7848, "image_ai", 0.97, 3),
    ("barn_swallow", "Hussain Sagar, Hyderabad", "Lake", 17.4239, 78.4738, "image_ai", 0.96, 9),
    ("barn_swallow", "Bhojtal Lake, Bhopal", "Lake", 23.2500, 77.3400, "image_ai", 0.95, 16),
    # Eurasian Hoopoe
    ("hoopoes", "Vetal Tekdi Walking Path, Pune", "Woodland", 18.5275, 73.8172, "image_ai", 0.97, 2),
    ("hoopoes", "Lodhi Garden / Delhi Ridge, New Delhi", "Parkland", 28.5930, 77.2190, "audio_ai", 0.88, 7),
    ("hoopoes", "Lalbagh / Hebbal Park, Bengaluru", "Parkland", 12.9507, 77.5848, "image_ai", 0.96, 14),
    # Indian Roller
    ("indian_roller", "Pashan Lake — Open Scrub, Pune", "Scrubland", 18.5370, 73.7825, "image_ai", 0.98, 2),
    ("indian_roller", "ARAI Hills — Grassy Ridge, Pune", "Grassland", 18.5162, 73.8098, "image_ai", 0.97, 6),
    ("indian_roller", "Pench / Kanha Edge, Madhya Pradesh", "Savanna", 22.3300, 80.6100, "image_ai", 0.98, 13),
    ("indian_roller", "Bannerghatta Scrub, Karnataka", "Scrubland", 12.8000, 77.5770, "image_ai", 0.97, 19),
    # Green Bee-eater
    ("asian_green_bee_eater", "Vetal Tekdi Quarry Edge, Pune", "Hill Scrub", 18.5240, 73.8145, "image_ai", 0.98, 1),
    ("asian_green_bee_eater", "Gir Scrub Plains, Gujarat", "Scrubland", 21.1240, 70.8240, "image_ai", 0.97, 8),
    ("asian_green_bee_eater", "Madurai Open Farmland, Tamil Nadu", "Farmland", 9.9252, 78.1198, "image_ai", 0.96, 15),
    # Great Indian Bustard (sensitive — location suppressed in public API)
    ("indian_bustard", "Western Rajasthan Desert Grasslands", "Grassland", 26.8500, 70.7500, "image_ai", 0.96, 10),
    # Indian Vulture (sensitive — location suppressed in public API)
    ("indian_vulture", "Central & Peninsular Cliff Sanctuaries", "Cliffs", 24.4500, 76.1000, "image_ai", 0.97, 14),
)


def seed_india_sightings(conn: sqlite3.Connection, *, force_reset: bool = False) -> int:
    """Populate pan-India habitat sightings for all 25 species idempotently."""
    if force_reset:
        conn.execute("DELETE FROM sightings")
    else:
        existing_count = conn.execute(
            "SELECT COUNT(*) FROM sightings WHERE notes LIKE '%[india-habitat-seed]%'"
        ).fetchone()[0]
        if existing_count > 0:
            return 0

    now = datetime.now(timezone.utc)
    user_row = conn.execute(
        "SELECT id FROM users WHERE email = ?", (SEED_USER_EMAIL,)
    ).fetchone()
    if user_row is None:
        seed_user_id = str(uuid.uuid4())
        conn.execute(
            """
            INSERT INTO users (id, display_name, email, password_hash, created_at, updated_at)
            VALUES (?, ?, ?, ?, ?, ?)
            """,
            (
                seed_user_id,
                "India Habitat Archive",
                SEED_USER_EMAIL,
                hash_password(uuid.uuid4().hex + uuid.uuid4().hex),
                now.isoformat(),
                now.isoformat(),
            ),
        )
    else:
        seed_user_id = user_row["id"]

    species_map = get_species_map()
    inserted = 0
    for code, label, habitat, lat, lon, source, conf, hours_ago in INDIA_HABITAT_SIGHTINGS:
        rec = species_map.get(code)
        if rec is None:
            continue
        observed = (now - timedelta(hours=hours_ago)).isoformat()
        is_sensitive = rec.sensitive
        approx_lat = None if is_sensitive else round_coordinate(lat, 0.01)
        approx_lon = None if is_sensitive else round_coordinate(lon, 0.01)
        public_label = "Region protected (sensitive species)" if is_sensitive else label
        public_after = observed  # Seed entries remain visible immediately as habitat samples

        conn.execute(
            """
            INSERT INTO sightings (
                id, user_id, species_code, source, verification_status,
                confidence, observed_at, created_at,
                latitude, longitude, approx_latitude, approx_longitude,
                location_label, habitat_tag, notes, is_sensitive, public_after
            )
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            (
                str(uuid.uuid4()),
                seed_user_id,
                code,
                source,
                "ai_prediction",
                conf,
                observed,
                now.isoformat(),
                lat,
                lon,
                approx_lat,
                approx_lon,
                public_label,
                habitat,
                "Habitat reference sighting across India [india-habitat-seed]",
                1 if is_sensitive else 0,
                public_after,
            ),
        )
        inserted += 1
    return inserted
