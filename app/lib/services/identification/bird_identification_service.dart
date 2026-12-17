import 'dart:math';

import '../../data/mock_data/mock_bird_species.dart';
import '../../data/models/bird_species.dart';
import '../../data/models/identification_result.dart';

/// Service contract for visual bird identification.
///
/// Replace [MockBirdIdentificationService] with a FastAPI + PyTorch
/// implementation when the backend inference endpoint is ready.
abstract class BirdIdentificationService {
  Future<IdentificationResult> identifyImage({
    required String imagePath,
    void Function(double progress, String stage)? onProgress,
  });

  Future<void> reportIncorrectIdentification({
    required String resultId,
    required String reason,
  });
}

/// Simulated visual identification service for offline/pre-backend development.
///
/// Explicitly marks results with `isSimulated: true` so the UI never claims a
/// real ML model has run.
class MockBirdIdentificationService implements BirdIdentificationService {
  MockBirdIdentificationService({List<BirdSpecies>? speciesPool})
      : _speciesPool = speciesPool ?? mockBirdSpecies;

  final List<BirdSpecies> _speciesPool;

  @override
  Future<IdentificationResult> identifyImage({
    required String imagePath,
    void Function(double progress, String stage)? onProgress,
  }) async {
    onProgress?.call(0.25, 'Preparing photograph...');
    await Future<void>.delayed(const Duration(milliseconds: 550));

    onProgress?.call(0.60, 'Analyzing plumage & silhouette (Simulated)...');
    await Future<void>.delayed(const Duration(milliseconds: 700));

    onProgress?.call(0.92, 'Matching Indian wetland species...');
    await Future<void>.delayed(const Duration(milliseconds: 450));

    // Deterministic-yet-varied selection seeded by imagePath hash.
    final seed = imagePath.hashCode.abs();
    final rng = Random(seed);
    final primaryIndex = seed % _speciesPool.length;
    final primary = _speciesPool[primaryIndex];

    final alt1 = _speciesPool[(primaryIndex + 3) % _speciesPool.length];
    final alt2 = _speciesPool[(primaryIndex + 7) % _speciesPool.length];

    final confidence = 0.81 + (rng.nextDouble() * 0.14);

    onProgress?.call(1.0, 'Complete');

    return IdentificationResult(
      id: 'sim_vis_${DateTime.now().millisecondsSinceEpoch}',
      species: primary,
      confidence: confidence,
      isSimulated: true,
      statusLabel: 'Simulated Identification (Mock)',
      alternatives: [
        AlternativeSpeciesMatch(species: alt1, confidence: 0.12),
        AlternativeSpeciesMatch(species: alt2, confidence: 0.05),
      ],
      analyzedAt: DateTime.now(),
      sourceType: IdentificationSource.visual,
      capturedImagePath: imagePath,
    );
  }

  @override
  Future<void> reportIncorrectIdentification({
    required String resultId,
    required String reason,
  }) async {
    // Future: POST /api/v1/identifications/{resultId}/feedback
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }
}
