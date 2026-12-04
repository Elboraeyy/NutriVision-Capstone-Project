import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// A round avatar: the user's [photo] when they added one, otherwise a
/// person icon on peach (owner request, 2026-12-04).
class AppAvatar extends StatelessWidget {
  const AppAvatar({
    super.key,
    required this.size,
    this.photo,
    this.borderColor = AppColors.darkGreen,
    this.borderWidth = 1.5,
  });

  final double size;
  final Uint8List? photo;
  final Color borderColor;
  final double borderWidth;

  @override
  Widget build(BuildContext context) {
    final image = photo;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 260),
      child: Container(
        key: ValueKey(image?.length ?? 0),
        width: size,
        height: size,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AppColors.peach,
          shape: BoxShape.circle,
          border: Border.all(color: borderColor, width: borderWidth),
        ),
        child: image == null
            ? Icon(
                Icons.person_rounded,
                color: AppColors.green,
                size: size * .53,
              )
            : Image.memory(
                image,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) => Icon(
                  Icons.person_rounded,
                  color: AppColors.green,
                  size: size * .53,
                ),
              ),
      ),
    );
  }
}
