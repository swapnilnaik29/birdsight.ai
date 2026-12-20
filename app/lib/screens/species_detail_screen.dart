import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_tokens.dart';
import '../core/widgets/common_widgets.dart';
import '../models/app_models.dart';
import '../state/app_state.dart';

class SpeciesDetailScreen extends ConsumerWidget {
  const SpeciesDetailScreen({super.key, required this.species});

  final SpeciesEntry species;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = species;
    final baseUrl = ref.watch(apiBaseUrlProvider);
    final theme = Theme.of(context);
    final idx = '#${(s.modelIndex + 1).toString().padLeft(2, '0')}';

    return Scaffold(
      backgroundColor: AppColors.glacier,
      appBar: AppBar(title: Text('$idx • ${s.commonName}')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            AppTokens.space5,
            AppTokens.space4,
            AppTokens.space5,
            AppTokens.space6 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            SpeciesVisualTile(
              commonName: s.commonName,
              imageUrl: s.resolvedImageUrl(baseUrl),
              discovered: s.discovered,
              sensitive: s.sensitive,
              height: 220,
              borderRadius: AppTokens.radiusCardLarge,
            ),
            const SizedBox(height: AppTokens.space4),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                s.discovered
                    ? StatusPill.confident('Discovered')
                    : const StatusPill(
                        label: 'Not yet discovered',
                        icon: Icons.eco_outlined,
                        backgroundColor: AppColors.frostLight,
                      ),
                StatusPill.audioOnly(s.audioSupported),
                if (s.sensitive)
                  StatusPill.sensitive('Sensitive — locations protected'),
              ],
            ),
            const SizedBox(height: AppTokens.space4),
            Text(s.commonName, style: theme.textTheme.displaySmall),
            Text(
              s.scientificName,
              style: theme.textTheme.titleMedium?.copyWith(
                color: AppColors.slate,
                fontStyle: FontStyle.italic,
              ),
            ),
            const SizedBox(height: AppTokens.space5),
            _InfoBlock(
              title: 'About this bird',
              body: s.description,
              icon: Icons.menu_book_outlined,
            ),
            const SizedBox(height: AppTokens.space3),
            _InfoBlock(
              title: 'Habitat & where to look',
              body: s.habitat,
              icon: Icons.park_outlined,
            ),
            if (s.origin.isNotEmpty) ...[
              const SizedBox(height: AppTokens.space3),
              _InfoBlock(
                title: 'Origin',
                body: s.origin,
                icon: Icons.public_rounded,
              ),
            ],
            if (s.migration.isNotEmpty) ...[
              const SizedBox(height: AppTokens.space3),
              _InfoBlock(
                title: 'Migration',
                body: s.migration,
                icon: Icons.flight_takeoff_rounded,
              ),
            ],
            const SizedBox(height: AppTokens.space3),
            _InfoBlock(
              title: 'How to discover it',
              body: s.audioSupported
                  ? 'You can discover this bird by capturing a clear photo or recording its call in Hear Mode.'
                  : 'You can discover this bird by capturing a clear photo using the camera.',
              icon: Icons.tips_and_updates_outlined,
            ),
            if (!s.discovered) ...[
              const SizedBox(height: AppTokens.space5),
              Container(
                padding: const EdgeInsets.all(AppTokens.space4),
                decoration: BoxDecoration(
                  color: AppColors.frost,
                  borderRadius: BorderRadius.circular(AppTokens.radiusCard),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Ready to discover it?',
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Species unlock in your Birddex when identified from a real photo or bird call.',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: AppTokens.space3),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        ElevatedButton.icon(
                          onPressed: () {
                            ref.read(activeTabProvider.notifier).state = 1;
                            Navigator.of(context).popUntil((r) => r.isFirst);
                          },
                          icon: const Icon(Icons.photo_camera_outlined, size: 18),
                          label: const Text('Identify Photo'),
                        ),
                        if (s.audioSupported)
                          OutlinedButton.icon(
                            onPressed: () {
                              ref.read(activeTabProvider.notifier).state = 2;
                              Navigator.of(context).popUntil((r) => r.isFirst);
                            },
                            icon: const Icon(Icons.graphic_eq_rounded, size: 18),
                            label: const Text('Listen'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _InfoBlock extends StatelessWidget {
  const _InfoBlock({
    required this.title,
    required this.body,
    required this.icon,
  });

  final String title;
  final String body;
  final IconData icon;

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
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.arcticTealDark, size: 20),
          const SizedBox(width: AppTokens.space3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleSmall),
                const SizedBox(height: 4),
                Text(body, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
