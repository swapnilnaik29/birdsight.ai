import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/app_state.dart';
import '../theme/app_tokens.dart';

/// Rounded line icon mapping for birdsight.ai badge & feature motifs.
/// Uses birding/nature imagery exclusively (feather, wing, wave, binoculars, leaf).
IconData birdIconForKey(String key) {
  switch (key) {
    case 'feather':
      return Icons.eco_rounded;
    case 'wing':
      return Icons.air_rounded;
    case 'water':
      return Icons.water_rounded;
    case 'sound_wave':
      return Icons.graphic_eq_rounded;
    case 'binoculars':
      return Icons.visibility_rounded;
    case 'leaf':
      return Icons.spa_rounded;
    case 'compass':
      return Icons.explore_rounded;
    default:
      return Icons.flutter_dash_rounded;
  }
}

/// Accessible status pill that always pairs an icon with text (never color alone).
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.icon,
    this.backgroundColor = AppColors.frost,
    this.foregroundColor = AppColors.deepFjord,
  });

  final String label;
  final IconData icon;
  final Color backgroundColor;
  final Color foregroundColor;

  factory StatusPill.confident(String label) => StatusPill(
        label: label,
        icon: Icons.check_circle_outline_rounded,
        backgroundColor: AppColors.frost,
        foregroundColor: AppColors.arcticTealDark,
      );

  factory StatusPill.possible(String label) => StatusPill(
        label: label,
        icon: Icons.help_outline_rounded,
        backgroundColor: AppColors.buttercreamBg,
        foregroundColor: AppColors.deepFjord,
      );

  factory StatusPill.sensitive([String label = 'Sensitive species']) =>
      StatusPill(
        label: label,
        icon: Icons.shield_outlined,
        backgroundColor: AppColors.softCoralBg,
        foregroundColor: AppColors.deepFjord,
      );

  factory StatusPill.audioOnly(bool supported) => StatusPill(
        label: supported ? 'Photo + Call' : 'Photo only',
        icon: supported ? Icons.graphic_eq_rounded : Icons.photo_camera_outlined,
        backgroundColor: supported ? AppColors.frostLight : AppColors.buttercreamBg,
        foregroundColor: AppColors.deepFjord,
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(AppTokens.radiusPill),
        border: Border.all(
          color: foregroundColor.withValues(alpha: 0.16),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: foregroundColor),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: foregroundColor,
                    fontSize: 11.5,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Consistent section heading with optional trailing action.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleLarge),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
              ],
            ],
          ),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(
            onPressed: onAction,
            child: Text(actionLabel!),
          ),
      ],
    );
  }
}

/// Clean placeholder/photo tile for species cards when real photos are pending.
class SpeciesVisualTile extends StatelessWidget {
  const SpeciesVisualTile({
    super.key,
    required this.commonName,
    this.imageUrl,
    this.discovered = true,
    this.sensitive = false,
    this.height = 96,
    this.borderRadius = AppTokens.radiusMedium,
  });

  final String commonName;
  final String? imageUrl;
  final bool discovered;
  final bool sensitive;
  final double height;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final bgColor = discovered
        ? (sensitive ? AppColors.softCoralBg : AppColors.frost)
        : AppColors.frostLight;
    final fgColor = discovered ? AppColors.deepFjord : AppColors.slate;

    if (imageUrl != null && imageUrl!.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Container(
          height: height,
          width: double.infinity,
          color: bgColor,
          child: Image.network(
            imageUrl!,
            height: height,
            width: double.infinity,
            fit: BoxFit.cover,
            alignment: const Alignment(0, -0.25),
            errorBuilder: (_, __, ___) => _fallback(bgColor, fgColor),
          ),
        ),
      );
    }
    return _fallback(bgColor, fgColor);
  }

  Widget _fallback(Color bgColor, Color fgColor) {
    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: AppColors.border),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              discovered ? Icons.air_rounded : Icons.eco_outlined,
              size: height > 120 ? 44 : 28,
              color: fgColor.withValues(alpha: discovered ? 0.8 : 0.45),
            ),
            if (height > 120) ...[
              const SizedBox(height: 8),
              Text(
                'Verified photo pending',
                style: TextStyle(
                  fontSize: 12,
                  color: fgColor.withValues(alpha: 0.7),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class EmptyStateCard extends StatelessWidget {
  const EmptyStateCard({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppTokens.space6),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppTokens.radiusCard),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(AppTokens.space3),
            decoration: const BoxDecoration(
              color: AppColors.frost,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 28, color: AppColors.arcticTealDark),
          ),
          const SizedBox(height: AppTokens.space3),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppTokens.space1),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: AppTokens.space4),
            OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

class ErrorStateCard extends StatelessWidget {
  const ErrorStateCard({
    super.key,
    required this.message,
    this.onRetry,
  });

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppTokens.space5),
      decoration: BoxDecoration(
        color: AppColors.softCoralBg,
        borderRadius: BorderRadius.circular(AppTokens.radiusCard),
        border: Border.all(color: AppColors.softCoral.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.error_outline_rounded,
                  color: AppColors.deepFjord, size: 20),
              const SizedBox(width: 8),
              Text(
                'Something went wrong',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space2),
          Text(message, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.deepFjord)),
          if (onRetry != null) ...[
            const SizedBox(height: AppTokens.space3),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Try again'),
            ),
          ],
        ],
      ),
    );
  }
}

/// Reusable dialog to edit the local LAN backend URL.
Future<void> showServerConfigDialog(
  BuildContext context,
  WidgetRef ref,
  String currentUrl,
) async {
  final controller = TextEditingController(text: currentUrl);
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.radiusCard),
      ),
      title: const Text('Local Backend URL'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Enter your computer\'s LAN IP and port so your phone can reach the FastAPI server over Wi-Fi.',
            style: Theme.of(ctx).textTheme.bodySmall,
          ),
          const SizedBox(height: AppTokens.space3),
          TextField(
            controller: controller,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'Backend Base URL',
              hintText: 'http://192.168.1.4:8000',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () async {
            final text = controller.text.trim();
            if (text.isNotEmpty) {
              await ref.read(apiBaseUrlProvider.notifier).setBaseUrl(text);
              ref.invalidate(speciesCatalogProvider);
              ref.invalidate(communitySightingsProvider);
            }
            if (ctx.mounted) Navigator.of(ctx).pop();
          },
          child: const Text('Save'),
        ),
      ],
    ),
  );
  controller.dispose();
}
