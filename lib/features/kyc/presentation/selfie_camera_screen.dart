import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_colors.dart';
import '../models/kyc.dart';
import '../utils/kyc_file_utils.dart';

/// Front-camera selfie capture with a face-framing guide, retake flow and a
/// gallery fallback. Returns a [KycPickedFile] via `Navigator.pop`, or null
/// when the user cancels.
class SelfieCameraScreen extends StatefulWidget {
  const SelfieCameraScreen({super.key});

  @override
  State<SelfieCameraScreen> createState() => _SelfieCameraScreenState();
}

class _SelfieCameraScreenState extends State<SelfieCameraScreen>
    with WidgetsBindingObserver {
  CameraController? _controller;
  List<CameraDescription> _cameras = const [];
  int _cameraIndex = 0;
  bool _initializing = true;
  bool _capturing = false;
  bool _pickingGallery = false;
  String? _error;
  String? _captureError;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _initialize());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _requestId++;
    final controller = _controller;
    _controller = null;
    controller?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _requestId++;
      final controller = _controller;
      _controller = null;
      controller?.dispose();
      if (mounted) {
        setState(() {
          _initializing = false;
        });
      }
    } else if (state == AppLifecycleState.resumed &&
        _controller == null &&
        mounted) {
      _initialize();
    }
  }

  Future<void> _initialize() async {
    final request = ++_requestId;
    if (mounted) {
      setState(() {
        _initializing = true;
        _error = null;
        _captureError = null;
      });
    }

    CameraController? controller;
    try {
      final cameras = await availableCameras();
      if (!mounted || request != _requestId) return;
      if (cameras.isEmpty) {
        throw CameraException('no_camera', 'No camera found on this device.');
      }
      _cameras = cameras;
      var index = cameras.indexWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
      );
      if (index < 0) index = 0;
      _cameraIndex = index;

      controller = CameraController(
        cameras[index],
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted || request != _requestId) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
      });
    } on CameraException catch (error) {
      await controller?.dispose();
      if (mounted && request == _requestId) {
        setState(() {
          _error = _cameraErrorText(error);
        });
      }
    } catch (_) {
      await controller?.dispose();
      if (mounted && request == _requestId) {
        setState(() {
          _error =
              'Could not start the camera. Check camera permissions, try again, or choose a photo from your gallery.';
        });
      }
    } finally {
      if (mounted && request == _requestId) {
        setState(() {
          _initializing = false;
        });
      }
    }
  }

  String _cameraErrorText(CameraException error) {
    final code = error.code.toLowerCase();
    if (code.contains('accessdenied') ||
        code.contains('accessrestricted') ||
        code.contains('permission')) {
      return 'Camera access was denied. Allow camera access in your device settings, or choose a photo from your gallery instead.';
    }
    if (code.contains('no_camera')) {
      return 'No camera was found on this device. Choose a photo from your gallery instead.';
    }
    if (code.contains('audio')) {
      return 'Camera access is restricted on this device. Choose a photo from your gallery instead.';
    }
    return 'Could not start the camera. Close other apps using it, then try again or choose a photo from your gallery.';
  }

  Future<void> _capture() async {
    final controller = _controller;
    if (controller == null ||
        !controller.value.isInitialized ||
        _capturing ||
        _pickingGallery) {
      return;
    }
    setState(() {
      _capturing = true;
      _captureError = null;
    });
    try {
      final shot = await controller.takePicture();
      final bytes = await shot.readAsBytes();
      if (!mounted) return;
      Navigator.of(context).pop(
        KycPickedFile(
          bytes: bytes,
          filename: shot.name.toLowerCase().endsWith('.jpg') ||
                  shot.name.toLowerCase().endsWith('.jpeg')
              ? shot.name
              : 'selfie.jpg',
          mimeType: 'image/jpeg',
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          _captureError =
              'Could not take the photo. Hold steady and try again.';
        });
      }
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  Future<void> _pickFromGallery() async {
    if (_pickingGallery || _capturing) return;
    setState(() {
      _pickingGallery = true;
      _captureError = null;
    });
    try {
      final picked = await pickKycImage(
        source: ImageSource.gallery,
        selfie: true,
      );
      if (!mounted) return;
      Navigator.of(context).pop(picked);
    } on KycPickException catch (error) {
      if (mounted) {
        setState(() {
          _captureError = error.message;
        });
      }
    } finally {
      if (mounted) setState(() => _pickingGallery = false);
    }
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2 || _capturing || _pickingGallery) return;
    final nextIndex = (_cameraIndex + 1) % _cameras.length;
    _requestId++;
    final old = _controller;
    _controller = null;
    if (mounted) {
      setState(() {
        _initializing = true;
        _cameraIndex = nextIndex;
        _error = null;
      });
    }
    await old?.dispose();

    final request = ++_requestId;
    CameraController? controller;
    try {
      controller = CameraController(
        _cameras[nextIndex],
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted || request != _requestId) {
        await controller.dispose();
        return;
      }
      setState(() => _controller = controller);
    } on CameraException catch (error) {
      await controller?.dispose();
      if (mounted && request == _requestId) {
        setState(() => _error = _cameraErrorText(error));
      }
    } finally {
      if (mounted && request == _requestId) {
        setState(() => _initializing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final ready = controller != null && controller.value.isInitialized;
    final isFront = ready &&
        controller.description.lensDirection == CameraLensDirection.front;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        title: const Text('Selfie with your ID'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                alignment: Alignment.center,
                children: [
                  if (ready)
                    Center(
                      child: Transform.flip(
                        flipX: isFront,
                        child: CameraPreview(controller),
                      ),
                    ),
                  if (_initializing)
                    const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(color: Palette.gold),
                        SizedBox(height: 14),
                        Text(
                          'Starting camera…',
                          style: TextStyle(color: Colors.white70),
                        ),
                      ],
                    ),
                  if (!_initializing && _error != null)
                    _CameraMessage(
                      icon: Icons.no_photography_outlined,
                      message: _error!,
                      onRetry: _initialize,
                      onGallery: _pickFromGallery,
                      galleryBusy: _pickingGallery,
                    ),
                  if (ready && _error == null)
                    const IgnorePointer(
                      child: CustomPaint(painter: _FaceGuidePainter()),
                    ),
                  if (ready && _error == null)
                    Positioned(
                      top: 14,
                      left: 24,
                      right: 24,
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.58),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: const Text(
                            'Hold your passport / ID beside your face',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Container(
              color: Colors.black,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_captureError != null) ...[
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF3A1212),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _captureError!,
                        style: const TextStyle(
                          color: Color(0xFFFCA5A5),
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ],
                  if (ready && _error == null)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 14,
                        runSpacing: 6,
                        children: [
                          _SelfieTip(
                            icon: Icons.visibility_outlined,
                            label: 'Face and ID visible',
                          ),
                          _SelfieTip(
                            icon: Icons.badge_outlined,
                            label: 'Hold your ID next to your face',
                          ),
                          _SelfieTip(
                            icon: Icons.wb_sunny_outlined,
                            label: 'Use good lighting',
                          ),
                        ],
                      ),
                    ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _RoundAction(
                        icon: Icons.photo_library_outlined,
                        label: 'Gallery',
                        onTap: _pickingGallery ? null : _pickFromGallery,
                        busy: _pickingGallery,
                      ),
                      if (ready && _error == null)
                        Semantics(
                          button: true,
                          label: 'Capture photo',
                          child: GestureDetector(
                            onTap: _capturing ? null : _capture,
                            child: Container(
                              width: 78,
                              height: 78,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 4,
                                ),
                              ),
                              child: Center(
                                child: _capturing
                                    ? const SizedBox(
                                        width: 34,
                                        height: 34,
                                        child: CircularProgressIndicator(
                                          color: Palette.gold,
                                          strokeWidth: 3,
                                        ),
                                      )
                                    : Container(
                                        width: 60,
                                        height: 60,
                                        decoration: const BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: Colors.white,
                                        ),
                                      ),
                              ),
                            ),
                          ),
                        )
                      else
                        const SizedBox(width: 52),
                      if (ready && _cameras.length > 1)
                        _RoundAction(
                          icon: Icons.cameraswitch_outlined,
                          label: 'Flip',
                          onTap: _switchCamera,
                        )
                      else
                        const SizedBox(width: 52),
                    ],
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

class _SelfieTip extends StatelessWidget {
  const _SelfieTip({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: Colors.white70),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 11.5),
        ),
      ],
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.icon,
    required this.label,
    this.onTap,
    this.busy = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 64,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (busy)
                const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              else
                Icon(icon, color: Colors.white, size: 24),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white70, fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CameraMessage extends StatelessWidget {
  const _CameraMessage({
    required this.icon,
    required this.message,
    required this.onRetry,
    required this.onGallery,
    required this.galleryBusy,
  });

  final IconData icon;
  final String message;
  final VoidCallback onRetry;
  final VoidCallback onGallery;
  final bool galleryBusy;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: Colors.white, size: 34),
            ),
            const SizedBox(height: 16),
            Text(
              'Camera unavailable',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, height: 1.4),
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: onRetry,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white38),
                  ),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Try again'),
                ),
                FilledButton.icon(
                  onPressed: galleryBusy ? null : onGallery,
                  icon: galleryBusy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.photo_library_outlined),
                  label: const Text('Choose from gallery'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FaceGuidePainter extends CustomPainter {
  const _FaceGuidePainter();

  @override
  void paint(Canvas canvas, Size size) {
    // Face oval on the left/center and an ID document guide beside it, matching
    // the "selfie with your ID" pose (face + passport visible together).
    final ovalRect = Rect.fromCenter(
      center: Offset(size.width * 0.36, size.height * 0.45),
      width: math.min(size.width * 0.48, size.height * 0.5),
      height: math.min(size.height * 0.56, size.width * 0.72),
    );
    final idRect = Rect.fromCenter(
      center: Offset(size.width * 0.78, size.height * 0.47),
      width: math.min(size.width * 0.29, size.height * 0.34),
      height: math.min(size.height * 0.34, size.width * 0.38),
    );

    final oval = Path()..addOval(ovalRect);
    final idPath = Path()
      ..addRRect(RRect.fromRectAndRadius(idRect, const Radius.circular(12)));
    final cutout = Path.combine(
      PathOperation.union,
      oval,
      idPath,
    );
    final overlay = Path()
      ..addRect(Offset.zero & size)
      ..addPath(cutout, Offset.zero)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(
      overlay,
      Paint()..color = Colors.black.withValues(alpha: 0.3),
    );

    final whiteStroke = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    final goldStroke = Paint()
      ..color = const Color(0xFFF5C451)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;

    for (final metric in oval.computeMetrics()) {
      const dash = 11.0;
      const gap = 7.0;
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(
          metric.extractPath(distance, math.min(distance + dash, metric.length)),
          whiteStroke,
        );
        distance += dash + gap;
      }
    }
    for (final metric in idPath.computeMetrics()) {
      const dash = 10.0;
      const gap = 6.0;
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(
          metric.extractPath(distance, math.min(distance + dash, metric.length)),
          goldStroke,
        );
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _FaceGuidePainter oldDelegate) => false;
}
