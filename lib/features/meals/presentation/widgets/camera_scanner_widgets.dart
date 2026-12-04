import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';

/// The frame of the camera viewfinder (Figma "Viewfinder", 350 high at the
/// 390 reference): the [child] (the live preview), the framing corners, and
/// the flash and zoom controls. A null callback disables its control.
class ScannerViewfinderFrame extends StatelessWidget {
  const ScannerViewfinderFrame({
    super.key,
    required this.child,
    required this.flashOn,
    required this.zoomed,
    this.onToggleFlash,
    this.onToggleZoom,
  });

  final Widget child;
  final bool flashOn;
  final bool zoomed;
  final VoidCallback? onToggleFlash;
  final VoidCallback? onToggleZoom;

  @override
  Widget build(BuildContext context) {
    final height = AppResponsive.value(context, 350);
    final radius = BorderRadius.circular(AppResponsive.value(context, 30));
    final inset = AppResponsive.value(context, 24);

    return ClipRRect(
      borderRadius: radius,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            child,
            Positioned(
              left: inset,
              right: inset,
              top: inset,
              bottom: inset,
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _FramingCornersPainter(
                    strokeWidth: AppResponsive.value(context, 3),
                    length: AppResponsive.value(context, 34),
                    radius: AppResponsive.value(context, 16),
                  ),
                ),
              ),
            ),
            Positioned(
              top: AppResponsive.value(context, 12),
              right: AppResponsive.value(context, 20),
              child: _ViewfinderControl(
                semanticsLabel: flashOn ? 'Turn flash off' : 'Turn flash on',
                selected: flashOn,
                onTap: onToggleFlash,
                child: Icon(
                  flashOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                  color: flashOn ? AppColors.green : Colors.white,
                  size: AppResponsive.value(context, 20),
                ),
              ),
            ),
            Positioned(
              bottom: AppResponsive.value(context, 18),
              left: 0,
              right: 0,
              child: Center(
                child: _ViewfinderControl(
                  semanticsLabel: zoomed ? 'Zoom out to 1×' : 'Zoom in to 2×',
                  selected: false,
                  onTap: onToggleZoom,
                  child: Text(
                    zoomed ? '2×' : '1×',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: AppResponsive.font(context, 13),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ViewfinderControl extends StatelessWidget {
  const _ViewfinderControl({
    required this.semanticsLabel,
    required this.selected,
    required this.onTap,
    required this.child,
  });

  final String semanticsLabel;
  final bool selected;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final size = AppResponsive.value(context, 44);
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: semanticsLabel,
      excludeSemantics: true,
      child: Tooltip(
        message: semanticsLabel,
        child: Opacity(
          opacity: onTap == null ? .5 : 1,
          child: Material(
            color: selected ? AppColors.lime : AppColors.green,
            shape: const CircleBorder(),
            child: InkWell(
              onTap: onTap,
              customBorder: const CircleBorder(),
              child: SizedBox(
                width: size,
                height: size,
                child: Center(child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// White rounded corner brackets that frame the meal inside the viewfinder.
class _FramingCornersPainter extends CustomPainter {
  const _FramingCornersPainter({
    required this.strokeWidth,
    required this.length,
    required this.radius,
  });

  final double strokeWidth;
  final double length;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    final w = size.width;
    final h = size.height;
    final r = radius;
    final l = length;

    // Each bracket: straight leg, rounded turn around the frame corner,
    // straight leg.
    Path bracket(Offset corner, Offset dirA, Offset dirB) {
      return Path()
        ..moveTo(corner.dx + dirA.dx * l, corner.dy + dirA.dy * l)
        ..lineTo(corner.dx + dirA.dx * r, corner.dy + dirA.dy * r)
        ..quadraticBezierTo(
          corner.dx,
          corner.dy,
          corner.dx + dirB.dx * r,
          corner.dy + dirB.dy * r,
        )
        ..lineTo(corner.dx + dirB.dx * l, corner.dy + dirB.dy * l);
    }

    canvas
      ..drawPath(
        bracket(Offset.zero, const Offset(0, 1), const Offset(1, 0)),
        paint,
      )
      ..drawPath(
        bracket(Offset(w, 0), const Offset(-1, 0), const Offset(0, 1)),
        paint,
      )
      ..drawPath(
        bracket(Offset(w, h), const Offset(0, -1), const Offset(-1, 0)),
        paint,
      )
      ..drawPath(
        bracket(Offset(0, h), const Offset(1, 0), const Offset(0, -1)),
        paint,
      );
  }

  @override
  bool shouldRepaint(_FramingCornersPainter oldDelegate) =>
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.length != length ||
      oldDelegate.radius != radius;
}

/// Gallery tile and shutter button (Figma "Capture controls").
class ScannerCaptureControls extends StatelessWidget {
  const ScannerCaptureControls({
    super.key,
    required this.onChoosePhoto,
    required this.onTakePhoto,
  });

  final VoidCallback onChoosePhoto;
  final VoidCallback onTakePhoto;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: _CaptureAction(
            label: 'Choose photo',
            icon: Icons.photo_library_outlined,
            onTap: onChoosePhoto,
          ),
        ),
        SizedBox(width: AppResponsive.value(context, 24)),
        Flexible(
          child: _CaptureAction(
            label: 'Take photo',
            icon: Icons.photo_camera_outlined,
            onTap: onTakePhoto,
          ),
        ),
      ],
    );
  }
}

/// Capture button that rests as the light-green tile and morphs into the
/// dark-green shutter while pressed (owner request; Figma has no pressed
/// state). The tap callback runs once the morph has finished.
class _CaptureAction extends StatefulWidget {
  const _CaptureAction({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  State<_CaptureAction> createState() => _CaptureActionState();
}

class _CaptureActionState extends State<_CaptureAction> {
  static const _morphDuration = Duration(milliseconds: 150);

  bool _pressed = false;
  Timer? _pendingTap;

  void _setPressed(bool value) {
    if (_pendingTap != null || _pressed == value) return;
    setState(() => _pressed = value);
  }

  void _handleTap() {
    if (_pendingTap != null) return;
    setState(() => _pressed = true);
    _pendingTap = Timer(_morphDuration, () {
      _pendingTap = null;
      if (!mounted) return;
      widget.onTap();
      setState(() => _pressed = false);
    });
  }

  @override
  void dispose() {
    _pendingTap?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = AppResponsive.value(context, 104);
    final slot = AppResponsive.value(context, 76);
    final tile = AppResponsive.value(context, _pressed ? 60 : 48);
    return Semantics(
      button: true,
      label: widget.label,
      excludeSemantics: true,
      child: InkWell(
        onTap: _handleTap,
        onTapDown: (_) => _setPressed(true),
        onTapCancel: () => _setPressed(false),
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 24)),
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: size, minHeight: size),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: slot,
                height: slot,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    AnimatedOpacity(
                      key: ValueKey('captureRing.${widget.label}'),
                      opacity: _pressed ? 1 : 0,
                      duration: _morphDuration,
                      curve: Curves.easeOut,
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.green,
                            width: AppResponsive.value(context, 3),
                          ),
                        ),
                      ),
                    ),
                    AnimatedContainer(
                      key: ValueKey('captureTile.${widget.label}'),
                      duration: _morphDuration,
                      curve: Curves.easeOut,
                      width: tile,
                      height: tile,
                      decoration: BoxDecoration(
                        color: _pressed ? AppColors.green : AppColors.softGreen,
                        borderRadius: BorderRadius.circular(
                          _pressed
                              ? tile / 2
                              : AppResponsive.value(context, 16),
                        ),
                      ),
                      child: Icon(
                        widget.icon,
                        color: _pressed ? AppColors.lime : AppColors.green,
                        size: AppResponsive.value(context, 24),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: AppResponsive.value(context, 6)),
              // Two lines at most so large text never overflows the row.
              Text(
                widget.label,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.green,
                  fontSize: AppResponsive.font(context, 12),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
