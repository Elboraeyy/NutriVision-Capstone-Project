import 'package:flutter/material.dart';

/// NutriVision design palette shared by every feature.
abstract final class AppColors {
  static const green = Color(0xFF2A5240);
  static const darkGreen = Color(0xFF203E30);
  static const cream = Color(0xFFF7F4EC);
  static const softGreen = Color(0xFFE1E8D6);
  static const lime = Color(0xFFB7D45A);
  static const yellow = Color(0xFFF1E6B9);
  static const peach = Color(0xFFF2D7C8);
  static const mutedGreen = Color(0xFF657363);
  static const borderGreen = Color(0xFFB9C8A6);

  /// Pale green card surface, e.g. the Home "Today's nutrition" card.
  static const surfaceGreen = Color(0xFFEDF0E1);

  /// Unfilled segment or track on soft green surfaces.
  static const trackGreen = Color(0xFFCAD5BF);
  static const errorRed = Color(0xFFC64F45);

  /// Light grey of the assistant's chat bubbles.
  static const chatGrey = Color(0xFFEBECE7);
}
