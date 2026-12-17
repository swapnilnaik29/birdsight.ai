import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';

/// Displays real bird photography with caching, local file support,
/// and an understated Frost fallback when offline.
class BirdPhoto extends StatelessWidget {
  const BirdPhoto({
    super.key,
    required this.imageUrl,
    this.localPath,
    this.height,
    this.width,
    this.borderRadius,
    this.fit = BoxFit.cover,
    this.grayscale = false,
  });

  final String imageUrl;
  final String? localPath;
  final double? height;
  final double? width;
  final BorderRadius? borderRadius;
  final BoxFit fit;
  final bool grayscale;

  @override
  Widget build(BuildContext context) {
    Widget child;

    if (!kIsWeb && localPath != null && localPath!.isNotEmpty) {
      final file = File(localPath!);
      if (file.existsSync()) {
        child = Image.file(
          file,
          height: height,
          width: width,
          fit: fit,
          errorBuilder: (_, __, ___) => _buildFallback(),
        );
      } else {
        child = _buildNetworkImage(context);
      }
    } else {
      child = _buildNetworkImage(context);
    }

    if (grayscale) {
      child = ColorFiltered(
        colorFilter: const ColorFilter.matrix(<double>[
          0.2126, 0.7152, 0.0722, 0, 0,
          0.2126, 0.7152, 0.0722, 0, 0,
          0.2126, 0.7152, 0.0722, 0, 0,
          0, 0, 0, 0.45, 0,
        ]),
        child: child,
      );
    }

    if (borderRadius != null) {
      return ClipRRect(
        borderRadius: borderRadius!,
        child: child,
      );
    }
    return child;
  }

  Widget _buildNetworkImage(BuildContext context) {
    return CachedNetworkImage(
      imageUrl: imageUrl,
      height: height,
      width: width,
      fit: fit,
      fadeInDuration: AppMotion.resolve(context, AppMotion.normal),
      placeholder: (_, __) => Container(
        height: height,
        width: width,
        color: AppColors.frost,
        child: const Center(
          child: Icon(
            Icons.flutter_dash_rounded,
            color: AppColors.iceBlue,
            size: 28,
          ),
        ),
      ),
      errorWidget: (_, __, ___) => _buildFallback(),
    );
  }

  Widget _buildFallback() {
    return Container(
      height: height,
      width: width,
      color: AppColors.frost,
      child: const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.photo_camera_outlined,
              color: AppColors.slate,
              size: 28,
            ),
            SizedBox(height: 4),
            Text(
              'Field Photo',
              style: TextStyle(
                color: AppColors.slate,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
