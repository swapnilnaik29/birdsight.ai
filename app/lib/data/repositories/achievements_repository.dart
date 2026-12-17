import '../models/achievement.dart';
import '../models/bird_sighting.dart';
import '../models/bird_species.dart';
import '../models/collection_entry.dart';

/// Computes gamification milestones and achievement badges from local state.
class AchievementsRepository {
  List<Achievement> computeAchievements({
    required List<CollectedBird> collection,
    required List<BirdSpecies> allSpecies,
    required List<BirdSighting> userSightings,
    required int audioIdentifications,
    required int streakDays,
  }) {
    final discoveredCount = collection.length;
    final wetlandCount = collection.where((entry) {
      final species = allSpecies.where((s) => s.id == entry.speciesId).firstOrNull;
      return species?.isWetland ?? false;
    }).length;
    final migratoryCount = collection.where((entry) {
      final species = allSpecies.where((s) => s.id == entry.speciesId).firstOrNull;
      return species?.isMigratory ?? false;
    }).length;
    final sightingsCount = userSightings.length;

    return [
      Achievement(
        id: 'first_discovery',
        title: 'First Discovery',
        description: 'Collect your first bird species in your field journal.',
        iconKey: 'feather',
        category: AchievementCategory.discovery,
        targetCount: 1,
        currentCount: discoveredCount.clamp(0, 1),
        isUnlocked: discoveredCount >= 1,
        unlockedAt: collection.isNotEmpty ? collection.last.discoveredAt : null,
      ),
      Achievement(
        id: 'five_birds',
        title: 'Five Birds Discovered',
        description: 'Identify and collect 5 distinct Indian bird species.',
        iconKey: 'collection',
        category: AchievementCategory.discovery,
        targetCount: 5,
        currentCount: discoveredCount.clamp(0, 5),
        isUnlocked: discoveredCount >= 5,
      ),
      Achievement(
        id: 'wetland_explorer',
        title: 'Wetland Explorer',
        description: 'Discover 4 wetland-dwelling bird species.',
        iconKey: 'water',
        category: AchievementCategory.exploration,
        targetCount: 4,
        currentCount: wetlandCount.clamp(0, 4),
        isUnlocked: wetlandCount >= 4,
      ),
      Achievement(
        id: 'early_bird',
        title: 'Early Bird',
        description: 'Maintain a 3-day winter birdwatching exploration streak.',
        iconKey: 'sunrise',
        category: AchievementCategory.exploration,
        targetCount: 3,
        currentCount: streakDays.clamp(0, 3),
        isUnlocked: streakDays >= 3,
      ),
      Achievement(
        id: 'audio_detective',
        title: 'Audio Detective',
        description: 'Use Hear Mode to analyze 2 bird calls in the field.',
        iconKey: 'audio',
        category: AchievementCategory.audio,
        targetCount: 2,
        currentCount: audioIdentifications.clamp(0, 2),
        isUnlocked: audioIdentifications >= 2,
      ),
      Achievement(
        id: 'migratory_tracker',
        title: 'Flyway Tracker',
        description: 'Discover 3 winter migratory bird species.',
        iconKey: 'compass',
        category: AchievementCategory.exploration,
        targetCount: 3,
        currentCount: migratoryCount.clamp(0, 3),
        isUnlocked: migratoryCount >= 3,
      ),
      Achievement(
        id: 'ten_sightings',
        title: 'Ten Sightings Submitted',
        description: 'Contribute 10 responsible sightings to the community map.',
        iconKey: 'map',
        category: AchievementCategory.community,
        targetCount: 10,
        currentCount: sightingsCount.clamp(0, 10),
        isUnlocked: sightingsCount >= 10,
      ),
    ];
  }
}
