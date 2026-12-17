import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/achievements/presentation/achievements_screen.dart';
import '../../features/collection/presentation/collection_screen.dart';
import '../../features/collection/presentation/species_detail_screen.dart';
import '../../features/explore/presentation/explore_screen.dart';
import '../../features/hear_mode/presentation/hear_mode_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/identification/presentation/identify_screen.dart';
import '../../features/map/presentation/map_screen.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/sightings/presentation/submit_sighting_screen.dart';
import '../providers/app_providers.dart';
import '../widgets/app_shell.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

final appRouterProvider = Provider<GoRouter>((ref) {
  final onboardingComplete = ref.watch(onboardingCompleteProvider);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: onboardingComplete ? '/home' : '/onboarding',
    redirect: (context, state) {
      final isOnboarding = state.matchedLocation == '/onboarding';
      if (!onboardingComplete && !isOnboarding) {
        return '/onboarding';
      }
      if (onboardingComplete && isOnboarding) {
        return '/home';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/onboarding',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const OnboardingScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/explore',
                builder: (context, state) {
                  final initialQuery = state.uri.queryParameters['q'] ?? '';
                  return ExploreScreen(initialQuery: initialQuery);
                },
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/hear',
                builder: (context, state) => const HearModeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/map',
                builder: (context, state) => const MapScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/collection',
                builder: (context, state) => const CollectionScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/identify',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const IdentifyScreen(),
      ),
      GoRoute(
        path: '/species/:id',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return SpeciesDetailScreen(speciesId: id);
        },
      ),
      GoRoute(
        path: '/submit-sighting',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final speciesId = state.uri.queryParameters['speciesId'];
          final imagePath = state.uri.queryParameters['imagePath'];
          return SubmitSightingScreen(
            initialSpeciesId: speciesId,
            initialImagePath: imagePath,
          );
        },
      ),
      GoRoute(
        path: '/achievements',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const AchievementsScreen(),
      ),
      GoRoute(
        path: '/profile',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const ProfileScreen(),
      ),
    ],
  );
});
