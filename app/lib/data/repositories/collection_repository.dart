import '../datasources/local_storage_datasource.dart';
import '../models/collection_entry.dart';

abstract class CollectionRepository {
  List<CollectedBird> getCollectedBirds();
  Future<List<CollectedBird>> addDiscovery(CollectedBird entry);
  bool isDiscovered(String speciesId);
}

class LocalCollectionRepository implements CollectionRepository {
  LocalCollectionRepository(this._localStorage);

  final LocalStorageDataSource _localStorage;

  @override
  List<CollectedBird> getCollectedBirds() => _localStorage.loadCollection();

  @override
  Future<List<CollectedBird>> addDiscovery(CollectedBird entry) async {
    final current = _localStorage.loadCollection();
    final existingIndex =
        current.indexWhere((e) => e.speciesId == entry.speciesId);
    final updated = List<CollectedBird>.from(current);
    if (existingIndex >= 0) {
      // Preserve earliest discovery date if already collected, update photo/notes if newer.
      final existing = updated[existingIndex];
      updated[existingIndex] = CollectedBird(
        speciesId: entry.speciesId,
        discoveredAt: existing.discoveredAt,
        discoveryMethod: entry.discoveryMethod,
        confidence: entry.confidence ?? existing.confidence,
        localPhotoPath: entry.localPhotoPath ?? existing.localPhotoPath,
        notes: entry.notes ?? existing.notes,
      );
    } else {
      updated.insert(0, entry);
    }
    await _localStorage.saveCollection(updated);
    return updated;
  }

  @override
  bool isDiscovered(String speciesId) {
    return _localStorage
        .loadCollection()
        .any((element) => element.speciesId == speciesId);
  }
}
