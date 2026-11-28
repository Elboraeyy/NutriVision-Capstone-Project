import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';

class CameraScannerHeader extends StatelessWidget {
  const CameraScannerHeader({
    super.key,
    required this.headerHeight,
    required this.onBack,
  });

  final double headerHeight;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return Container(
      width: double.infinity,
      height: topInset + AppResponsive.value(context, headerHeight),
      padding: EdgeInsets.fromLTRB(
        AppResponsive.value(context, 20),
        topInset + AppResponsive.value(context, 10),
        AppResponsive.value(context, 20),
        AppResponsive.value(context, 18),
      ),
      decoration: BoxDecoration(
        color: AppColors.green,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(AppResponsive.value(context, 38)),
          bottomRight: Radius.circular(AppResponsive.value(context, 38)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: onBack,
                  borderRadius: BorderRadius.circular(20),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: AppResponsive.value(context, 4),
                      vertical: AppResponsive.value(context, 4),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: Colors.white,
                          size: AppResponsive.value(context, 15),
                        ),
                        SizedBox(width: AppResponsive.value(context, 6)),
                        Text(
                          'Back',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: AppResponsive.font(context, 13),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: AppResponsive.value(context, 10),
                  vertical: AppResponsive.value(context, 4),
                ),
                decoration: BoxDecoration(
                  color: AppColors.softGreen.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.center_focus_strong_rounded,
                      color: AppColors.lime,
                      size: AppResponsive.value(context, 13),
                    ),
                    SizedBox(width: AppResponsive.value(context, 4)),
                    Text(
                      'SCANNER',
                      style: TextStyle(
                        color: AppColors.lime,
                        fontSize: AppResponsive.font(context, 10),
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: AppResponsive.value(context, 10)),
          Center(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'Scan your meal',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: AppResponsive.font(context, 26),
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                    ),
                  ),
                ),
                SizedBox(height: AppResponsive.value(context, 4)),
                Text(
                  'A quick photo. A clearer food diary.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.softGreen,
                    fontSize: AppResponsive.font(context, 13),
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

class ScannerViewfinder extends StatefulWidget {
  const ScannerViewfinder({super.key});

  @override
  State<ScannerViewfinder> createState() => _ScannerViewfinderState();
}

class _ScannerViewfinderState extends State<ScannerViewfinder> {
  bool _flashOn = false;
  bool _zoom2x = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 24)),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkGreen.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 24)),
        child: Stack(
          alignment: Alignment.bottomCenter,
          children: [
            AnimatedScale(
              scale: _zoom2x ? 1.18 : 1.0,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              child: Image.network(
                'https://images.unsplash.com/photo-1547592180-85f173990554'
                '?auto=format&fit=crop&w=900&q=85',
                height: AppResponsive.value(context, 320),
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) {
                  return Container(
                    height: AppResponsive.value(context, 320),
                    color: AppColors.softGreen,
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.restaurant_rounded,
                      size: AppResponsive.value(context, 54),
                      color: AppColors.green,
                    ),
                  );
                },
              ),
            ),
            Positioned(
              top: AppResponsive.value(context, 12),
              right: AppResponsive.value(context, 12),
              child: Container(
                decoration: BoxDecoration(
                  color: _flashOn
                      ? AppColors.lime
                      : AppColors.darkGreen.withValues(alpha: 0.8),
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  tooltip: _flashOn ? 'Turn flash off' : 'Turn flash on',
                  onPressed: () => setState(() => _flashOn = !_flashOn),
                  icon: Icon(
                    _flashOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                    color: _flashOn ? AppColors.darkGreen : Colors.white,
                    size: AppResponsive.value(context, 18),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: AppResponsive.value(context, 14),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => setState(() => _zoom2x = !_zoom2x),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: AppResponsive.value(context, 14),
                      vertical: AppResponsive.value(context, 8),
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.darkGreen.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${_zoom2x ? '2×' : '1×'} zoom · AI ready',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: AppResponsive.font(context, 11),
                        fontWeight: FontWeight.w700,
                      ),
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
