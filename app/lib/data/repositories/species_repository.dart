import '../mock_data/mock_bird_species.dart';
import '../models/bird_species.dart';

/// Repository abstraction for bird species catalog data.
abstract class SpeciesRepository {
  List<BirdSpecies> getAllSpecies();
  BirdSpecies? getById(String id);
  BirdSpecies getFeaturedBirdOfDay();
  List<BirdSpecies> search(String query);
  List<BirdSpecies> filter({
    BirdCategory? category,
    bool? migratoryOnly,
    bool? wetlandOnly,
  });
  List<BirdSpecies> getRelatedSpecies(BirdSpecies species);
}

class MockSpeciesRepository implements SpeciesRepository {
  const MockSpeciesRepository();

  @override
  List<BirdSpecies> getAllSpecies() => mockBirdSpecies;

  @override
  BirdSpecies? getById(String id) {
    for (final s in mockBirdSpecies) {
      if (s.id == id) return s;
    }
    return null;
  }

  @override
  BirdSpecies getFeaturedBirdOfDay() {
    final featured = mockBirdSpecies.where((s) => s.isFeatured).toList();
    if (featured.isEmpty) return mockBirdSpecies.first;
    final dayIndex = DateTime.now().day % featured.length;
    return featured[dayIndex];
  }

  @override
  List<BirdSpecies> search(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return mockBirdSpecies;
    return mockBirdSpecies.where((s) {
      return s.commonName.toLowerCase().contains(q) ||
          s.scientificName.toLowerCase().contains(q) ||
          s.habitat.toLowerCase().contains(q) ||
          s.category.label.toLowerCase().contains(q);
    }).toList();
  }

  @override
  List<BirdSpecies> filter({
    BirdCategory? category,
    bool? migratoryOnly,
    bool? wetlandOnly,
  }) {
    return mockBirdSpecies.where((s) {
      if (category != null && s.category != category) return false;
      if (migratoryOnly == true && !s.isMigratory) return false;
      if (wetlandOnly == true && !s.isWetland) return false;
      return true;
    }).toList();
  }

  @override
  List<BirdSpecies> getRelatedSpecies(BirdSpecies species) {
    return species.relatedSpeciesIds
        .map(getById)
        .whereType<BirdSpecies>()
        .toList();
  }
}
