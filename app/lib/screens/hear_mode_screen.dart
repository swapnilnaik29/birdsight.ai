import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

import '../core/theme/app_tokens.dart';
import '../core/widgets/common_widgets.dart';
import '../core/widgets/share_sighting_sheet.dart';
import '../models/app_models.dart';
import '../services/api_client.dart';
import '../state/app_state.dart';

enum _HearPhase { idle, listening, processing, results, permissionDenied, error }

class HearModeScreen extends ConsumerStatefulWidget {
  const HearModeScreen({super.key});

  @override
  ConsumerState<HearModeScreen> createState() => _HearModeScreenState();
}

class _HearModeScreenState extends ConsumerState<HearModeScreen>
    with SingleTickerProviderStateMixin {
  static const int _maxRecordSeconds = 10;

  final AudioRecorder _recorder = AudioRecorder();
  late final AnimationController _waveCtrl;
  _HearPhase _phase = _HearPhase.idle;
  int _elapsedSeconds = 0;
  Timer? _timer;
  String? _error;
  IdentificationResponse? _result;

  @override
  void initState() {
    super.initState();
    _waveCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _waveCtrl.dispose();
    _recorder.dispose();
    super.dispose();
  }

  Future<void> _startListening() async {
    final perm = await Permission.microphone.request();
    if (!perm.isGranted) {
      setState(() {
        _phase = _HearPhase.permissionDenied;
        _error =
            'Microphone access is needed only when you start Hear Mode. Enable it in settings to listen for bird calls.';
      });
      return;
    }

    final dir = await getTemporaryDirectory();
    final path =
        '${dir.path}/birdsight_call_${DateTime.now().millisecondsSinceEpoch}.wav';

    try {
      await _recorder.start(
        const RecordConfig(encoder: AudioEncoder.wav, numChannels: 1),
        path: path,
      );
      _elapsedSeconds = 0;
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        final next = _elapsedSeconds + 1;
        if (next >= _maxRecordSeconds) {
          setState(() => _elapsedSeconds = _maxRecordSeconds);
          _stopAndAnalyze();
        } else {
          setState(() => _elapsedSeconds = next);
        }
      });
      if (!mounted) return;
      final reduceMotion =
          MediaQuery.maybeOf(context)?.disableAnimations ?? false;
      if (!reduceMotion) _waveCtrl.repeat();

      setState(() {
        _phase = _HearPhase.listening;
        _error = null;
        _result = null;
      });
    } catch (e) {
      setState(() {
        _phase = _HearPhase.error;
        _error = 'Could not start audio recording: $e';
      });
    }
  }

  Future<void> _stopAndAnalyze() async {
    _timer?.cancel();
    _waveCtrl.stop();
    setState(() => _phase = _HearPhase.processing);

    try {
      final path = await _recorder.stop();
      if (path == null) {
        setState(() {
          _phase = _HearPhase.error;
          _error = 'No audio clip was captured. Please try again.';
        });
        return;
      }
      final res = await ref.read(apiClientProvider).identifyAudio(path);
      if (!mounted) return;
      if (res.newlyAwardedBadges.isNotEmpty) {
        ref.invalidate(profileSummaryProvider);
      }
      setState(() {
        _result = res;
        _phase = _HearPhase.results;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = _HearPhase.error;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = _HearPhase.error;
        _error = e.toString();
      });
    }
  }

  Future<void> _saveCandidate(PredictionCandidate c) async {
    if (c.speciesCode == null) return;
    try {
      await ref.read(apiClientProvider).addDiscovery(
            speciesCode: c.speciesCode!,
            source: 'audio',
            confidence: c.confidence,
          );
      ref.invalidate(speciesCatalogProvider);
      ref.invalidate(profileSummaryProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved ${c.commonName} to Birddex.')),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isListening = _phase == _HearPhase.listening;
    final isProcessing = _phase == _HearPhase.processing;

    return Scaffold(
      backgroundColor: AppColors.glacier,
      appBar: AppBar(title: const Text('Hear Mode')),
      body: ListView(
        padding: const EdgeInsets.all(AppTokens.space5),
        children: [
          Container(
            padding: const EdgeInsets.all(AppTokens.space6),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(AppTokens.radiusCardLarge),
              border: Border.all(color: AppColors.border),
              boxShadow: AppTokens.subtleShadow,
            ),
            child: Column(
              children: [
                Text(
                  isListening
                      ? 'Listening for bird calls...'
                      : isProcessing
                          ? 'Analyzing recording...'
                          : 'Listen for nearby species',
                  style: theme.textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  'One recording may include multiple birds. Each possible match is shown in its own card.',
                  style: theme.textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppTokens.space5),
                // Soft animated waveform
                SizedBox(
                  height: 64,
                  child: AnimatedBuilder(
                    animation: _waveCtrl,
                    builder: (_, __) {
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(11, (i) {
                          final phase = _waveCtrl.value * 2 * math.pi + i * 0.55;
                          final amp = isListening
                              ? (16 + 22 * (0.5 + 0.5 * math.sin(phase)))
                              : 12.0;
                          return AnimatedContainer(
                            duration: AppTokens.motionDuration(
                                context, AppTokens.animFast),
                            width: 6,
                            height: amp,
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            decoration: BoxDecoration(
                              color: isListening
                                  ? AppColors.arcticTeal
                                  : AppColors.iceBlue,
                              borderRadius:
                                  BorderRadius.circular(AppTokens.radiusPill),
                            ),
                          );
                        }),
                      );
                    },
                  ),
                ),
                if (isListening) ...[
                  const SizedBox(height: AppTokens.space2),
                  StatusPill.confident(
                      'Recording • ${_elapsedSeconds}s / ${_maxRecordSeconds}s'),
                  const SizedBox(height: AppTokens.space2),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppTokens.radiusPill),
                    child: LinearProgressIndicator(
                      value: (_elapsedSeconds / _maxRecordSeconds).clamp(0.0, 1.0),
                      minHeight: 6,
                      backgroundColor: AppColors.frost,
                      valueColor: const AlwaysStoppedAnimation(
                        AppColors.arcticTeal,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: AppTokens.space5),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: isProcessing
                        ? null
                        : (isListening ? _stopAndAnalyze : _startListening),
                    icon: isProcessing
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.white,
                            ),
                          )
                        : Icon(
                            isListening
                                ? Icons.stop_rounded
                                : Icons.mic_none_rounded,
                            size: 20,
                          ),
                    label: Text(
                      isListening
                          ? 'Stop & Analyze'
                          : isProcessing
                              ? 'Analyzing...'
                              : 'Start Listening',
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.space5),
          if (_phase == _HearPhase.permissionDenied)
            EmptyStateCard(
              icon: Icons.mic_off_outlined,
              title: 'Microphone permission needed',
              message: _error ?? 'Grant microphone permission to record bird calls.',
              actionLabel: 'Open settings',
              onAction: openAppSettings,
            ),
          if (_phase == _HearPhase.error && _error != null)
            ErrorStateCard(message: _error!, onRetry: _startListening),
          if (_phase == _HearPhase.results && _result != null)
            _buildCandidatesSection(context, _result!),
        ],
      ),
    );
  }

  Widget _buildCandidatesSection(
      BuildContext context, IdentificationResponse res) {
    final theme = Theme.of(context);
    final baseUrl = ref.watch(apiBaseUrlProvider);
    final speciesList =
        ref.watch(speciesCatalogProvider).valueOrNull?.$3 ?? const <SpeciesEntry>[];
    final inDexCandidates = res.candidates
        .where((c) => c.inCollection && c.speciesCode != null)
        .toList();

    if (inDexCandidates.isEmpty || res.status == 'no_detection') {
      return EmptyStateCard(
        icon: Icons.graphic_eq_rounded,
        title: 'No Birddex calls detected',
        message: res.message ??
            'No supported Birddex species detected in this recording. Try closer in a quieter spot.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Possible Detections (${inDexCandidates.length})',
          subtitle: 'Detected from audio — not verified observations',
        ),
        const SizedBox(height: AppTokens.space3),
        ...inDexCandidates.map(
          (candidate) {
            final speciesInfo = speciesList
                .cast<SpeciesEntry?>()
                .firstWhere((s) => s?.speciesCode == candidate.speciesCode, orElse: () => null);
            final img = candidate.resolvedImageUrl(baseUrl) ??
                speciesInfo?.resolvedImageUrl(baseUrl);
            return Padding(
              padding: const EdgeInsets.only(bottom: AppTokens.space3),
              child: _AudioCandidateCard(
                candidate: candidate,
                imageUrl: img,
                speciesInfo: speciesInfo,
                onSave: () => _saveCandidate(candidate),
              ),
            );
          },
        ),
        if (res.message != null)
          Padding(
            padding: const EdgeInsets.only(top: AppTokens.space2),
            child: Text(res.message!, style: theme.textTheme.bodySmall),
          ),
      ],
    );
  }
}

class _AudioCandidateCard extends StatelessWidget {
  const _AudioCandidateCard({
    required this.candidate,
    this.imageUrl,
    this.speciesInfo,
    this.onSave,
  });

  final PredictionCandidate candidate;
  final String? imageUrl;
  final SpeciesEntry? speciesInfo;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(AppTokens.space5),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppTokens.radiusCard),
        border: Border.all(color: AppColors.border),
        boxShadow: AppTokens.subtleShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Large species photo just like Camera/Identify mode
          SpeciesVisualTile(
            commonName: candidate.commonName,
            imageUrl: imageUrl,
            discovered: true,
            sensitive: candidate.sensitive,
            height: 200,
            borderRadius: AppTokens.radiusCard,
          ),
          const SizedBox(height: AppTokens.space3),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              StatusPill.possible('Possible match'),
              if (candidate.sensitive) StatusPill.sensitive(),
            ],
          ),
          const SizedBox(height: AppTokens.space2),
          Text(candidate.commonName, style: theme.textTheme.headlineSmall),
          Text(
            candidate.scientificName,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: AppColors.slate,
              fontStyle: FontStyle.italic,
            ),
          ),
          if (speciesInfo != null) ...[
            const SizedBox(height: AppTokens.space3),
            Container(
              padding: const EdgeInsets.all(AppTokens.space3),
              decoration: BoxDecoration(
                color: AppColors.frostLight,
                borderRadius: BorderRadius.circular(AppTokens.radiusMedium),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Birddex Info', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 4),
                  Text(speciesInfo!.description, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppTokens.space3),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              StatusPill(
                label: candidate.inCollection
                    ? 'In 25-species Birddex'
                    : 'Outside Birddex list',
                icon: candidate.inCollection
                    ? Icons.menu_book_outlined
                    : Icons.explore_outlined,
                backgroundColor: AppColors.frostLight,
              ),
              if (candidate.timeWindowS != null)
                StatusPill(
                  label:
                      '${candidate.timeWindowS![0].toStringAsFixed(0)}–${candidate.timeWindowS![1].toStringAsFixed(0)}s',
                  icon: Icons.schedule_rounded,
                  backgroundColor: AppColors.frostLight,
                ),
              if (candidate.sensitive) StatusPill.sensitive(),
            ],
          ),
          if (onSave != null) ...[
            const SizedBox(height: AppTokens.space3),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              children: [
                OutlinedButton.icon(
                  onPressed: () => showShareSightingSheet(
                    context,
                    candidate: candidate,
                    source: 'audio_ai',
                  ),
                  icon: const Icon(Icons.add_location_alt_outlined, size: 16),
                  label: const Text('Share Sighting'),
                ),
                OutlinedButton.icon(
                  onPressed: onSave,
                  icon: const Icon(Icons.bookmark_add_outlined, size: 16),
                  label: const Text('Save to Birddex'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
