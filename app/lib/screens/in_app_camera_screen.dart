import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:permission_handler/permission_handler.dart';

import '../core/theme/app_tokens.dart';

/// In-app camera screen that captures a bird photo and saves it to the gallery.
/// Returns the captured [XFile.path] on success, or null if cancelled.
class InAppCameraScreen extends StatefulWidget {
  const InAppCameraScreen({super.key});

  @override
  State<InAppCameraScreen> createState() => _InAppCameraScreenState();
}

class _InAppCameraScreenState extends State<InAppCameraScreen> {
  List<CameraDescription> _cameras = const [];
  CameraController? _controller;
  int _selectedIndex = 0;
  FlashMode _flashMode = FlashMode.off;
  bool _initializing = true;
  bool _capturing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _initCamera() async {
    setState(() {
      _initializing = true;
      _error = null;
    });

    final status = await Permission.camera.request();
    if (!status.isGranted) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _error =
            'Camera permission is needed to photograph birds inside birdsight.ai.';
      });
      return;
    }

    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        if (!mounted) return;
        setState(() {
          _initializing = false;
          _error = 'No camera was found on this device. Use Gallery instead.';
        });
        return;
      }
      await _startController(_selectedIndex);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _error = 'Could not open camera: $e';
      });
    }
  }

  Future<void> _startController(int index) async {
    final prev = _controller;
    final ctrl = CameraController(
      _cameras[index],
      ResolutionPreset.high,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );
    _controller = ctrl;
    await prev?.dispose();
    await ctrl.initialize();
    await ctrl.setFlashMode(_flashMode);
    if (!mounted) return;
    setState(() {
      _selectedIndex = index;
      _initializing = false;
    });
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2) return;
    final next = (_selectedIndex + 1) % _cameras.length;
    setState(() => _initializing = true);
    await _startController(next);
  }

  Future<void> _toggleFlash() async {
    final ctrl = _controller;
    if (ctrl == null) return;
    final next =
        _flashMode == FlashMode.off ? FlashMode.auto : FlashMode.off;
    try {
      await ctrl.setFlashMode(next);
      setState(() => _flashMode = next);
    } catch (_) {
      // Ignore on cameras without flash support.
    }
  }

  Future<void> _capture() async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized || _capturing) return;
    setState(() => _capturing = true);
    try {
      final photo = await ctrl.takePicture();
      // Save captured photo to the device gallery inside a birdsight.ai album.
      try {
        final hasAccess = await Gal.hasAccess(toAlbum: true);
        if (!hasAccess) {
          await Gal.requestAccess(toAlbum: true);
        }
        await Gal.putImage(photo.path, album: 'birdsight.ai');
      } catch (_) {
        // Photo capture still succeeds even if gallery permission is declined.
      }
      if (!mounted) return;
      Navigator.of(context).pop<String>(photo.path);
    } catch (e) {
      if (!mounted) return;
      setState(() => _capturing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Capture failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _controller;

    return Scaffold(
      backgroundColor: AppColors.deepFjord,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_initializing)
              const Center(
                child: CircularProgressIndicator(color: AppColors.arcticTeal),
              )
            else if (_error != null)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppTokens.space6),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.videocam_off_outlined,
                          color: AppColors.frost, size: 48),
                      const SizedBox(height: AppTokens.space3),
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppColors.white),
                      ),
                      const SizedBox(height: AppTokens.space4),
                      ElevatedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Go Back'),
                      ),
                    ],
                  ),
                ),
              )
            else if (ctrl != null && ctrl.value.isInitialized)
              Center(child: CameraPreview(ctrl)),
            // Top controls
            Positioned(
              top: AppTokens.space3,
              left: AppTokens.space3,
              right: AppTokens.space3,
              child: Row(
                children: [
                  _CircleIconButton(
                    icon: Icons.close_rounded,
                    tooltip: 'Close camera',
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  const Spacer(),
                  _CircleIconButton(
                    icon: _flashMode == FlashMode.off
                        ? Icons.flash_off_rounded
                        : Icons.flash_auto_rounded,
                    tooltip: 'Toggle flash',
                    onTap: _toggleFlash,
                  ),
                  if (_cameras.length > 1) ...[
                    const SizedBox(width: AppTokens.space2),
                    _CircleIconButton(
                      icon: Icons.cameraswitch_rounded,
                      tooltip: 'Switch camera',
                      onTap: _switchCamera,
                    ),
                  ],
                ],
              ),
            ),
            // Bottom shutter button
            if (!_initializing && _error == null)
              Positioned(
                bottom: AppTokens.space6,
                left: 0,
                right: 0,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppColors.deepFjord.withValues(alpha: 0.65),
                        borderRadius:
                            BorderRadius.circular(AppTokens.radiusPill),
                      ),
                      child: const Text(
                        'Photos are saved to your Gallery (birdsight.ai)',
                        style: TextStyle(color: AppColors.white, fontSize: 12),
                      ),
                    ),
                    const SizedBox(height: AppTokens.space4),
                    GestureDetector(
                      onTap: _capturing ? null : _capture,
                      child: Container(
                        width: 76,
                        height: 76,
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.white,
                            width: 3.5,
                          ),
                        ),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: _capturing
                                ? AppColors.frost
                                : AppColors.arcticTeal,
                            shape: BoxShape.circle,
                          ),
                          child: _capturing
                              ? const Padding(
                                  padding: EdgeInsets.all(18),
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: AppColors.deepFjord,
                                  ),
                                )
                              : const Icon(
                                  Icons.photo_camera_rounded,
                                  color: AppColors.white,
                                  size: 30,
                                ),
                        ),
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

class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.deepFjord.withValues(alpha: 0.6),
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onTap,
        icon: Icon(icon, color: AppColors.white),
      ),
    );
  }
}
