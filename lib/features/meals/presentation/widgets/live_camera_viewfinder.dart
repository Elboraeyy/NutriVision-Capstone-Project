import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../domain/entities/meal_photo.dart';
import '../../domain/entities/meal_scan_exception.dart';
import 'camera_scanner_widgets.dart';

/// Lets the screen take a photo from the live viewfinder without owning the
/// camera: the viewfinder registers [takePhoto] while the camera runs.
class MealCameraHandle {
  Future<MealPhoto> Function()? _takePhoto;

  /// True while the live camera is running and can take a photo.
  bool get isReady => _takePhoto != null;

  /// Throws `MealScanException` when the camera is not running or cannot take
  /// the photo.
  Future<MealPhoto> capture() {
    final take = _takePhoto;
    if (take == null) {
      throw const MealScanException(MealScanFailure.unavailable);
    }
    return take();
  }

  // Set by the viewfinder.
  // ignore: use_setters_to_change_properties
  void attach(Future<MealPhoto> Function()? takePhoto) =>
      _takePhoto = takePhoto;
}

/// The viewfinder with a live camera preview inside the rounded frame, with
/// the flash and zoom controls working on the camera. The photo is taken from
/// the preview (never saved by the app); when the camera cannot start (no
/// permission, no camera) a plain frame explains that and the gallery and
/// system camera stay available.
class LiveCameraViewfinder extends StatefulWidget {
  const LiveCameraViewfinder({super.key, required this.handle});

  final MealCameraHandle handle;

  /// A photo larger than this is not sent (the AI service takes about 3 MB).
  static const maxPhotoBytes = 3 * 1024 * 1024;

  @override
  State<LiveCameraViewfinder> createState() => _LiveCameraViewfinderState();
}

enum _CameraStatus { starting, ready, unavailable }

class _LiveCameraViewfinderState extends State<LiveCameraViewfinder>
    with WidgetsBindingObserver {
  CameraController? _controller;
  _CameraStatus _status = _CameraStatus.starting;
  bool _flashOn = false;
  bool _zoomed = false;
  double _minZoom = 1;
  double _maxZoom = 1;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_start());
  }

  /// Longest wait for the camera to start before the plain frame is shown.
  static const _startTimeout = Duration(seconds: 8);

  Timer? _startTimer;

  void _showUnavailable() {
    widget.handle.attach(null);
    if (mounted && !_disposed) {
      setState(() => _status = _CameraStatus.unavailable);
    }
  }

  Future<void> _start() async {
    CameraController? created;
    var gaveUp = false;
    // A start that takes too long gives way to the plain frame; a camera that
    // finishes starting after that is released again.
    _startTimer?.cancel();
    _startTimer = Timer(_startTimeout, () {
      gaveUp = true;
      _showUnavailable();
    });
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw StateError('no camera');
      final back = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controller = created = CameraController(
        back,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      await controller.initialize();
      await controller.setFlashMode(FlashMode.off);
      final minZoom = await controller.getMinZoomLevel();
      final maxZoom = await controller.getMaxZoomLevel();
      if (_disposed || gaveUp) {
        await controller.dispose();
        return;
      }
      _startTimer?.cancel();
      _minZoom = minZoom;
      _maxZoom = maxZoom;
      _controller = controller;
      widget.handle.attach(_takePhoto);
      if (mounted) setState(() => _status = _CameraStatus.ready);
    } on Object {
      // No permission, no camera, or no plugin (tests): the plain frame, with
      // the gallery and the system camera still available.
      _startTimer?.cancel();
      unawaited(Future<void>.sync(() => created?.dispose()).catchError((_) {}));
      _showUnavailable();
    }
  }

  Future<MealPhoto> _takePhoto() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      throw const MealScanException(MealScanFailure.unavailable);
    }
    try {
      final file = await controller.takePicture();
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty || bytes.length > LiveCameraViewfinder.maxPhotoBytes) {
        throw const MealScanException(MealScanFailure.unreadable);
      }
      return MealPhoto(bytes: bytes);
    } on MealScanException {
      rethrow;
    } on Object {
      throw const MealScanException(MealScanFailure.unreadable);
    }
  }

  Future<void> _stop() async {
    widget.handle.attach(null);
    final controller = _controller;
    _controller = null;
    await controller?.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Release the camera in the background and start it again on return.
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      if (_controller != null) {
        unawaited(_stop());
        if (mounted) setState(() => _status = _CameraStatus.starting);
      }
    } else if (state == AppLifecycleState.resumed &&
        _controller == null &&
        _status != _CameraStatus.unavailable) {
      unawaited(_start());
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _startTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_stop());
    super.dispose();
  }

  Future<void> _toggleFlash() async {
    final controller = _controller;
    if (controller == null) return;
    final next = !_flashOn;
    try {
      await controller.setFlashMode(next ? FlashMode.always : FlashMode.off);
      if (mounted) setState(() => _flashOn = next);
    } on Object {
      // The camera has no flash: the button simply does nothing.
    }
  }

  Future<void> _toggleZoom() async {
    final controller = _controller;
    if (controller == null) return;
    final next = !_zoomed;
    try {
      await controller.setZoomLevel(next ? 2.0.clamp(_minZoom, _maxZoom) : 1.0);
      if (mounted) setState(() => _zoomed = next);
    } on Object {
      // Zoom is not supported: the button simply does nothing.
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final ready = _status == _CameraStatus.ready && controller != null;
    return ScannerViewfinderFrame(
      flashOn: _flashOn,
      zoomed: _zoomed,
      onToggleFlash: ready ? _toggleFlash : null,
      onToggleZoom: ready ? _toggleZoom : null,
      child: switch (_status) {
        _CameraStatus.ready when controller != null => _preview(controller),
        _CameraStatus.unavailable => _UnavailableCamera(),
        _ => const _StartingCamera(),
      },
    );
  }

  /// The preview filling the frame (cropped, not stretched).
  Widget _preview(CameraController controller) {
    final size = controller.value.previewSize;
    if (size == null) return CameraPreview(controller);
    return FittedBox(
      fit: BoxFit.cover,
      clipBehavior: Clip.hardEdge,
      child: SizedBox(
        // The sensor size is landscape; the screen shows it in portrait.
        width: size.height,
        height: size.width,
        child: CameraPreview(controller),
      ),
    );
  }
}

class _StartingCamera extends StatelessWidget {
  const _StartingCamera();

  @override
  Widget build(BuildContext context) => const ColoredBox(
    color: AppColors.softGreen,
    child: Center(child: CircularProgressIndicator(color: AppColors.green)),
  );
}

class _UnavailableCamera extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.softGreen,
      child: Padding(
        padding: EdgeInsets.all(AppResponsive.value(context, 28)),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.no_photography_outlined,
              size: AppResponsive.value(context, 44),
              color: AppColors.green,
            ),
            SizedBox(height: AppResponsive.value(context, 10)),
            Text(
              'The camera preview is not available. You can still use '
              'Take photo or Choose photo below.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.darkGreen,
                fontSize: AppResponsive.font(context, 14),
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
