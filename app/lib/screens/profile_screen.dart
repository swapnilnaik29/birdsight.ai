import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_tokens.dart';
import '../core/widgets/common_widgets.dart';
import '../models/app_models.dart';
import '../services/api_client.dart';
import '../state/app_state.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _showEditNameDialog(
    BuildContext context,
    WidgetRef ref,
    String currentName,
  ) async {
    final controller = TextEditingController(text: currentName);
    final formKey = GlobalKey<FormState>();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.radiusCard),
        ),
        title: const Text('Edit display name'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Display name',
              hintText: 'Enter your name',
            ),
            validator: (v) {
              if (v == null || v.trim().length < 2) {
                return 'Enter at least 2 characters.';
              }
              if (v.trim().length > 60) {
                return 'Maximum 60 characters.';
              }
              return null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              try {
                final updated = await ref
                    .read(apiClientProvider)
                    .updateDisplayName(controller.text.trim());
                ref.read(authProvider.notifier).updateUser(updated);
                ref.invalidate(profileSummaryProvider);
                if (ctx.mounted) Navigator.of(ctx).pop();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Display name updated.')),
                  );
                }
              } on ApiException catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(e.message)),
                  );
                }
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(profileSummaryProvider);
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: AppColors.glacier,
      appBar: AppBar(
        title: const Text('Profile & Badges'),
        actions: [
          IconButton(
            tooltip: 'Log out',
            onPressed: () => ref.read(authProvider.notifier).logout(),
            icon: const Icon(Icons.logout_rounded, color: AppColors.deepFjord),
          ),
        ],
      ),
      body: profileAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.arcticTeal),
        ),
        error: (err, _) => Padding(
          padding: const EdgeInsets.all(AppTokens.space5),
          child: ErrorStateCard(
            message: err.toString(),
            onRetry: () => ref.invalidate(profileSummaryProvider),
          ),
        ),
        data: (profile) => RefreshIndicator(
          color: AppColors.arcticTeal,
          onRefresh: () async => ref.invalidate(profileSummaryProvider),
          child: ListView(
            padding: const EdgeInsets.all(AppTokens.space5),
            children: [
              // User header card
              Container(
                padding: const EdgeInsets.all(AppTokens.space5),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(AppTokens.radiusCard),
                  border: Border.all(color: AppColors.border),
                  boxShadow: AppTokens.subtleShadow,
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: AppColors.frost,
                      child: Text(
                        profile.user.displayName.isNotEmpty
                            ? profile.user.displayName[0].toUpperCase()
                            : 'B',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: AppColors.arcticTealDark,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppTokens.space4),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(profile.user.displayName,
                              style: theme.textTheme.titleLarge),
                          Text(profile.user.email,
                              style: theme.textTheme.bodySmall),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Edit name',
                      onPressed: () => _showEditNameDialog(
                        context,
                        ref,
                        profile.user.displayName,
                      ),
                      icon: const Icon(Icons.edit_outlined,
                          color: AppColors.arcticTealDark),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppTokens.space4),
              // Stats row
              Row(
                children: [
                  Expanded(
                    child: _StatTile(
                      label: 'Birddex',
                      value:
                          '${profile.birddexDiscovered}/${profile.birddexTotal}',
                    ),
                  ),
                  const SizedBox(width: AppTokens.space3),
                  Expanded(
                    child: _StatTile(
                      label: 'Sightings',
                      value: '${profile.sightingsSubmitted}',
                    ),
                  ),
                  const SizedBox(width: AppTokens.space3),
                  Expanded(
                    child: _StatTile(
                      label: 'Badges',
                      value: '${profile.badgesEarned}/${profile.badgesTotal}',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.space6),
              SectionHeader(
                title: 'Field Badges',
                subtitle: 'Earned through mindful birdwatching activity',
              ),
              const SizedBox(height: AppTokens.space3),
              ...profile.badges.map(
                (b) => Padding(
                  padding: const EdgeInsets.only(bottom: AppTokens.space3),
                  child: _BadgeCard(badge: b),
                ),
              ),
              const SizedBox(height: AppTokens.space5),
              OutlinedButton.icon(
                onPressed: () => ref.read(authProvider.notifier).logout(),
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: const Text('Log Out'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppTokens.space4),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppTokens.radiusCard),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Text(value, style: theme.textTheme.titleLarge),
          const SizedBox(height: 2),
          Text(label, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _BadgeCard extends StatelessWidget {
  const _BadgeCard({required this.badge});

  final BadgeRecord badge;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = badge.threshold > 0
        ? (badge.currentValue / badge.threshold).clamp(0.0, 1.0)
        : 0.0;

    return Container(
      padding: const EdgeInsets.all(AppTokens.space4),
      decoration: BoxDecoration(
        color: badge.earned ? AppColors.buttercreamBg : AppColors.white,
        borderRadius: BorderRadius.circular(AppTokens.radiusCard),
        border: Border.all(
          color: badge.earned ? AppColors.buttercream : AppColors.border,
          width: badge.earned ? 1.5 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: badge.earned ? AppColors.buttercream : AppColors.frost,
              shape: BoxShape.circle,
            ),
            child: Icon(
              birdIconForKey(badge.iconKey),
              color: badge.earned ? AppColors.deepFjord : AppColors.slate,
              size: 24,
            ),
          ),
          const SizedBox(width: AppTokens.space3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child:
                          Text(badge.title, style: theme.textTheme.titleSmall),
                    ),
                    Text(
                      badge.earned
                          ? 'Earned'
                          : '${badge.currentValue}/${badge.threshold}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: badge.earned
                            ? AppColors.arcticTealDark
                            : AppColors.slate,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(badge.description, style: theme.textTheme.bodySmall),
                if (!badge.earned) ...[
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppTokens.radiusPill),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 5,
                      backgroundColor: AppColors.frost,
                      valueColor: const AlwaysStoppedAnimation(
                        AppColors.arcticTeal,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
