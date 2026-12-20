# birdsight.ai

**Discover. Listen. Explore.**

birdsight.ai is a locally runnable AI-powered winter birdwatching companion focused on India. It combines visual bird identification, multi-candidate bird-call listening (**Hear Mode**), a personal 25-species field guide (**Birddex**), field badges, and privacy-safe community sightings across a Flutter mobile app, FastAPI backend, and the existing `ml/` inference package.

---

## Feature Overview & User Flows

1. **Authentication (Local SQLite)**
   - Sign up, log in, log out, and persistent session restore.
   - Passwords are salted and hashed with stdlib `scrypt` (`hashlib.scrypt`); password hashes are never returned by any endpoint.
2. **Home Dashboard**
   - Personalized greeting, quick actions for **Identify (Camera)**, **Hear Mode**, and **Explore**.
   - Animated Birddex discovery progress (`discovered / 25`), **Winter Field Picks**, **Birds Near You** (auto-refreshes when new sightings are shared), and **Recent Discoveries** with real bird photos.
3. **Visual Bird Identification (In-App Camera + Gallery)**
   - Opens a built-in in-app camera (flash toggle, camera switch) and automatically saves captured photos to your device Gallery (`birdsight.ai` album).
   - Displays only supported **Birddex** matches with the species photo, confidence badge, Birddex info, **Save to Birddex**, and **Share Sighting** actions (no raw model names or ranked alternatives in the UI).
4. **Hear Mode (Multi-Bird Call Predictions)**
   - Records audio via the microphone (requested only when starting Hear Mode) with a subtle waveform animation respecting reduced-motion settings.
   - Shows each detected Birddex species in its own bounded card with real thumbnail photo, match score, time window (when available), **Save to Birddex**, and **Share Sighting** actions.
5. **Birddex (25-Species Field Guide)**
   - Searchable, filterable, responsive grid containing all **25 species** from `ml/configs/species.yaml` with real thumbnails served from `backend/assets/species/`.
   - **Photo/Audio-only discovery**: species unlock only when identified from a real photo or call (no manual "Mark as Discovered" button).
   - Wikipedia-style species pages with **About this bird**, **Habitat & where to look**, **Origin**, **Migration**, sensitivity protection notices, and quick Identify/Listen buttons.
6. **Explore & Community Sightings (Pan-India Map)**
   - Interactive map defaulting to **Topology** (`Esri World Topo`) with a **Satellite** toggle (`Esri World Imagery`), nearby-first centering, full pinch-to-zoom across India, and a list-only offline fallback.
   - Real bird thumbnails inside map markers; tapping any marker opens a popup with thumbnail, location details, distance from you, **Birddex** info, and **Go There** (opens Google Maps).
   - Pre-seeded with **68 habitat reference sightings covering all 25 species** across India (with sensitive species locations protected).
   - **Strict sighting rules**: sightings must originate from a photo or audio ID, **approximate GPS is required**, and the area name is optional.
7. **Profile & Field Badges**
   - Personal stats, earned and in-progress badges evaluated from `backend/app/badges.py`, local server URL configuration, and logout.

---

## Repository Structure

```text
birdsight.ai/
├── app/                         # Flutter mobile application (Dart, Riverpod)
│   ├── lib/
│   │   ├── core/theme/          # Single source of truth tokens (UI Design Philosophy v1.1)
│   │   ├── core/widgets/        # StatusPill, SpeciesVisualTile, ShareSightingSheet
│   │   ├── models/              # Typed Dart models
│   │   ├── services/            # Configurable LAN HTTP API client
│   │   ├── state/               # Riverpod providers
│   │   └── screens/             # Auth, Home, Identify, InAppCamera, Hear Mode, Birddex, Detail, Explore, Profile
│   └── test/                    # Flutter widget & parsing tests
├── backend/                     # FastAPI local LAN server + SQLite
│   ├── assets/species/          # 25 real bird thumbnails + credits.csv
│   ├── app/
│   │   ├── config.py            # Env-backed configuration (.env.example provided)
│   │   ├── database.py          # SQLite schema initialization & idempotent seeding
│   │   ├── security.py          # scrypt password hashing + JWT tokens
│   │   ├── species_catalog.py   # 25 species from ml/configs/species.yaml + field notes/origin/migration
│   │   ├── seed_india.py        # Pan-India habitat sightings for all 25 species
│   │   ├── badges.py            # Badge rules & deduplicated awarding
│   │   ├── privacy.py           # Coordinate rounding & sensitive-species suppression/delay
│   │   ├── ml_service.py        # Clean wrapper around birdsight_ml.service
│   │   └── routers/             # auth, species, birddex, identify, sightings, profile
│   ├── tests/                   # pytest suite
│   └── .env.example
└── ml/                          # ML package, configs, and trained image head
    ├── configs/species.yaml
    ├── configs/audio_species_map.yaml
    ├── configs/config.yaml
    ├── models/image_head.joblib # Trained 25-class LogisticRegression head
    ├── src/birdsight_ml/        # BioCLIP 2 image & BirdNET 3.0 audio predictors
    ├── reports/                 # Evaluation metrics & plots
    └── tests/                   # ML unit tests
```

---

## Exact 25 Supported Bird Species (`ml/configs/species.yaml`)

| # | `species_code` | Common Name | Scientific Name | Call ID | Sensitive |
|---:|---|---|---|---|---|
| 1 | `demoiselle_crane` | Demoiselle Crane | *Grus virgo* | Yes | No |
| 2 | `northern_shoveler` | Northern Shoveler | *Spatula clypeata* | Yes | No |
| 3 | `ruddy_shelduck` | Ruddy Shelduck | *Tadorna ferruginea* | Yes | No |
| 4 | `mallard_duck` | Mallard | *Anas platyrhynchos* | Yes | No |
| 5 | `teal_duck` | Common Teal | *Anas crecca* | Yes | No |
| 6 | `glossy_ibis` | Glossy Ibis | *Plegadis falcinellus* | Yes | No |
| 7 | `asian_openbill_stork` | Asian Openbill | *Anastomus oscitans* | Yes | No |
| 8 | `lesser_adjutant` | Lesser Adjutant | *Leptoptilos javanicus* | No (photo-only) | No |
| 9 | `dalmatian_pelican` | Dalmatian Pelican | *Pelecanus crispus* | Yes | No |
| 10 | `spoon_biled_sandpiper` | Spoon-billed Sandpiper | *Calidris pygmaea* | Yes | **Yes** |
| 11 | `bar_tailed_godwit` | Bar-tailed Godwit | *Limosa lapponica* | Yes | No |
| 12 | `grey_plover` | Grey Plover | *Pluvialis squatarola* | Yes | No |
| 13 | `dunlin` | Dunlin | *Calidris alpina* | Yes | No |
| 14 | `black_necked_grebe` | Black-necked Grebe | *Podiceps nigricollis* | Yes | No |
| 15 | `squacco_heron` | Squacco Heron | *Ardeola ralloides* | Yes | No |
| 16 | `chinese_pond_heron` | Chinese Pond Heron | *Ardeola bacchus* | Yes | No |
| 17 | `white_breasted_waterhen` | White-breasted Waterhen | *Amaurornis phoenicurus* | Yes | No |
| 18 | `himalayan_bluetail` | Himalayan Bluetail | *Tarsiger rufilatus* | Yes | No |
| 19 | `forest_wagtail` | Forest Wagtail | *Dendronanthus indicus* | Yes | No |
| 20 | `barn_swallow` | Barn Swallow | *Hirundo rustica* | Yes | No |
| 21 | `hoopoes` | Eurasian Hoopoe | *Upupa epops* | Yes | No |
| 22 | `indian_roller` | Indian Roller | *Coracias benghalensis* | Yes | No |
| 23 | `asian_green_bee_eater` | Green Bee-eater | *Merops orientalis* | Yes | No |
| 24 | `indian_bustard` | Great Indian Bustard | *Ardeotis nigriceps* | No (photo-only) | **Yes** |
| 25 | `indian_vulture` | Indian Vulture | *Gyps indicus* | Yes | **Yes** |

---

## ML Integration Status

- **Image pipeline (`bioclip-2 + logreg`)**: **Ready** (`ml/models/image_head.joblib`, `open_clip_torch`, `torch`, `scikit-learn 1.9.1` installed; 25/25 class parity verified).
- **Audio pipeline (`birdnet-3.0-onnx`)**: **Ready** (`birdnet 1.7.0`, `soundfile 0.14.0`, and `ml/configs/audio_species_map.yaml` ready; 23/25 species supported, 2 photo-only).
- Live readiness is reported at `GET /health`.
- Classification API endpoints filter responses so only species in the 25-species **Birddex** are returned to the app.

---

## Local LAN Setup

### Prerequisites
- Python **3.11+**
- Flutter **3.35+** (Dart **3.9+**)
- Phone and computer on the **same Wi-Fi/LAN**

### 1. Start the FastAPI Backend
```powershell
uvicorn app.main:app --host 0.0.0.0 --port 8000 --app-dir backend
```
Health check: `http://<LAN-IP>:8000/health`

### 2. Run the Flutter App on Your Phone
```powershell
cd app
flutter pub get
flutter run --dart-define=API_BASE_URL=http://<LAN-IP>:8000
```
You can change the backend URL anytime from the **Log In** screen or **Profile → Local Backend URL**.

---

## Running Tests

```powershell
# ML unit tests
$env:PYTHONPATH="ml/src"; python -m unittest discover -s ml/tests -v

# Backend API, database, privacy, badge & ML boundary tests
pytest backend/tests -v

# Flutter static analysis & widget tests
cd app
flutter analyze
flutter test
```

---

## Privacy & Responsible-Sighting Safeguards

- AI predictions are labeled as unverified and never auto-published publicly.
- Community sightings omit all spotter identity (`user_id`, `display_name`, `email`).
- Non-sensitive coordinates are rounded to `0.05°` (~5.5 km) before public display.
- Sightings of the 3 sensitive species (`spoon_biled_sandpiper`, `indian_bustard`, `indian_vulture`) suppress coordinates, generalize the label to *"Region protected (sensitive species)"*, and delay user-submitted entries by 24 hours.
- Badges reward mindful discovery, listening, and stewardship — never revealing sensitive nests or disturbing wildlife.

---

## Image Attribution

All 25 species thumbnail photos in `backend/assets/species/` were fetched from **iNaturalist** with source pages, attribution, and license details recorded in `backend/assets/species/credits.csv`.
