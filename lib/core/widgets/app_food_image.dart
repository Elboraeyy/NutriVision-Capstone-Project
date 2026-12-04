import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Circular food photo with an icon fallback for meals without an image.
class AppFoodImage extends StatelessWidget {
  const AppFoodImage({
    super.key,
    required this.imageUrl,
    required this.size,
    required this.fallbackIcon,
    this.fallbackColor = AppColors.green,
    this.fallbackBackground = AppColors.cream,
  });

  final String imageUrl;
  final double size;
  final IconData fallbackIcon;
  final Color fallbackColor;
  final Color fallbackBackground;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      color: fallbackBackground,
      alignment: Alignment.center,
      child: Icon(fallbackIcon, color: fallbackColor, size: size * .46),
    );
    Widget child = fallback;
    if (imageUrl.startsWith('http')) {
      child = Image.network(
        imageUrl,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      );
    } else if (imageUrl.startsWith('assets/')) {
      child = Image.asset(
        imageUrl,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      );
    }
    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: ClipOval(child: child),
      ),
    );
  }
}
