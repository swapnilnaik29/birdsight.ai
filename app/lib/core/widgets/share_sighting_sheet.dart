import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../models/app_models.dart';
import '../../services/api_client.dart';
import '../../state/app_state.dart';
import '../theme/app_tokens.dart';

/// Opens a preview/confirmation sheet to share a sighting ONLY from an image or
/// audio identification result. Approximate GPS location is required; area name
/// is optional.
Future<void> showShareSightingSheet(
  BuildContext context, {
  required PredictionCandidate candidate,
  required String source, // 'image_ai' or 'audio_ai'
}) async {
  if (candidate.speciesCode == null || !candidate.inCollection) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Only species in the 25-species Birddex can be shared as sightings.',
        ),
      ),
    );
    return;
  }

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppTokens.radiusCardLarge),
      ),
    ),
    builder: (_) => _ShareSightingSheet(
      candidate: candidate,
      source: source,
    ),
  );
}

class _ShareSightingSheet extends ConsumerStatefulWidget {
  const _ShareSightingSheet({
    required this.candidate,
    required this.source,
  });

  final PredictionCandidate candidate;
  final String source;

  @override
  ConsumerState<_ShareSightingSheet> createState() =>
      _ShareSightingSheetState();
}

class _ShareSightingSheetState extends ConsumerState<_ShareSightingSheet> {
  final _locationCtrl = TextEditingController();
  final _habitatCtrl = TextEditingController(text: 'Wetland');
  double? _lat;
  double? _lon;
  bool _locating = false;
  bool _confirmStep = false;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _attachLocation();
  }

  @override
  void dispose() {
    _locationCtrl.dispose();
    _habitatCtrl.dispose();
    super.dispose();
  }

  Future<void> _attachLocation() async {
    setState(() => _locating = true);
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'GPS location is required to share a sighting. Please allow location access.',
            ),
          ),
        );
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 10),
        ),
      );
      if (!mounted) return;
      setState(() {
        _lat = pos.latitude;
        _lon = pos.longitude;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not read GPS location. Tap to retry.')),
      );
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _submit() async {
    if (_lat == null || _lon == null) return;
    setState(() => _submitting = true);
    try {
      final (_, badges) = await ref.read(apiClientProvider).submitSighting(
            speciesCode: widget.candidate.speciesCode!,
            source: widget.source,
            confidence: widget.candidate.confidence,
            locationLabel: _locationCtrl.text.trim(),
            habitatTag: _habitatCtrl.text.trim(),
            latitude: _lat,
            longitude: _lon,
          );
      ref.invalidate(communitySightingsProvider);
      ref.invalidate(profileSummaryProvider);
      if (!mounted) return;
      Navigator.of(context).pop();
      final badgeNote = badges.isNotEmpty
          ? ' Badge unlocked: ${badges.first['title']}!'
          : '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Sighting shared anonymously.$badgeNote'),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = widget.candidate;
    final modeLabel =
        widget.source == 'image_ai' ? 'Identified by photo' : 'Identified by call';
    final hasGps = _lat != null && _lon != null;
    final bottomInset =
        MediaQuery.viewInsetsOf(context).bottom + MediaQuery.paddingOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppTokens.space5,
        AppTokens.space5,
        AppTokens.space5,
        bottomInset + AppTokens.space5,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _confirmStep ? 'Confirm sighting' : 'Share community sighting',
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 4),
            Text(
              '${c.commonName} • $modeLabel',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: AppTokens.space4),
            if (!_confirmStep) ...[
              // Required approximate GPS card
              OutlinedButton.icon(
                onPressed: _locating ? null : _attachLocation,
                style: OutlinedButton.styleFrom(
                  backgroundColor:
                      hasGps ? AppColors.frost : AppColors.buttercreamBg,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTokens.space4,
                    vertical: AppTokens.space3,
                  ),
                ),
                icon: _locating
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        hasGps
                            ? Icons.check_circle_outline_rounded
                            : Icons.my_location_rounded,
                        size: 18,
                      ),
                label: Text(
                  hasGps
                      ? 'Approximate GPS attached (required)'
                      : 'Attach approximate GPS (required)',
                ),
              ),
              const SizedBox(height: AppTokens.space3),
              TextField(
                controller: _locationCtrl,
                decoration: const InputDecoration(
                  labelText: 'General area name (optional)',
                  hintText: 'e.g. Pashan Lake, Pune',
                ),
              ),
              const SizedBox(height: AppTokens.space3),
              TextField(
                controller: _habitatCtrl,
                decoration: const InputDecoration(
                  labelText: 'Habitat tag (optional)',
                  hintText: 'Wetland, Lake, Grassland...',
                ),
              ),
              const SizedBox(height: AppTokens.space4),
              ElevatedButton(
                onPressed: hasGps
                    ? () => setState(() => _confirmStep = true)
                    : null,
                child: const Text('Review & Preview'),
              ),
            ] else ...[
              Container(
                padding: const EdgeInsets.all(AppTokens.space4),
                decoration: BoxDecoration(
                  color: c.sensitive
                      ? AppColors.softCoralBg
                      : AppColors.frostLight,
                  borderRadius: BorderRadius.circular(AppTokens.radiusMedium),
                ),
                child: Text(
                  c.sensitive
                      ? 'Sensitive species: exact coordinates are suppressed and public visibility is delayed by 24 hours to protect wildlife.'
                      : 'Your identity stays anonymous. Your GPS location is shown on the Explore map so others can navigate there.',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: AppColors.deepFjord),
                ),
              ),
              const SizedBox(height: AppTokens.space4),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _submitting
                          ? null
                          : () => setState(() => _confirmStep = false),
                      child: const Text('Back'),
                    ),
                  ),
                  const SizedBox(width: AppTokens.space3),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _submitting ? null : _submit,
                      child: Text(
                        _submitting ? 'Sharing...' : 'Share anonymously',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
