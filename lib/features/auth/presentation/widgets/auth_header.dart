import 'package:flutter/material.dart';

import '../../../../core/widgets/app_green_header.dart';

/// Green header shared by Sign In and Sign Up (Figma 206:5590 / 206:5632):
/// back action, "YOUR ACCOUNT" eyebrow, left-aligned title and subtitle.
class AuthHeader extends StatelessWidget {
  const AuthHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onBack,
  });

  /// Header body height below the status bar.
  static const double height = 192;

  final String title;
  final String subtitle;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return AppGreenHeader(
      title: title,
      subtitle: subtitle,
      eyebrow: 'YOUR ACCOUNT',
      onBack: onBack,
      height: height,
      // Below the back row: eyebrow, title and subtitle centres at Figma's
      // 99 / 134 / 169 (390 reference, status bar 44).
      alignment: const Alignment(-1, -.88),
      maxTextScale: 1.15,
      horizontalPadding: 20,
      subtitleSize: 12.5,
      eyebrowGap: 12,
      subtitleGap: 11.5,
    );
  }
}
