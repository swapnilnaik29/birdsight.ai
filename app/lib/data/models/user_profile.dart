import 'package:flutter/foundation.dart';

enum LocationPrecision {
  approximate('Approximate Region (~5 km)'),
  sanctuary('Sanctuary Level');

  const LocationPrecision(this.label);
  final String label;
}

@immutable
class UserProfile {
  const UserProfile({
    required this.username,
    required this.bio,
    required this.avatarIndex,
    required this.showPublicStats,
    required this.showPublicSightings,
    required this.notificationsEnabled,
    required this.locationPrecision,
    required this.savedSpeciesIds,
    required this.explorationStreakDays,
  });

  const UserProfile.initial()
      : username = 'Winter Birder',
        bio = 'Exploring Indian wetlands & winter migratory flyways.',
        avatarIndex = 0,
        showPublicStats = false,
        showPublicSightings = false,
        notificationsEnabled = true,
        locationPrecision = LocationPrecision.approximate,
        savedSpeciesIds = const ['bar_headed_goose', 'sarus_crane'],
        explorationStreakDays = 4;

  final String username;
  final String bio;
  final int avatarIndex;
  final bool showPublicStats;
  final bool showPublicSightings;
  final bool notificationsEnabled;
  final LocationPrecision locationPrecision;
  final List<String> savedSpeciesIds;
  final int explorationStreakDays;

  UserProfile copyWith({
    String? username,
    String? bio,
    int? avatarIndex,
    bool? showPublicStats,
    bool? showPublicSightings,
    bool? notificationsEnabled,
    LocationPrecision? locationPrecision,
    List<String>? savedSpeciesIds,
    int? explorationStreakDays,
  }) {
    return UserProfile(
      username: username ?? this.username,
      bio: bio ?? this.bio,
      avatarIndex: avatarIndex ?? this.avatarIndex,
      showPublicStats: showPublicStats ?? this.showPublicStats,
      showPublicSightings: showPublicSightings ?? this.showPublicSightings,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      locationPrecision: locationPrecision ?? this.locationPrecision,
      savedSpeciesIds: savedSpeciesIds ?? this.savedSpeciesIds,
      explorationStreakDays:
          explorationStreakDays ?? this.explorationStreakDays,
    );
  }

  Map<String, dynamic> toJson() => {
        'username': username,
        'bio': bio,
        'avatarIndex': avatarIndex,
        'showPublicStats': showPublicStats,
        'showPublicSightings': showPublicSightings,
        'notificationsEnabled': notificationsEnabled,
        'locationPrecision': locationPrecision.name,
        'savedSpeciesIds': savedSpeciesIds,
        'explorationStreakDays': explorationStreakDays,
      };

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
        username: json['username'] as String? ?? 'Winter Birder',
        bio: json['bio'] as String? ??
            'Exploring Indian wetlands & winter migratory flyways.',
        avatarIndex: json['avatarIndex'] as int? ?? 0,
        showPublicStats: json['showPublicStats'] as bool? ?? false,
        showPublicSightings: json['showPublicSightings'] as bool? ?? false,
        notificationsEnabled: json['notificationsEnabled'] as bool? ?? true,
        locationPrecision: LocationPrecision.values.firstWhere(
          (e) => e.name == json['locationPrecision'],
          orElse: () => LocationPrecision.approximate,
        ),
        savedSpeciesIds: (json['savedSpeciesIds'] as List<dynamic>?)
                ?.map((e) => e as String)
                .toList() ??
            const ['bar_headed_goose', 'sarus_crane'],
        explorationStreakDays: json['explorationStreakDays'] as int? ?? 4,
      );
}
