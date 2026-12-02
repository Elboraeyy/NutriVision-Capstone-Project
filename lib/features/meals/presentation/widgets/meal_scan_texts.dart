import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/meal_scan_exception.dart';

/// The message shown when a meal photo could not be analyzed.
String mealScanFailureMessage(MealScanFailure failure) => switch (failure) {
  MealScanFailure.notFood =>
    'That doesn’t look like a meal. Try another photo of your food.',
  MealScanFailure.unavailable =>
    'The AI service isn’t available right now. Try again, or log food '
        'manually.',
  MealScanFailure.quota =>
    'The AI service is busy right now (its free limit is used up). Try again '
        'later, or log food manually.',
  MealScanFailure.unreadable => 'We couldn’t read that photo. Try another one.',
  MealScanFailure.permissionDenied =>
    'Allow camera or photo access in your device settings to scan a meal.',
};

/// Asks once whether the meal photo may be sent to the AI service. Completes
/// with true (allowed), false, or null (dismissed).
Future<bool?> showMealPhotoConsentDialog(BuildContext context) {
  return showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppColors.cream,
      title: const Text(
        'Send this photo to an AI service?',
        style: TextStyle(
          color: AppColors.darkGreen,
          fontWeight: FontWeight.w800,
        ),
      ),
      content: const Text(
        'To estimate your meal, NutriVision sends the photo to Google '
        'Gemini, an AI service. NutriVision does not save the photo. Google’s '
        'free service may use what it receives to improve its products, so '
        'avoid photos with people or personal details. Your name and email '
        'are not sent. You can always log food manually instead.',
        style: TextStyle(color: AppColors.darkGreen, height: 1.4),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text(
            'Not now',
            style: TextStyle(color: AppColors.darkGreen),
          ),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.green,
            foregroundColor: Colors.white,
          ),
          child: const Text('Allow and continue'),
        ),
      ],
    ),
  );
}
