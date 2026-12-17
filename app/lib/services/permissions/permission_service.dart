import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';

enum AppPermissionType {
  camera(
    title: 'Camera Access',
    rationale:
        'Needed to photograph birds in the field for visual species identification.',
  ),
  microphone(
    title: 'Microphone Access',
    rationale:
        'Needed in Hear Mode to listen for nearby bird calls and analyze recordings.',
  ),
  location(
    title: 'Location Access',
    rationale:
        'Used to show nearby sightings and attach approximate regional coordinates when you submit a sighting.',
  );

  const AppPermissionType({
    required this.title,
    required this.rationale,
  });

  final String title;
  final String rationale;
}

enum AppPermissionStatus { granted, denied, permanentlyDenied, restricted }

/// Platform-safe permission service.
///
/// Requests permissions only when a feature requires them.
class PermissionService {
  bool get _supportsRuntimePermissions =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  Permission _map(AppPermissionType type) {
    switch (type) {
      case AppPermissionType.camera:
        return Permission.camera;
      case AppPermissionType.microphone:
        return Permission.microphone;
      case AppPermissionType.location:
        return Permission.locationWhenInUse;
    }
  }

  Future<AppPermissionStatus> check(AppPermissionType type) async {
    if (!_supportsRuntimePermissions) return AppPermissionStatus.granted;
    final status = await _map(type).status;
    return _convert(status);
  }

  Future<AppPermissionStatus> request(AppPermissionType type) async {
    if (!_supportsRuntimePermissions) return AppPermissionStatus.granted;
    final status = await _map(type).request();
    return _convert(status);
  }

  Future<bool> openSettings() async {
    if (!_supportsRuntimePermissions) return false;
    return openAppSettings();
  }

  AppPermissionStatus _convert(PermissionStatus status) {
    if (status.isGranted || status.isLimited) {
      return AppPermissionStatus.granted;
    }
    if (status.isPermanentlyDenied) {
      return AppPermissionStatus.permanentlyDenied;
    }
    if (status.isRestricted) {
      return AppPermissionStatus.restricted;
    }
    return AppPermissionStatus.denied;
  }
}
