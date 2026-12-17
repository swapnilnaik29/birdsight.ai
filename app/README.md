# birdsight.ai — Flutter Mobile Application

An AI-powered winter birdwatching companion for Indian wetlands and sanctuaries. Built with Flutter, Dart, Riverpod, and GoRouter, designed around a calm, cool, photography-first UI system (`birdsight_ai_ui_design_philosophy.pdf`).

## Features Implemented

- **Onboarding & Permissions**: 5-screen onboarding flow explaining Camera, Microphone, and Location permissions without requesting them prematurely on launch.
- **Home Discovery Dashboard**: `birdsight.ai` branding, quick actions (Identify, Hear Mode, Explore Map), Featured Bird of the Day, discovery progress, recently discovered birds, migratory highlights, and recent sightings.
- **Visual Bird Identification**: Camera capture, gallery upload, and sample field photos with guidance overlay, simulated analysis progress, confidence display, species field guide details, save-to-collection, report-incorrect feedback, and submit-sighting handoff.
- **Hear Mode (Audio Identification)**: Microphone permission handling, animated waveform, live listening duration timer, `record` integration with graceful fallback, simulated acoustic matching, call notes, and discovery saving.
- **Community Sighting Map**: Interactive `flutter_map` view across Indian sanctuaries, custom status/sensitivity markers, Map/List toggle, species/date/region filters, popular sanctuary hotspots, and responsible sighting detail sheets.
- **Submit a Bird Sighting**: Species picker, optional photo attachment, sanctuary/GPS selector, date/time picker, notes, local persistence, and `Pending Verification` confirmation.
- **Pokédex-Style Bird Collection**: Discovered vs. locked/silhouette species grid, search, category filters, completion percentage, and full Species Detail pages with wing-flutter collection animation.
- **Gamification & Achievements**: Live discovery stats, exploration streak, and milestone badges (`First Discovery`, `Five Birds Discovered`, `Wetland Explorer`, `Early Bird`, `Audio Detective`, `Flyway Tracker`, `Ten Sightings Submitted`).
- **Search & Species Exploration**: Search by common/scientific name or habitat, category chips, popular winter species, and empty states.
- **User Profile & Settings**: Editable username/bio, saved birds, submitted sightings, privacy toggles, location precision, notification preferences, and permission status.

## Running the Application

Prerequisites: Flutter SDK `>= 3.35.3` (Dart `^3.9.2`).

```bash
cd app
flutter pub get
flutter analyze
flutter test
flutter run
```

## Architecture & Future Backend Integration

```text
app/lib/
├── core/
│   ├── providers/     # Riverpod dependency injection & state notifiers
│   ├── routing/       # GoRouter configuration & 5-tab StatefulShellRoute
│   ├── theme/         # AppColors, AppSpacing, AppRadii, AppMotion, AppTheme
│   └── widgets/       # BirdPhoto, StatusBadge, EmptyStateCard, AppShell
├── data/
│   ├── datasources/   # LocalStorageDataSource (SharedPreferences)
│   ├── mock_data/     # Curated Indian bird species & sanctuary sightings
│   ├── models/        # Immutable domain models
│   └── repositories/  # Replaceable repository contracts & local implementations
├── features/          # Feature-sliced UI screens
└── services/          # Camera/Image, Audio, Permissions, and API client abstractions
```

### Replacing Mock Services with FastAPI + AWS

1. **API & Auth (`lib/services/api/api_client.dart`)**: Point `ApiClient.baseUrl` to the deployed FastAPI gateway and attach AWS Cognito JWT tokens via `setAuthToken(...)`.
2. **Visual Identification (`lib/services/identification/bird_identification_service.dart`)**: Implement a `FastApiBirdIdentificationService` that uploads images via S3 presigned URLs and calls the PyTorch inference endpoint, replacing `MockBirdIdentificationService` in `app_providers.dart`.
3. **Hear Mode (`lib/services/audio/audio_identification_service.dart`)**: Implement `FastApiAudioIdentificationService` calling the BirdNET + `librosa` backend endpoint, replacing `MockAudioIdentificationService` in `app_providers.dart`.
4. **Sightings & Collection (`lib/data/repositories/`)**: Swap `LocalSightingRepository` and `LocalCollectionRepository` with DynamoDB-backed FastAPI repository implementations while keeping the UI and Riverpod providers unchanged.
