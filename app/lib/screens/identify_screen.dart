import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../core/theme/app_tokens.dart';
import '../core/widgets/common_widgets.dart';
import '../core/widgets/share_sighting_sheet.dart';
import '../models/app_models.dart';
import '../services/api_client.dart';
import '../state/app_state.dart';
import 'in_app_camera_screen.dart';

class IdentifyScreen extends ConsumerStatefulWidget {
  const IdentifyScreen({super.key});

  @override
  ConsumerState<IdentifyScreen> createState() => _IdentifyScreenState();
}

class _IdentifyScreenState extends ConsumerState<IdentifyScreen> {
  final ImagePicker _picker = ImagePicker();
  XFile? _pickedFile;
  bool _isAnalyzing = false;
  bool _saving = false;
  String? _error;
  IdentificationResponse? _result;

  Future<void> _openInAppCamera() async {
    final path = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const InAppCameraScreen()),
    );
    if (path == null || !mounted) return;
    setState(() {
      _pickedFile = XFile(path);
      _result = null;
      _error = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Photo captured and saved to your Gallery.'),
      ),
    );
  }

  Future<void> _pickImage(ImageSource source) async {
    if (source == ImageSource.camera) {
      await _openInAppCamera();
      return;
    }
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 90,
      );
      if (file == null) return;
      setState(() {
        _pickedFile = file;
        _result = null;
        _error = null;
      });
    } catch (e) {
      setState(() {
        _error = 'Gallery permission denied or unavailable: $e';
      });
    }
  }

  Future<void> _analyze() async {
    final file = _pickedFile;
    if (file == null) return;
    setState(() {
      _isAnalyzing = true;
      _error = null;
      _result = null;
    });
    try {
      final res = await ref.read(apiClientProvider).identifyImage(file.path);
      if (!mounted) return;
      setState(() {
        _result = res;
        _isAnalyzing = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isAnalyzing = false;
      });
    }
  }

  Future<void> _saveToBirddex(PredictionCandidate candidate) async {
    final code = candidate.speciesCode;
    if (code == null) return;
    setState(() => _saving = true);
    try {
      final newBadges = await ref.read(apiClientProvider).addDiscovery(
            speciesCode: code,
            source: 'image',
            confidence: candidate.confidence,
          );
      ref.invalidate(speciesCatalogProvider);
      ref.invalidate(profileSummaryProvider);
      if (!mounted) return;
      final badgeNote = newBadges.isNotEmpty
          ? ' Badge unlocked: ${newBadges.first['title']}!'
          : '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Saved ${candidate.commonName} to Birddex.$badgeNote'),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final animDur = AppTokens.motionDuration(context, AppTokens.animMedium);

    return Scaffold(
      backgroundColor: AppColors.glacier,
      appBar: AppBar(title: const Text('Identify Bird')),
      body: ListView(
        padding: const EdgeInsets.all(AppTokens.space5),
        children: [
          Text(
            'Photograph a bird or choose from your gallery. AI predictions are never automatically posted publicly.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppTokens.space4),
          // Preview frame
          Container(
            height: 240,
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(AppTokens.radiusCardLarge),
              border: Border.all(color: AppColors.border),
              boxShadow: AppTokens.subtleShadow,
            ),
            child: _pickedFile == null
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(AppTokens.space4),
                          decoration: const BoxDecoration(
                            color: AppColors.frost,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.photo_camera_outlined,
                            size: 36,
                            color: AppColors.arcticTealDark,
                          ),
                        ),
                        const SizedBox(height: AppTokens.space3),
                        Text('No photo selected',
                            style: theme.textTheme.titleSmall),
                        const SizedBox(height: 4),
                        Text(
                          'Take a clear shot or pick a saved image.',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  )
                : ClipRRect(
                    borderRadius:
                        BorderRadius.circular(AppTokens.radiusCardLarge - 1),
                    child: Image.file(
                      File(_pickedFile!.path),
                      fit: BoxFit.cover,
                      width: double.infinity,
                    ),
                  ),
          ),
          const SizedBox(height: AppTokens.space4),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed:
                      _isAnalyzing ? null : () => _pickImage(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera_outlined, size: 18),
                  label: const Text('Camera'),
                ),
              ),
              const SizedBox(width: AppTokens.space3),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _isAnalyzing
                      ? null
                      : () => _pickImage(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: const Text('Gallery'),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space3),
          ElevatedButton.icon(
            onPressed: (_pickedFile == null || _isAnalyzing) ? null : _analyze,
            icon: _isAnalyzing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.white,
                    ),
                  )
                : const Icon(Icons.auto_awesome_rounded, size: 18),
            label: Text(_isAnalyzing ? 'Analyzing photo...' : 'Identify Species'),
          ),
          const SizedBox(height: AppTokens.space5),
          if (_error != null) ErrorStateCard(message: _error!, onRetry: _analyze),
          AnimatedSwitcher(
            duration: animDur,
            child: _result == null
                ? const SizedBox.shrink()
                : _buildResultCard(context, _result!),
          ),
        ],
      ),
    );
  }

  Widget _buildResultCard(BuildContext context, IdentificationResponse res) {
    final theme = Theme.of(context);
    final baseUrl = ref.watch(apiBaseUrlProvider);
    final speciesList =
        ref.watch(speciesCatalogProvider).valueOrNull?.$3 ?? const <SpeciesEntry>[];
    final top1 = res.top1;

    if (top1 == null ||
        res.status == 'no_detection' ||
        !top1.inCollection ||
        top1.speciesCode == null) {
      return EmptyStateCard(
        icon: Icons.help_outline_rounded,
        title: 'No matching Birddex bird',
        message: res.message ??
            'No supported Birddex species matched this photo. Try a clearer angle.',
      );
    }

    final speciesInfo = speciesList
        .cast<SpeciesEntry?>()
        .firstWhere((s) => s?.speciesCode == top1.speciesCode, orElse: () => null);
    final resolvedImg =
        top1.resolvedImageUrl(baseUrl) ?? speciesInfo?.resolvedImageUrl(baseUrl);
    final isConfident = res.status == 'confident';

    return Container(
      key: ValueKey(top1.commonName),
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
          SpeciesVisualTile(
            commonName: top1.commonName,
            imageUrl: resolvedImg,
            discovered: speciesInfo?.discovered ?? true,
            sensitive: top1.sensitive,
            height: 200,
            borderRadius: AppTokens.radiusCard,
          ),
          const SizedBox(height: AppTokens.space3),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              isConfident
                  ? StatusPill.confident('Identified')
                  : StatusPill.possible('Possible match'),
              if (top1.sensitive) StatusPill.sensitive(),
            ],
          ),
          const SizedBox(height: AppTokens.space3),
          Text(top1.commonName, style: theme.textTheme.headlineSmall),
          Text(
            top1.scientificName,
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
                  Text(speciesInfo.description, style: theme.textTheme.bodySmall),
                  const SizedBox(height: 6),
                  Text(
                    'Habitat: ${speciesInfo.habitat}',
                    style: theme.textTheme.labelSmall,
                  ),
                ],
              ),
            ),
          ],
          if (res.message != null) ...[
            const SizedBox(height: AppTokens.space2),
            Text(res.message!, style: theme.textTheme.bodySmall),
          ],
          const SizedBox(height: AppTokens.space4),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _saving ? null : () => _saveToBirddex(top1),
                  icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                  label: Text(_saving ? 'Saving...' : 'Save to Birddex'),
                ),
              ),
              const SizedBox(width: AppTokens.space3),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => showShareSightingSheet(
                    context,
                    candidate: top1,
                    source: 'image_ai',
                  ),
                  icon: const Icon(Icons.add_location_alt_outlined, size: 18),
                  label: const Text('Share Sighting'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
