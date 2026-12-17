import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/datasources/local_storage_datasource.dart';
import '../../data/models/achievement.dart';
import '../../data/models/bird_sighting.dart';
import '../../data/models/bird_species.dart';
import '../../data/models/collection_entry.dart';
import '../../data/models/user_profile.dart';
import '../../data/repositories/achievements_repository.dart';
import '../../data/repositories/collection_repository.dart';
import '../../data/repositories/sighting_repository.dart';
import '../../data/repositories/species_repository.dart';
import '../../services/api/api_client.dart';
import '../../services/audio/audio_identification_service.dart';
import '../../services/identification/bird_identification_service.dart';
import '../../services/permissions/permission_service.dart';

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('sharedPreferencesProvider must be overridden in main');
});

final localStorageProvider = Provider<LocalStorageDataSource>((ref) {
  return LocalStorageDataSource(ref.watch(sharedPreferencesProvider));
});

final apiClientProvider = Provider<ApiClient>((ref) => ApiClient());

final speciesRepositoryProvider = Provider<SpeciesRepository>(
  (ref) => const MockSpeciesRepository(),
);

final sightingRepositoryProvider = Provider<SightingRepository>(
  (ref) => LocalSightingRepository(ref.watch(localStorageProvider)),
);

final collectionRepositoryProvider = Provider<CollectionRepository>(
  (ref) => LocalCollectionRepository(ref.watch(localStorageProvider)),
);

final achievementsRepositoryProvider = Provider<AchievementsRepository>(
  (ref) => AchievementsRepository(),
);

final birdIdentificationServiceProvider = Provider<BirdIdentificationService>(
  (ref) => MockBirdIdentificationService(),
);

final audioIdentificationServiceProvider =
    Provider<AudioIdentificationService>(
  (ref) => MockAudioIdentificationService(),
);

final audioRecorderServiceProvider = Provider<AudioRecorderService>((ref) {
  final service = AudioRecorderService();
  ref.onDispose(() => service.dispose());
  return service;
});

final permissionServiceProvider = Provider<PermissionService>(
  (ref) => PermissionService(),
);

final allSpeciesProvider = Provider<List<BirdSpecies>>(
  (ref) => ref.watch(speciesRepositoryProvider).getAllSpecies(),
);

final featuredBirdProvider = Provider<BirdSpecies>(
  (ref) => ref.watch(speciesRepositoryProvider).getFeaturedBirdOfDay(),
);

final onboardingCompleteProvider =
    StateNotifierProvider<OnboardingNotifier, bool>((ref) {
  return OnboardingNotifier(ref.watch(localStorageProvider));
});

class OnboardingNotifier extends StateNotifier<bool> {
  OnboardingNotifier(this._storage) : super(_storage.isOnboardingComplete());

  final LocalStorageDataSource _storage;

  Future<void> completeOnboarding() async {
    await _storage.setOnboardingComplete(true);
    state = true;
  }

  Future<void> resetOnboarding() async {
    await _storage.setOnboardingComplete(false);
    state = false;
  }
}

final collectionProvider =
    StateNotifierProvider<CollectionNotifier, List<CollectedBird>>((ref) {
  return CollectionNotifier(ref.watch(collectionRepositoryProvider));
});

class CollectionNotifier extends StateNotifier<List<CollectedBird>> {
  CollectionNotifier(this._repo) : super(_repo.getCollectedBirds());

  final CollectionRepository _repo;

  Future<bool> collectBird(CollectedBird entry) async {
    final alreadyCollected = state.any((e) => e.speciesId == entry.speciesId);
    state = await _repo.addDiscovery(entry);
    return !alreadyCollected;
  }

  bool isCollected(String speciesId) =>
      state.any((e) => e.speciesId == speciesId);
}

final sightingsProvider =
    StateNotifierProvider<SightingsNotifier, List<BirdSighting>>((ref) {
  return SightingsNotifier(ref.watch(sightingRepositoryProvider));
});

class SightingsNotifier extends StateNotifier<List<BirdSighting>> {
  SightingsNotifier(this._repo) : super(_repo.getAllSightings());

  final SightingRepository _repo;

  Future<BirdSighting> submitSighting(BirdSighting sighting) async {
    final saved = await _repo.submitSighting(sighting);
    state = _repo.getAllSightings();
    return saved;
  }
}

final userProfileProvider =
    StateNotifierProvider<UserProfileNotifier, UserProfile>((ref) {
  return UserProfileNotifier(ref.watch(localStorageProvider));
});

class UserProfileNotifier extends StateNotifier<UserProfile> {
  UserProfileNotifier(this._storage) : super(_storage.loadUserProfile());

  final LocalStorageDataSource _storage;

  Future<void> updateProfile(UserProfile updated) async {
    state = updated;
    await _storage.saveUserProfile(updated);
  }

  Future<void> toggleSavedSpecies(String speciesId) async {
    final current = List<String>.from(state.savedSpeciesIds);
    if (current.contains(speciesId)) {
      current.remove(speciesId);
    } else {
      current.add(speciesId);
    }
    await updateProfile(state.copyWith(savedSpeciesIds: current));
  }
}

final audioIdCountProvider =
    StateNotifierProvider<AudioIdCountNotifier, int>((ref) {
  return AudioIdCountNotifier(ref.watch(localStorageProvider));
});

class AudioIdCountNotifier extends StateNotifier<int> {
  AudioIdCountNotifier(this._storage) : super(_storage.loadAudioIdCount());

  final LocalStorageDataSource _storage;

  Future<void> increment() async {
    await _storage.incrementAudioIdCount();
    state = _storage.loadAudioIdCount();
  }
}

final achievementsProvider = Provider<List<Achievement>>((ref) {
  final collection = ref.watch(collectionProvider);
  final allSpecies = ref.watch(allSpeciesProvider);
  final allSightings = ref.watch(sightingsProvider);
  final userSightings = allSightings
      .where((s) => s.source == SightingSource.userSubmission)
      .toList();
  final audioCount = ref.watch(audioIdCountProvider);
  final profile = ref.watch(userProfileProvider);

  return ref.watch(achievementsRepositoryProvider).computeAchievements(
        collection: collection,
        allSpecies: allSpecies,
        userSightings: userSightings,
        audioIdentifications: audioCount,
        streakDays: profile.explorationStreakDays,
      );
});
