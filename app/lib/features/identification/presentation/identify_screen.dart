import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/bird_photo.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../data/mock_data/mock_bird_species.dart';
import '../../../data/models/collection_entry.dart';
import '../../../data/models/identification_result.dart';
import '../../../services/permissions/permission_service.dart';

enum _IdentifyStage { capture, preview, processing, result }

class IdentifyScreen extends ConsumerStatefulWidget {
  const IdentifyScreen({super.key});

  @override
  ConsumerState<IdentifyScreen> createState() => _IdentifyScreenState();
}

class _IdentifyScreenState extends ConsumerState<IdentifyScreen> {
  final ImagePicker _picker = ImagePicker();

  _IdentifyStage _stage = _IdentifyStage.capture;
  String? _selectedImagePath;
  String? _sampleImageUrl;
  double _progress = 0.0;
  String _progressStage = 'Preparing photograph...';
  IdentificationResult? _result;
  String? _errorMessage;
  bool _permissionDenied = false;
  bool _savedToCollection = false;

  Future<void> _captureFromCamera() async {
    setState(() {
      _errorMessage = null;
      _permissionDenied = false;
    });

    final status =
        await ref.read(permissionServiceProvider).request(AppPermissionType.camera);
    if (status == AppPermissionStatus.denied ||
        status == AppPermissionStatus.permanentlyDenied) {
      setState(() {
        _permissionDenied = true;
        _errorMessage =
            'Camera permission is needed to take a photo. You can still upload from your gallery or try a sample field photo.';
      });
      return;
    }

    try {
      final file = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1600,
        imageQuality: 88,
      );
      if (file == null) return;
      setState(() {
        _selectedImagePath = file.path;
        _sampleImageUrl = null;
        _stage = _IdentifyStage.preview;
      });
    } catch (_) {
      setState(() {
        _errorMessage =
            'Camera is unavailable on this device. Try uploading a photo or using a sample field photo.';
      });
    }
  }

  Future<void> _pickFromGallery() async {
    setState(() {
      _errorMessage = null;
      _permissionDenied = false;
    });
    try {
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 88,
      );
      if (file == null) return;
      setState(() {
        _selectedImagePath = file.path;
        _sampleImageUrl = null;
        _stage = _IdentifyStage.preview;
      });
    } catch (_) {
      setState(() {
        _errorMessage = 'Could not open photo library on this device.';
      });
    }
  }

  void _useSamplePhoto(int index) {
    final sample = mockBirdSpecies[index % mockBirdSpecies.length];
    setState(() {
      _errorMessage = null;
      _permissionDenied = false;
      _selectedImagePath = 'sample://${sample.id}';
      _sampleImageUrl = sample.imageUrl;
      _stage = _IdentifyStage.preview;
    });
  }

  Future<void> _runIdentification() async {
    final path = _selectedImagePath;
    if (path == null) return;

    setState(() {
      _stage = _IdentifyStage.processing;
      _progress = 0.1;
      _progressStage = 'Preparing photograph...';
      _savedToCollection = false;
    });

    final result = await ref.read(birdIdentificationServiceProvider).identifyImage(
          imagePath: path,
          onProgress: (progress, stage) {
            if (!mounted) return;
            setState(() {
              _progress = progress;
              _progressStage = stage;
            });
          },
        );

    if (!mounted) return;
    setState(() {
      _result = result;
      _stage = _IdentifyStage.result;
    });
  }

  void _retake() {
    setState(() {
      _stage = _IdentifyStage.capture;
      _selectedImagePath = null;
      _sampleImageUrl = null;
      _result = null;
      _savedToCollection = false;
    });
  }

  Future<void> _saveToCollection() async {
    final result = _result;
    if (result == null) return;

    final isNew = await ref.read(collectionProvider.notifier).collectBird(
          CollectedBird(
            speciesId: result.species.id,
            discoveredAt: DateTime.now(),
            discoveryMethod: DiscoveryMethod.visual,
            confidence: result.confidence,
            localPhotoPath:
                _sampleImageUrl == null ? _selectedImagePath : null,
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

  Future<void> _reportIncorrect() async {
    final result = _result;
    if (result == null) return;

    final reasonController = TextEditingController();
    final submitted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Report Incorrect Match'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Help improve future identification accuracy for ${result.species.commonName}.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: reasonController,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'Optional: what species or plumage details did you see?',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Submit Feedback'),
          ),
        ],
      ),
    );

    if (submitted == true) {
      await ref
          .read(birdIdentificationServiceProvider)
          .reportIncorrectIdentification(
            resultId: result.id,
            reason: reasonController.text.trim(),
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Thank you. Feedback logged for review.'),
            backgroundColor: AppColors.deepFjord,
          ),
        );
      }
    }
    reasonController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.glacier,
      appBar: AppBar(
        title: const Text('Visual Identification'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
        actions: [
          if (_stage != _IdentifyStage.capture &&
              _stage != _IdentifyStage.processing)
            TextButton(
              onPressed: _retake,
              child: const Text('Retake'),
            ),
        ],
      ),
      body: SafeArea(
        child: switch (_stage) {
          _IdentifyStage.capture => _buildCaptureView(context),
          _IdentifyStage.preview => _buildPreviewView(context),
          _IdentifyStage.processing => _buildProcessingView(context),
          _IdentifyStage.result => _buildResultView(context),
        },
      ),
    );
  }

  Widget _buildCaptureView(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: AppSpacing.screenPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Simulated camera viewfinder with guidance overlay
          Container(
            height: 320,
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppColors.deepFjord,
              borderRadius: AppRadii.cardLargeBorderRadius,
            ),
            child: Stack(
              children: [
                Center(
                  child: Container(
                    width: 200,
                    height: 200,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: AppColors.arcticTeal.withValues(alpha: 0.85),
                        width: 2,
                      ),
                    ),
                    child: const Center(
                      child: Icon(
                        Icons.center_focus_weak_rounded,
                        color: AppColors.iceBlue,
                        size: 48,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: AppSpacing.md,
                  left: AppSpacing.md,
                  right: AppSpacing.md,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.white.withValues(alpha: 0.14),
                      borderRadius: AppRadii.pillBorderRadius,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.tips_and_updates_outlined,
                          size: 16,
                          color: AppColors.buttercream,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Center the bird & keep lighting behind you',
                            style: textTheme.labelSmall?.copyWith(
                              color: AppColors.white,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  bottom: AppSpacing.md,
                  left: AppSpacing.md,
                  right: AppSpacing.md,
                  child: Text(
                    'Tap Capture Photo to open your device camera, or upload an existing shot.',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.iceBlue,
                    ),
                    textAlign: TextAlign.center,
                  ),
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
                  Row(
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        color: AppColors.softCoral,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(_errorMessage!, style: textTheme.bodySmall),
                      ),
                    ],
                  ),
                  if (_permissionDenied) ...[
                    const SizedBox(height: AppSpacing.xs),
                    TextButton(
                      onPressed: () =>
                          ref.read(permissionServiceProvider).openSettings(),
                      child: const Text('Open App Settings'),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _captureFromCamera,
              icon: const Icon(Icons.photo_camera_rounded),
              label: const Text('Capture Photo'),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _pickFromGallery,
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Upload Existing Photograph'),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Or test with a sample field photo', style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            height: 92,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: 4,
              separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
              itemBuilder: (context, index) {
                final species = mockBirdSpecies[index];
                return GestureDetector(
                  onTap: () => _useSamplePhoto(index),
                  child: SizedBox(
                    width: 112,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        BirdPhoto(
                          imageUrl: species.imageUrl,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        Positioned(
                          bottom: 6,
                          left: 6,
                          right: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.deepFjord.withValues(alpha: 0.78),
                              borderRadius: AppRadii.pillBorderRadius,
                            ),
                            child: Text(
                              species.commonName,
                              style: textTheme.labelSmall?.copyWith(
                                color: AppColors.white,
                                fontSize: 10,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewView(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: AppSpacing.screenPadding,
      child: Column(
        children: [
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: AppRadii.cardLargeBorderRadius,
                border: Border.all(color: AppColors.border),
              ),
              child: BirdPhoto(
                imageUrl: _sampleImageUrl ?? '',
                localPath: _sampleImageUrl == null ? _selectedImagePath : null,
                borderRadius: AppRadii.cardLargeBorderRadius,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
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
                    'Offline simulation mode: returns a realistic mock match until the PyTorch backend is connected.',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.deepFjord,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _retake,
                  child: const Text('Retake'),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                flex: 2,
                child: ElevatedButton.icon(
                  onPressed: _runIdentification,
                  icon: const Icon(Icons.auto_awesome_rounded),
                  label: const Text('Identify Bird'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildProcessingView(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: AppSpacing.screenPadding,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            height: 240,
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: AppRadii.cardLargeBorderRadius,
              border: Border.all(color: AppColors.border),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                BirdPhoto(
                  imageUrl: _sampleImageUrl ?? '',
                  localPath: _sampleImageUrl == null ? _selectedImagePath : null,
                  borderRadius: AppRadii.cardLargeBorderRadius,
                ),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.deepFjord.withValues(alpha: 0.45),
                    borderRadius: AppRadii.cardLargeBorderRadius,
                  ),
                  child: const Center(
                    child: CircularProgressIndicator(
                      color: AppColors.arcticTeal,
                      strokeWidth: 3.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Analyzing photograph...', style: textTheme.headlineMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(_progressStage, style: textTheme.bodyMedium?.copyWith(
            color: AppColors.slate,
          )),
          const SizedBox(height: AppSpacing.md),
          ClipRRect(
            borderRadius: AppRadii.pillBorderRadius,
            child: LinearProgressIndicator(
              value: _progress,
              minHeight: 8,
              backgroundColor: AppColors.frost,
              valueColor: const AlwaysStoppedAnimation<Color>(
                AppColors.arcticTeal,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultView(BuildContext context) {
    final result = _result;
    if (result == null) return const SizedBox.shrink();
    final species = result.species;
    final textTheme = Theme.of(context).textTheme;

    return SingleChildScrollView(
      padding: AppSpacing.screenPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Simulated notice banner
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
                    '${result.statusLabel} • Not an automatically verified sighting.',
                    style: textTheme.labelMedium?.copyWith(
                      color: AppColors.deepFjord,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Hero card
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
                  height: 220,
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
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: [
                          StatusBadge(
                            label: '${result.confidencePercent}% Match Confidence',
                            icon: Icons.analytics_outlined,
                            backgroundColor: AppColors.frost,
                          ),
                          StatusBadge(
                            label: species.conservationStatus.label,
                            icon: Icons.shield_outlined,
                            backgroundColor: AppColors.iceBlue.withValues(alpha: 0.45),
                          ),
                        ],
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

          // Primary actions
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _savedToCollection ? null : _saveToCollection,
                  icon: Icon(
                    _savedToCollection
                        ? Icons.check_circle_rounded
                        : Icons.bookmark_add_outlined,
                  ),
                  label: Text(
                    _savedToCollection ? 'Saved' : 'Save to Collection',
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    final query = Uri(queryParameters: {
                      'speciesId': species.id,
                      if (_sampleImageUrl == null && _selectedImagePath != null)
                        'imagePath': _selectedImagePath!,
                    }).query;
                    context.push('/submit-sighting?$query');
                  },
                  icon: const Icon(Icons.add_location_alt_outlined),
                  label: const Text('Submit Sighting'),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => context.push('/species/${species.id}'),
                  child: const Text('View Species Details'),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: TextButton(
                  onPressed: _reportIncorrect,
                  child: const Text('Report Incorrect'),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),

          // Field notes cards
          _InfoSection(
            title: 'Physical Characteristics',
            body: species.physicalCharacteristics,
          ),
          _InfoSection(title: 'Habitat', body: species.habitat),
          _InfoSection(title: 'Diet', body: species.diet),
          _InfoSection(title: 'Distribution', body: species.distribution),
          const SizedBox(height: AppSpacing.sm),
          Text('Interesting Facts', style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          ...species.interestingFacts.map(
            (fact) => Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Icon(
                      Icons.circle,
                      size: 6,
                      color: AppColors.arcticTeal,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(child: Text(fact, style: textTheme.bodyMedium)),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text('Similar Species', style: textTheme.titleMedium),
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
                  '${(alt.confidence * 100).round()}% simulated similarity',
                  style: textTheme.bodySmall,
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

class _InfoSection extends StatelessWidget {
  const _InfoSection({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: AppSpacing.cardPadding,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadii.cardBorderRadius,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(body, style: textTheme.bodyMedium),
        ],
      ),
    );
  }
}
