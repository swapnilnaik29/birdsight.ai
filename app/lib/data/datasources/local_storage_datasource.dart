import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/bird_sighting.dart';
import '../models/collection_entry.dart';
import '../models/user_profile.dart';

/// Lightweight local persistence backed by [SharedPreferences].
///
/// Stores onboarding state, discovered bird collection, user-submitted
/// sightings, and user profile/settings until the FastAPI + DynamoDB backend
/// is connected.
class LocalStorageDataSource {
  LocalStorageDataSource(this._prefs);

  final SharedPreferences _prefs;

  static const _onboardingKey = 'birdsight_onboarding_complete';
  static const _collectionKey = 'birdsight_collection_v1';
  static const _sightingsKey = 'birdsight_user_sightings_v1';
  static const _profileKey = 'birdsight_user_profile_v1';
  static const _audioIdCountKey = 'birdsight_audio_id_count';

  bool isOnboardingComplete() => _prefs.getBool(_onboardingKey) ?? false;

  Future<void> setOnboardingComplete(bool value) async {
    await _prefs.setBool(_onboardingKey, value);
  }

  List<CollectedBird> loadCollection() {
    final raw = _prefs.getString(_collectionKey);
    if (raw == null || raw.isEmpty) {
      // Seed with 2 initial discoveries so the dashboard and collection feel alive.
      final now = DateTime.now();
      return [
        CollectedBird(
          speciesId: 'bar_headed_goose',
          discoveredAt: now.subtract(const Duration(days: 3)),
          discoveryMethod: DiscoveryMethod.visual,
          confidence: 0.94,
          notes: 'Spotted at dawn near the wetland bund.',
        ),
        CollectedBird(
          speciesId: 'white_throated_kingfisher',
          discoveredAt: now.subtract(const Duration(days: 1)),
          discoveryMethod: DiscoveryMethod.manual,
          notes: 'Perched along the canal edge.',
        ),
      ];
    }
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .map((e) => CollectedBird.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> saveCollection(List<CollectedBird> entries) async {
    final encoded = jsonEncode(entries.map((e) => e.toJson()).toList());
    await _prefs.setString(_collectionKey, encoded);
  }

  List<BirdSighting> loadUserSightings() {
    final raw = _prefs.getString(_sightingsKey);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .map((e) => BirdSighting.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> saveUserSightings(List<BirdSighting> sightings) async {
    final encoded = jsonEncode(sightings.map((e) => e.toJson()).toList());
    await _prefs.setString(_sightingsKey, encoded);
  }

  UserProfile loadUserProfile() {
    final raw = _prefs.getString(_profileKey);
    if (raw == null || raw.isEmpty) return const UserProfile.initial();
    return UserProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> saveUserProfile(UserProfile profile) async {
    await _prefs.setString(_profileKey, jsonEncode(profile.toJson()));
  }

  int loadAudioIdCount() => _prefs.getInt(_audioIdCountKey) ?? 0;

  Future<void> incrementAudioIdCount() async {
    await _prefs.setInt(_audioIdCountKey, loadAudioIdCount() + 1);
  }
}
