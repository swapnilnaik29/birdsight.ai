import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/bird_photo.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../data/models/bird_sighting.dart';
import '../../../data/models/bird_species.dart';
import '../../../data/models/user_profile.dart';
import '../../../services/permissions/permission_service.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  Map<AppPermissionType, AppPermissionStatus> _permStatuses = {};

  @override
  void initState() {
    super.initState();
    _refreshPermissions();
  }

  Future<void> _refreshPermissions() async {
    final service = ref.read(permissionServiceProvider);
    final cam = await service.check(AppPermissionType.camera);
    final mic = await service.check(AppPermissionType.microphone);
    final loc = await service.check(AppPermissionType.location);
    if (!mounted) return;
    setState(() {
      _permStatuses = {
        AppPermissionType.camera: cam,
        AppPermissionType.microphone: mic,
        AppPermissionType.location: loc,
      };
    });
  }

  Future<void> _editProfileDialog(UserProfile profile) async {
    final nameController = TextEditingController(text: profile.username);
    final bioController = TextEditingController(text: profile.bio);

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit Profile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(labelText: 'Username'),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: bioController,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Field Bio'),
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
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (saved == true) {
      await ref.read(userProfileProvider.notifier).updateProfile(
            profile.copyWith(
              username: nameController.text.trim().isEmpty
                  ? profile.username
                  : nameController.text.trim(),
              bio: bioController.text.trim(),
            ),
          );
    }
    nameController.dispose();
    bioController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final profile = ref.watch(userProfileProvider);
    final collection = ref.watch(collectionProvider);
    final allSpecies = ref.watch(allSpeciesProvider);
    final sightings = ref.watch(sightingsProvider);
    final achievements = ref.watch(achievementsProvider);

    final userSightings = sightings
        .where((s) => s.source == SightingSource.userSubmission)
        .toList();
    final savedBirds = profile.savedSpeciesIds
        .map((id) => allSpecies.where((s) => s.id == id).firstOrNull)
        .whereType<BirdSpecies>()
        .toList();
    final unlockedAchievements =
        achievements.where((a) => a.isUnlocked).toList();

    return Scaffold(
      backgroundColor: AppColors.glacier,
      appBar: AppBar(
        title: const Text('Profile & Settings'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
        actions: [
          IconButton(
            tooltip: 'Edit Profile',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => _editProfileDialog(profile),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: AppSpacing.screenPadding,
          children: [
            // Profile Header
            Container(
              padding: AppSpacing.cardPaddingLarge,
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: AppRadii.cardLargeBorderRadius,
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 36,
                    backgroundColor: AppColors.frost,
                    child: Text(
                      profile.username.isNotEmpty
                          ? profile.username[0].toUpperCase()
                          : 'B',
                      style: textTheme.displayMedium?.copyWith(
                        color: AppColors.arcticTeal,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(profile.username, style: textTheme.headlineMedium),
                  const SizedBox(height: 4),
                  Text(
                    profile.bio,
                    style: textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _MiniStat(
                        label: 'Collected',
                        value: '${collection.length}/${allSpecies.length}',
                      ),
                      _MiniStat(
                        label: 'Sightings',
                        value: '${userSightings.length}',
                      ),
                      _MiniStat(
                        label: 'Badges',
                        value: '${unlockedAchievements.length}',
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // Saved Birds
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Saved Birds', style: textTheme.titleLarge),
                Text('${savedBirds.length}', style: textTheme.bodySmall),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            if (savedBirds.isEmpty)
              Container(
                padding: AppSpacing.cardPadding,
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: AppRadii.cardBorderRadius,
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  'Bookmark any bird in the field guide to keep quick notes here.',
                  style: textTheme.bodySmall,
                ),
              )
            else
              SizedBox(
                height: 112,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: savedBirds.length,
                  separatorBuilder: (_, __) =>
                      const SizedBox(width: AppSpacing.sm),
                  itemBuilder: (context, index) {
                    final bird = savedBirds[index];
                    return GestureDetector(
                      onTap: () => context.push('/species/${bird.id}'),
                      child: Container(
                        width: 140,
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: AppRadii.cardBorderRadius,
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            BirdPhoto(
                              imageUrl: bird.imageUrl,
                              height: 70,
                              width: 140,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(AppRadii.card),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 6,
                              ),
                              child: Text(
                                bird.commonName,
                                style: textTheme.labelMedium?.copyWith(
                                  color: AppColors.deepFjord,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            const SizedBox(height: AppSpacing.lg),

            // Submitted Sightings
            Text('Your Submitted Sightings', style: textTheme.titleLarge),
            const SizedBox(height: AppSpacing.sm),
            if (userSightings.isEmpty)
              Container(
                padding: AppSpacing.cardPadding,
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: AppRadii.cardBorderRadius,
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'No sightings submitted yet.',
                        style: textTheme.bodySmall,
                      ),
                    ),
                    TextButton(
                      onPressed: () => context.push('/submit-sighting'),
                      child: const Text('Submit One'),
                    ),
                  ],
                ),
              )
            else
              ...userSightings.map(
                (s) => Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: ListTile(
                    tileColor: AppColors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadii.cardBorderRadius,
                      side: const BorderSide(color: AppColors.border),
                    ),
                    title: Text(s.speciesCommonName),
                    subtitle: Text(
                      '${s.locationName} • ${DateFormat('MMM d').format(s.sightedAt)}',
                    ),
                    trailing: StatusBadge(
                      label: s.verificationStatus.label,
                      icon: Icons.schedule_rounded,
                      backgroundColor: AppColors.buttercream,
                    ),
                  ),
                ),
              ),
            const SizedBox(height: AppSpacing.lg),

            // Privacy & Preferences
            Text('Preferences & Privacy', style: textTheme.titleLarge),
            const SizedBox(height: AppSpacing.sm),
            Container(
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: AppRadii.cardBorderRadius,
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text('Seasonal Alerts & Reminders'),
                    subtitle: const Text('Winter migration & sanctuary updates'),
                    value: profile.notificationsEnabled,
                    activeTrackColor: AppColors.arcticTeal,
                    onChanged: (val) => ref
                        .read(userProfileProvider.notifier)
                        .updateProfile(
                          profile.copyWith(notificationsEnabled: val),
                        ),
                  ),
                  const Divider(),
                  SwitchListTile(
                    title: const Text('Display Public Discovery Stats'),
                    subtitle: const Text(
                      'Share collection count on community summaries',
                    ),
                    value: profile.showPublicStats,
                    activeTrackColor: AppColors.arcticTeal,
                    onChanged: (val) => ref
                        .read(userProfileProvider.notifier)
                        .updateProfile(profile.copyWith(showPublicStats: val)),
                  ),
                  const Divider(),
                  SwitchListTile(
                    title: const Text('Display Username on Public Sightings'),
                    subtitle: const Text(
                      'Sensitive species always remain anonymous',
                    ),
                    value: profile.showPublicSightings,
                    activeTrackColor: AppColors.arcticTeal,
                    onChanged: (val) => ref
                        .read(userProfileProvider.notifier)
                        .updateProfile(
                          profile.copyWith(showPublicSightings: val),
                        ),
                  ),
                  const Divider(),
                  ListTile(
                    title: const Text('Location Precision'),
                    subtitle: Text(profile.locationPrecision.label),
                    trailing: DropdownButton<LocationPrecision>(
                      value: profile.locationPrecision,
                      underline: const SizedBox.shrink(),
                      items: LocationPrecision.values
                          .map(
                            (p) => DropdownMenuItem(
                              value: p,
                              child: Text(
                                p == LocationPrecision.approximate
                                    ? 'Approximate'
                                    : 'Sanctuary',
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          ref
                              .read(userProfileProvider.notifier)
                              .updateProfile(
                                profile.copyWith(locationPrecision: val),
                              );
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // Permissions Info
            Text('Device Permissions', style: textTheme.titleLarge),
            const SizedBox(height: AppSpacing.sm),
            Container(
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: AppRadii.cardBorderRadius,
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: AppPermissionType.values.map((type) {
                  final status = _permStatuses[type];
                  final granted = status == AppPermissionStatus.granted;
                  return ListTile(
                    title: Text(type.title),
                    subtitle: Text(type.rationale),
                    trailing: TextButton(
                      onPressed: () async {
                        if (granted) {
                          await ref
                              .read(permissionServiceProvider)
                              .openSettings();
                        } else {
                          await ref
                              .read(permissionServiceProvider)
                              .request(type);
                          await _refreshPermissions();
                        }
                      },
                      child: Text(granted ? 'Granted' : 'Allow'),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // About
            Container(
              padding: AppSpacing.cardPadding,
              decoration: BoxDecoration(
                color: AppColors.frost,
                borderRadius: AppRadii.cardBorderRadius,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('About birdsight.ai', style: textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    'An AI-powered winter birdwatching companion for Indian wetlands and sanctuaries. Version 1.0.0+1 (Offline Mock Mode).',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.deepFjord,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  TextButton(
                    onPressed: () => ref
                        .read(onboardingCompleteProvider.notifier)
                        .resetOnboarding(),
                    child: const Text('Replay Onboarding'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      children: [
        Text(value, style: textTheme.titleLarge),
        Text(label, style: textTheme.bodySmall),
      ],
    );
  }
}
