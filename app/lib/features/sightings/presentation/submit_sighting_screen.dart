import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/bird_photo.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../data/models/bird_sighting.dart';
import '../../../services/permissions/permission_service.dart';

class SubmitSightingScreen extends ConsumerStatefulWidget {
  const SubmitSightingScreen({
    super.key,
    this.initialSpeciesId,
    this.initialImagePath,
  });

  final String? initialSpeciesId;
  final String? initialImagePath;

  @override
  ConsumerState<SubmitSightingScreen> createState() =>
      _SubmitSightingScreenState();
}

class _SubmitSightingScreenState extends ConsumerState<SubmitSightingScreen> {
  final TextEditingController _notesController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  late String _selectedSpeciesId;
  String? _localImagePath;
  late BirdingHotspot _selectedHotspot;
  DateTime _sightedAt = DateTime.now();
  bool _isSubmitting = false;
  BirdSighting? _submittedSighting;

  @override
  void initState() {
    super.initState();
    final allSpecies = ref.read(allSpeciesProvider);
    final hotspots = ref.read(sightingRepositoryProvider).getHotspots();
    _selectedSpeciesId = widget.initialSpeciesId ?? allSpecies.first.id;
    _localImagePath = widget.initialImagePath;
    _selectedHotspot = hotspots.first;
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    try {
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (file != null && mounted) {
        setState(() => _localImagePath = file.path);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Photo picker unavailable on this device.')),
        );
      }
    }
  }

  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _sightedAt,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now(),
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_sightedAt),
    );
    if (time == null || !mounted) return;

    setState(() {
      _sightedAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  Future<void> _requestLocationHint() async {
    final status = await ref
        .read(permissionServiceProvider)
        .request(AppPermissionType.location);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          status == AppPermissionStatus.granted
              ? 'Location access granted. Coordinates remain approximate for wildlife safety.'
              : 'Location permission declined. You can still select a sanctuary below.',
        ),
        backgroundColor: AppColors.deepFjord,
      ),
    );
  }

  Future<void> _submit() async {
    setState(() => _isSubmitting = true);
    final species = ref.read(speciesRepositoryProvider).getById(_selectedSpeciesId)!;
    final profile = ref.read(userProfileProvider);

    final sighting = BirdSighting(
      id: 'user_${const Uuid().v4()}',
      speciesId: species.id,
      speciesCommonName: species.commonName,
      speciesScientificName: species.scientificName,
      imageUrl: species.imageUrl,
      localImagePath: _localImagePath,
      approximateLatitude: _selectedHotspot.latitude,
      approximateLongitude: _selectedHotspot.longitude,
      locationName: _selectedHotspot.name,
      regionName: _selectedHotspot.state,
      sightedAt: _sightedAt,
      verificationStatus: VerificationStatus.pendingVerification,
      notes: _notesController.text.trim(),
      isSensitiveSpecies: species.isSensitive,
      observerLabel: profile.showPublicSightings ? profile.username : null,
      source: SightingSource.userSubmission,
    );

    final saved = await ref
        .read(sightingsProvider.notifier)
        .submitSighting(sighting);

    if (!mounted) return;
    setState(() {
      _isSubmitting = false;
      _submittedSighting = saved;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_submittedSighting != null) {
      return _buildConfirmationScreen(context, _submittedSighting!);
    }

    final textTheme = Theme.of(context).textTheme;
    final allSpecies = ref.watch(allSpeciesProvider);
    final hotspots = ref.watch(sightingRepositoryProvider).getHotspots();
    final selectedSpecies =
        allSpecies.firstWhere((s) => s.id == _selectedSpeciesId);

    return Scaffold(
      backgroundColor: AppColors.glacier,
      appBar: AppBar(
        title: const Text('Submit Sighting'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppSpacing.screenPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Species selector
              Text('1. Bird Species', style: textTheme.titleMedium),
              const SizedBox(height: AppSpacing.xs),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: AppRadii.buttonBorderRadius,
                  border: Border.all(color: AppColors.border),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedSpeciesId,
                    isExpanded: true,
                    items: allSpecies
                        .map(
                          (s) => DropdownMenuItem(
                            value: s.id,
                            child: Text('${s.commonName} (${s.scientificName})'),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => _selectedSpeciesId = val);
                      }
                    },
                  ),
                ),
              ),
              if (selectedSpecies.isSensitive) ...[
                const SizedBox(height: AppSpacing.xs),
                Container(
                  padding: AppSpacing.cardPadding,
                  decoration: BoxDecoration(
                    color: AppColors.mistLavender.withValues(alpha: 0.25),
                    borderRadius: AppRadii.cardBorderRadius,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.shield_outlined,
                        color: AppColors.deepFjord,
                        size: 18,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          'Sensitive species: coordinates will be automatically generalized and your identity hidden.',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.deepFjord,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),

              // Photograph
              Text('2. Observation Photo (Optional)', style: textTheme.titleMedium),
              const SizedBox(height: AppSpacing.xs),
              Container(
                padding: AppSpacing.cardPadding,
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: AppRadii.cardBorderRadius,
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    BirdPhoto(
                      imageUrl: selectedSpecies.imageUrl,
                      localPath: _localImagePath,
                      width: 72,
                      height: 72,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _localImagePath != null
                                ? 'Custom photo attached'
                                : 'Using reference species photo',
                            style: textTheme.labelLarge,
                          ),
                          const SizedBox(height: 6),
                          OutlinedButton.icon(
                            onPressed: _pickPhoto,
                            icon: const Icon(Icons.upload_rounded, size: 18),
                            label: const Text('Choose Photo'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Location selector
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('3. Wetland / Sanctuary', style: textTheme.titleMedium),
                  TextButton.icon(
                    onPressed: _requestLocationHint,
                    icon: const Icon(Icons.my_location_rounded, size: 16),
                    label: const Text('Use GPS'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: AppRadii.buttonBorderRadius,
                  border: Border.all(color: AppColors.border),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<BirdingHotspot>(
                    value: _selectedHotspot,
                    isExpanded: true,
                    items: hotspots
                        .map(
                          (h) => DropdownMenuItem(
                            value: h,
                            child: Text('${h.name}, ${h.state}'),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => _selectedHotspot = val);
                      }
                    },
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Date & Time
              Text('4. Observation Date & Time', style: textTheme.titleMedium),
              const SizedBox(height: AppSpacing.xs),
              ListTile(
                tileColor: AppColors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadii.buttonBorderRadius,
                  side: const BorderSide(color: AppColors.border),
                ),
                leading: const Icon(
                  Icons.calendar_today_rounded,
                  color: AppColors.arcticTeal,
                ),
                title: Text(
                  DateFormat('EEE, MMM d, yyyy • h:mm a').format(_sightedAt),
                ),
                trailing: const Text('Change'),
                onTap: _pickDateTime,
              ),
              const SizedBox(height: AppSpacing.lg),

              // Notes
              Text('5. Field Notes (Optional)', style: textTheme.titleMedium),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: _notesController,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText:
                      'Flock size, behavior, plumage notes, or weather conditions...',
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isSubmitting ? null : _submit,
                  icon: _isSubmitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.white,
                          ),
                        )
                      : const Icon(Icons.check_rounded),
                  label: Text(
                    _isSubmitting ? 'Submitting...' : 'Submit Sighting',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildConfirmationScreen(
    BuildContext context,
    BirdSighting sighting,
  ) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.glacier,
      body: SafeArea(
        child: Padding(
          padding: AppSpacing.cardPaddingLarge,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: const BoxDecoration(
                  color: AppColors.frost,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_circle_rounded,
                  color: AppColors.arcticTeal,
                  size: 40,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                'Sighting Recorded',
                style: textTheme.headlineLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                '${sighting.speciesCommonName} at ${sighting.locationName}',
                style: textTheme.titleMedium?.copyWith(color: AppColors.slate),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.md),
              StatusBadge(
                label: sighting.verificationStatus.label,
                icon: Icons.schedule_rounded,
                backgroundColor: AppColors.buttercream,
              ),
              const SizedBox(height: AppSpacing.md),
              Container(
                padding: AppSpacing.cardPadding,
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: AppRadii.cardBorderRadius,
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  'Saved locally on your device. Approximate coordinates are used for community safety, and sightings start as Pending Verification until reviewed.',
                  style: textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    context.go('/map');
                  },
                  child: const Text('View on Sightings Map'),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => context.pop(),
                  child: const Text('Done'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
