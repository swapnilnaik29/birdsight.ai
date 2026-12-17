import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../../data/mock_data/mock_bird_species.dart';
import '../../data/models/bird_species.dart';
import '../../data/models/identification_result.dart';

/// Service contract for audio-based bird identification (future BirdNET).
abstract class AudioIdentificationService {
  Future<IdentificationResult> analyzeAudio({
    required Duration duration,
    String? recordingPath,
  });
}

/// Simulated audio identification service until BirdNET + FastAPI is ready.
///
/// Explicitly marks results as simulated so the app never claims BirdNET is
/// running locally.
class MockAudioIdentificationService implements AudioIdentificationService {
  MockAudioIdentificationService({List<BirdSpecies>? speciesPool})
      : _speciesPool = speciesPool ?? mockBirdSpecies;

  final List<BirdSpecies> _speciesPool;

  @override
  Future<IdentificationResult> analyzeAudio({
    required Duration duration,
    String? recordingPath,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 1400));

    final seed =
        (recordingPath?.hashCode ?? 0) ^ duration.inMilliseconds ^ DateTime.now().second;
    final rng = Random(seed.abs());
    final vocalSpecies = _speciesPool.where((s) => s.callDescription.isNotEmpty).toList();
    final primary = vocalSpecies[seed.abs() % vocalSpecies.length];
    final alt1 = vocalSpecies[(seed.abs() + 2) % vocalSpecies.length];
    final alt2 = vocalSpecies[(seed.abs() + 5) % vocalSpecies.length];

    return IdentificationResult(
      id: 'sim_aud_${DateTime.now().millisecondsSinceEpoch}',
      species: primary,
      confidence: 0.76 + rng.nextDouble() * 0.17,
      isSimulated: true,
      statusLabel: 'Simulated Audio Match (Mock)',
      alternatives: [
        AlternativeSpeciesMatch(species: alt1, confidence: 0.14),
        AlternativeSpeciesMatch(species: alt2, confidence: 0.07),
      ],
      analyzedAt: DateTime.now(),
      sourceType: IdentificationSource.audio,
      callMatchInfo: primary.callDescription,
    );
  }
}

/// Wrapper around the `record` package with graceful fallback on unsupported
/// platforms or when microphone hardware is unavailable.
class AudioRecorderService {
  AudioRecorder? _recorder;
  bool _isRecording = false;

  bool get isRecording => _isRecording;

  Future<bool> startRecording() async {
    try {
      _recorder ??= AudioRecorder();
      final hasPermission = await _recorder!.hasPermission();
      if (!hasPermission) {
        return false;
      }

      String? path;
      if (!kIsWeb) {
        final dir = await getTemporaryDirectory();
        path =
            '${dir.path}/birdsight_hear_${DateTime.now().millisecondsSinceEpoch}.m4a';
      }

      await _recorder!.start(
        const RecordConfig(encoder: AudioEncoder.aacLc),
        path: path ?? '',
      );
      _isRecording = true;
      return true;
    } catch (_) {
      // Fallback: allow simulated listening timer on desktop/test environments.
      _isRecording = true;
      return true;
    }
  }

  Future<String?> stopRecording() async {
    _isRecording = false;
    try {
      final path = await _recorder?.stop();
      return path;
    } catch (_) {
      return null;
    }
  }

  Future<void> dispose() async {
    await _recorder?.dispose();
    _recorder = null;
  }
}
