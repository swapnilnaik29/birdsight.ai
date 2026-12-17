import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/bird_photo.dart';
import '../../../data/mock_data/mock_bird_species.dart';
import '../../../services/permissions/permission_service.dart';

class _OnboardingPageData {
  const _OnboardingPageData({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    required this.icon,
    this.permissionType,
    this.highlightNote,
  });

  final String eyebrow;
  final String title;
  final String subtitle;
  final String imageUrl;
  final IconData icon;
  final AppPermissionType? permissionType;
  final String? highlightNote;
}

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  final Map<AppPermissionType, AppPermissionStatus> _permissionStatuses = {};

  late final List<_OnboardingPageData> _pages = [
    _OnboardingPageData(
      eyebrow: 'BIRDSIGHT.AI',
      title: 'Welcome to your winter wetland companion',
      subtitle:
          'Discover migratory and resident birds across India, keep a personal field collection, and explore community sightings.',
      imageUrl: mockBirdSpecies[0].imageUrl,
      icon: Icons.explore_rounded,
      highlightNote: 'Discover. Listen. Explore.',
    ),
    _OnboardingPageData(
      eyebrow: 'VISUAL IDENTIFICATION',
      title: 'Discover birds through photography',
      subtitle:
          'Snap a photo in the field or upload from your gallery to get simulated species matches, plumage notes, and habitat details.',
      imageUrl: mockBirdSpecies[4].imageUrl,
      icon: Icons.photo_camera_rounded,
      permissionType: AppPermissionType.camera,
      highlightNote: 'Camera is only requested when you open Identify.',
    ),
    _OnboardingPageData(
      eyebrow: 'HEAR MODE',
      title: 'Listen to birds through Hear Mode',
      subtitle:
          'Record calls in reeds or canopies when birds stay hidden. Hear Mode listens and suggests likely nearby species.',
      imageUrl: mockBirdSpecies[13].imageUrl,
      icon: Icons.graphic_eq_rounded,
      permissionType: AppPermissionType.microphone,
      highlightNote: 'Microphone is only requested when you start listening.',
    ),
    _OnboardingPageData(
      eyebrow: 'COMMUNITY MAP',
      title: 'Explore sightings around you',
      subtitle:
          'See recent wetland sightings across Indian sanctuaries. Sensitive species coordinates are always generalized to protect wildlife.',
      imageUrl: mockBirdSpecies[2].imageUrl,
      icon: Icons.map_rounded,
      permissionType: AppPermissionType.location,
      highlightNote: 'Location stays approximate and private.',
    ),
    _OnboardingPageData(
      eyebrow: 'READY FOR THE FIELD',
      title: 'Start exploring',
      subtitle:
          'Build your Pokédex-style bird collection, earn field milestones, and share responsible observations with fellow birdwatchers.',
      imageUrl: mockBirdSpecies[6].imageUrl,
      icon: Icons.collections_bookmark_rounded,
      highlightNote: 'Permissions are always optional and asked only when needed.',
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finishOnboarding() async {
    await ref.read(onboardingCompleteProvider.notifier).completeOnboarding();
    if (mounted) {
      context.go('/home');
    }
  }

  void _nextPage() {
    if (_currentPage < _pages.length - 1) {
      _pageController.nextPage(
        duration: AppMotion.resolve(context, AppMotion.slow),
        curve: AppMotion.easeOut,
      );
    } else {
      _finishOnboarding();
    }
  }

  Future<void> _requestPermission(AppPermissionType type) async {
    final status = await ref.read(permissionServiceProvider).request(type);
    if (mounted) {
      setState(() {
        _permissionStatuses[type] = status;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isLastPage = _currentPage == _pages.length - 1;

    return Scaffold(
      backgroundColor: AppColors.glacier,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: AppColors.arcticTeal,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.flutter_dash_rounded,
                          color: AppColors.white,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        'birdsight.ai',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  if (!isLastPage)
                    TextButton(
                      onPressed: _finishOnboarding,
                      child: const Text('Skip'),
                    )
                  else
                    const SizedBox(width: 48),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: _pages.length,
                onPageChanged: (index) {
                  setState(() => _currentPage = index);
                },
                itemBuilder: (context, index) {
                  final page = _pages[index];
                  return _OnboardingPageView(
                    data: page,
                    permissionStatus: page.permissionType != null
                        ? _permissionStatuses[page.permissionType]
                        : null,
                    onRequestPermission: page.permissionType != null
                        ? () => _requestPermission(page.permissionType!)
                        : null,
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(_pages.length, (index) {
                      final isActive = index == _currentPage;
                      return AnimatedContainer(
                        duration: AppMotion.resolve(context, AppMotion.normal),
                        curve: AppMotion.easeOut,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: isActive ? 24 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: isActive
                              ? AppColors.arcticTeal
                              : AppColors.iceBlue,
                          borderRadius: AppRadii.pillBorderRadius,
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _nextPage,
                      child: Text(isLastPage ? 'Get Started' : 'Continue'),
                    ),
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

class _OnboardingPageView extends StatelessWidget {
  const _OnboardingPageView({
    required this.data,
    this.permissionStatus,
    this.onRequestPermission,
  });

  final _OnboardingPageData data;
  final AppPermissionStatus? permissionStatus;
  final VoidCallback? onRequestPermission;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: AppSpacing.xs),
          Container(
            height: 290,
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
                  imageUrl: data.imageUrl,
                  borderRadius: AppRadii.cardLargeBorderRadius,
                ),
                Positioned(
                  left: AppSpacing.md,
                  top: AppSpacing.md,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.white.withValues(alpha: 0.92),
                      borderRadius: AppRadii.pillBorderRadius,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          data.icon,
                          size: 16,
                          color: AppColors.arcticTeal,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          data.eyebrow,
                          style: textTheme.labelSmall?.copyWith(
                            color: AppColors.deepFjord,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            data.title,
            style: textTheme.headlineLarge,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            data.subtitle,
            style: textTheme.bodyLarge?.copyWith(color: AppColors.slate),
          ),
          const SizedBox(height: AppSpacing.md),
          if (data.permissionType != null)
            _PermissionRationaleCard(
              type: data.permissionType!,
              status: permissionStatus,
              onRequest: onRequestPermission,
            )
          else if (data.highlightNote != null)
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
                    Icons.info_outline_rounded,
                    size: 20,
                    color: AppColors.deepFjord,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      data.highlightNote!,
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppColors.deepFjord,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _PermissionRationaleCard extends StatelessWidget {
  const _PermissionRationaleCard({
    required this.type,
    required this.status,
    required this.onRequest,
  });

  final AppPermissionType type;
  final AppPermissionStatus? status;
  final VoidCallback? onRequest;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isGranted = status == AppPermissionStatus.granted;

    return Container(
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
                Icons.verified_user_outlined,
                size: 18,
                color: AppColors.arcticTeal,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                'Why ${type.title}?',
                style: textTheme.titleMedium,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            type.rationale,
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              if (isGranted)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.frost,
                    borderRadius: AppRadii.pillBorderRadius,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.check_circle_rounded,
                        size: 16,
                        color: AppColors.arcticTeal,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Permission granted',
                        style: textTheme.labelMedium?.copyWith(
                          color: AppColors.deepFjord,
                        ),
                      ),
                    ],
                  ),
                )
              else
                OutlinedButton.icon(
                  onPressed: onRequest,
                  icon: const Icon(Icons.lock_open_rounded, size: 16),
                  label: const Text('Allow now (optional)'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
