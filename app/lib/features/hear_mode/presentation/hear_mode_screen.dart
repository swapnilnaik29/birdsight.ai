import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/bird_photo.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../data/models/collection_entry.dart';
import '../../../data/models/identification_result.dart';
import '../../../services/permissions/permission_service.dart';

enum _HearStage { idle, listening, analyzing, result }

class HearModeScreen extends ConsumerStatefulWidget {
  const HearModeScreen({super.key});

  @override
  ConsumerState<HearModeScreen> createState() => _HearModeScreenState();
}

class _HearModeScreenState extends ConsumerState<HearModeScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _waveController;
  Timer? _durationTimer;
  Duration _elapsed = Duration.zero;
  _HearStage _stage = _HearStage.idle;
  IdentificationResult? _result;
  String? _errorMessage;
  bool _permissionDenied = false;
  bool _savedToCollection = false;

  @override
  void initState() {
    super.initState();
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
  }

  @override
  void dispose() {
    _durationTimer?.cancel();
    _waveController.dispose();
    super.dispose();
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  Future<void> _startListening() async {
    setState(() {
      _errorMessage = null;
      _permissionDenied = false;
      _savedToCollection = false;
    });

    final status = await ref
        .read(permissionServiceProvider)
        .request(AppPermissionType.microphone);
    if (status == AppPermissionStatus.denied ||
        status == AppPermissionStatus.permanentlyDenied) {
      setState(() {
        _permissionDenied = true;
        _errorMessage =
            'Microphone access is needed to listen for bird calls in Hear Mode.';
      });
      return;
    }

    final started = await ref.read(audioRecorderServiceProvider).startRecording();
    if (!started) {
      setState(() {
        _errorMessage = 'Could not start microphone recording on this device.';
      });
      return;
    }

    if (!mounted) return;
    setState(() {
      _stage = _HearStage.listening;
      _elapsed = Duration.zero;
      _result = null;
    });

    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (!reduceMotion) {
      _waveController.repeat();
    }

    _durationTimer?.cancel();
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        _elapsed += const Duration(seconds: 1);
      });
    });
  }

  Future<void> _stopAndAnalyze() async {
    _durationTimer?.cancel();
    _waveController.stop();
    final recordedPath =
        await ref.read(audioRecorderServiceProvider).stopRecording();

    if (!mounted) return;
    setState(() {
      _stage = _HearStage.analyzing;
    });

    final result =
        await ref.read(audioIdentificationServiceProvider).analyzeAudio(
              duration: _elapsed,
              recordingPath: recordedPath,
            );
    await ref.read(audioIdCountProvider.notifier).increment();

    if (!mounted) return;
    setState(() {
      _result = result;
      _stage = _HearStage.result;
    });
  }

  void _reset() {
    _durationTimer?.cancel();
    _waveController.stop();
    setState(() {
      _stage = _HearStage.idle;
      _elapsed = Duration.zero;
      _result = null;
      _errorMessage = null;
      _savedToCollection = false;
    });
  }

  Future<void> _saveDiscovery() async {
    final result = _result;
    if (result == null) return;
    final isNew = await ref.read(collectionProvider.notifier).collectBird(
          CollectedBird(
            speciesId: result.species.id,
            discoveredAt: DateTime.now(),
            discoveryMethod: DiscoveryMethod.audio,
            confidence: result.confidence,
            notes: 'Identified via Hear Mode (${_formatDuration(_elapsed)}).',
          ),
        );
    if (!mounted) return;
    setState(() => _savedToCollection = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isNew
              ? '${result.species.commonName} added to your collection!'
              : '${result.species.commonName} updated in your collection.',
        ),
        backgroundColor: AppColors.deepFjord,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.glacier,
      appBar: AppBar(
        title: const Text('Hear Mode'),
        actions: [
          if (_stage == _HearStage.result)
            TextButton(
              onPressed: _reset,
              child: const Text('Listen Again'),
            ),
        ],
      ),
      body: SafeArea(
        child: _stage == _HearStage.result && _result != null
            ? _buildResultView(context, _result!)
            : SingleChildScrollView(
                padding: AppSpacing.screenPadding,
                child: Column(
                  children: [
                    Container(
                      width: double.infinity,
                      padding: AppSpacing.cardPaddingLarge,
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: AppRadii.cardLargeBorderRadius,
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        children: [
                          StatusBadge(
                            label: switch (_stage) {
                              _HearStage.idle => 'Ready to Listen',
                              _HearStage.listening => 'Listening to Field Audio',
                              _HearStage.analyzing => 'Analyzing Call (Simulated)',
                              _HearStage.result => 'Match Ready',
                            },
                            icon: switch (_stage) {
                              _HearStage.idle => Icons.mic_none_rounded,
                              _HearStage.listening => Icons.graphic_eq_rounded,
                              _HearStage.analyzing => Icons.auto_awesome_rounded,
                              _HearStage.result => Icons.check_circle_rounded,
                            },
                            backgroundColor: _stage == _HearStage.listening
                                ? AppColors.mistLavender.withValues(alpha: 0.35)
                                : AppColors.frost,
                          ),
                          const SizedBox(height: AppSpacing.lg),

                          // Waveform visualization
                          SizedBox(
                            height: 88,
                            child: AnimatedBuilder(
                              animation: _waveController,
                              builder: (context, _) {
                                return Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: List.generate(18, (index) {
                                    final isListening =
                                        _stage == _HearStage.listening;
                                    final phase = (_waveController.value * 2 * pi) +
                                        (index * 0.45);
                                    final height = isListening
                                        ? 20.0 + (sin(phase).abs() * 54.0)
                                        : 16.0 + ((index % 3) * 6.0);
                                    return AnimatedContainer(
                                      duration: AppMotion.resolve(
                                        context,
                                        AppMotion.fast,
                                      ),
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 3,
                                      ),
                                      width: 5,
                                      height: height,
                                      decoration: BoxDecoration(
                                        color: isListening
                                            ? AppColors.arcticTeal
                                            : AppColors.iceBlue,
                                        borderRadius:
                                            AppRadii.pillBorderRadius,
                                      ),
                                    );
                                  }),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),

                          Text(
                            _formatDuration(_elapsed),
                            style: textTheme.displayMedium?.copyWith(
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            _stage == _HearStage.analyzing
                                ? 'Comparing acoustic patterns against Indian bird calls...'
                                : 'Hold your phone steady toward the reeds or canopy for 5–10 seconds.',
                            style: textTheme.bodySmall,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: AppSpacing.xl),

                          // Central Microphone / Stop Button
                          if (_stage == _HearStage.analyzing)
                            const SizedBox(
                              width: 84,
                              height: 84,
                              child: Center(
                                child: CircularProgressIndicator(
                                  color: AppColors.arcticTeal,
                                  strokeWidth: 3.5,
                                ),
                              ),
                            )
                          else
                            GestureDetector(
                              onTap: _stage == _HearStage.listening
                                  ? _stopAndAnalyze
                                  : _startListening,
                              child: AnimatedContainer(
                                duration: AppMotion.resolve(
                                  context,
                                  AppMotion.normal,
                                ),
                                width: 92,
                                height: 92,
                                decoration: BoxDecoration(
                                  color: _stage == _HearStage.listening
                                      ? AppColors.softCoral
                                      : AppColors.arcticTeal,
                                  shape: BoxShape.circle,
                                  boxShadow: const [
                                    BoxShadow(
                                      color: AppColors.shadow,
                                      blurRadius: 16,
                                      offset: Offset(0, 6),
                                    ),
                                  ],
                                ),
                                child: Icon(
                                  _stage == _HearStage.listening
                                      ? Icons.stop_rounded
                                      : Icons.mic_rounded,
                                  color: AppColors.white,
                                  size: 40,
                                ),
                              ),
                            ),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            _stage == _HearStage.listening
                                ? 'Tap to Stop & Identify'
                                : _stage == _HearStage.analyzing
                                    ? 'Analyzing audio...'
                                    : 'Tap to Start Listening',
                            style: textTheme.labelLarge,
                          ),
                        ],
                      ),
                    ),
                    if (_errorMessage != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      Container(
                        padding: AppSpacing.cardPadding,
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: AppRadii.cardBorderRadius,
                          border: Border.all(color: AppColors.softCoral),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_errorMessage!, style: textTheme.bodySmall),
                            if (_permissionDenied)
                              TextButton(
                                onPressed: () => ref
                                    .read(permissionServiceProvider)
                                    .openSettings(),
                                child: const Text('Open App Settings'),
                              ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      width: double.infinity,
                      padding: AppSpacing.cardPadding,
                      decoration: BoxDecoration(
                        color: AppColors.frost,
                        borderRadius: AppRadii.cardBorderRadius,
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.science_outlined,
                            color: AppColors.deepFjord,
                            size: 20,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              'Hear Mode uses a simulated audio matcher offline. BirdNET integration connects via FastAPI in production.',
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.deepFjord,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildResultView(BuildContext context, IdentificationResult result) {
    final textTheme = Theme.of(context).textTheme;
    final species = result.species;

    return SingleChildScrollView(
      padding: AppSpacing.screenPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: AppColors.buttercream.withValues(alpha: 0.65),
              borderRadius: AppRadii.cardBorderRadius,
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 18,
                  color: AppColors.deepFjord,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    '${result.statusLabel} • Recorded ${_formatDuration(_elapsed)}',
                    style: textTheme.labelMedium?.copyWith(
                      color: AppColors.deepFjord,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: AppRadii.cardLargeBorderRadius,
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BirdPhoto(
                  imageUrl: species.imageUrl,
                  height: 210,
                  width: double.infinity,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AppRadii.cardLarge),
                  ),
                ),
                Padding(
                  padding: AppSpacing.cardPadding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      StatusBadge(
                        label: '${result.confidencePercent}% Acoustic Match',
                        icon: Icons.graphic_eq_rounded,
                        backgroundColor: AppColors.frost,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(species.commonName, style: textTheme.headlineLarge),
                      Text(
                        species.scientificName,
                        style: textTheme.bodyMedium?.copyWith(
                          color: AppColors.slate,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(species.description, style: textTheme.bodyMedium),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            width: double.infinity,
            padding: AppSpacing.cardPadding,
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: AppRadii.cardBorderRadius,
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.volume_up_rounded,
                      size: 18,
                      color: AppColors.arcticTeal,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Text('Bird Call Notes', style: textTheme.titleMedium),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  result.callMatchInfo ?? species.callDescription,
                  style: textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _savedToCollection ? null : _saveDiscovery,
                  icon: Icon(
                    _savedToCollection
                        ? Icons.check_circle_rounded
                        : Icons.bookmark_add_outlined,
                  ),
                  label: Text(
                    _savedToCollection ? 'Saved' : 'Save Discovery',
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => context.push('/species/${species.id}'),
                  child: const Text('Species Details'),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Similar Possible Species', style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          ...result.alternatives.map(
            (alt) => Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: ListTile(
                tileColor: AppColors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadii.cardBorderRadius,
                  side: const BorderSide(color: AppColors.border),
                ),
                leading: BirdPhoto(
                  imageUrl: alt.species.imageUrl,
                  width: 48,
                  height: 48,
                  borderRadius: BorderRadius.circular(12),
                ),
                title: Text(alt.species.commonName, style: textTheme.titleMedium),
                subtitle: Text(
                  alt.species.callDescription,
                  style: textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push('/species/${alt.species.id}'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
