import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_responsive.dart';

/// Shared styled text field used by forms throughout the app (Figma Sign In
/// and Sign Up: 12 bold label, 50 high surface-green field).
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.label,
    this.hintText,
    this.controller,
    this.focusNode,
    this.keyboardType,
    this.obscureText = false,
    this.onToggleObscure,
    this.suffixIcon,
    this.maxLength,
    this.maxLengthMessage,
  });

  /// Optional length limit. Input is never cut off (a pasted value stays
  /// visible); instead [maxLengthMessage] appears below the field while the
  /// text is too long, and the form's validation blocks submitting.
  final int? maxLength;

  /// Shown below the field while the text exceeds [maxLength].
  final String? maxLengthMessage;

  final String label;
  final String? hintText;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final TextInputType? keyboardType;
  final bool obscureText;
  final VoidCallback? onToggleObscure;
  final Widget? suffixIcon;

  @override
  Widget build(BuildContext context) {
    final scale = AppResponsive.scale(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: AppColors.darkGreen,
            fontSize: AppResponsive.font(context, 12),
            fontWeight: FontWeight.w700,
          ),
        ),
        SizedBox(height: AppResponsive.value(context, 6)),
        TextFormField(
          controller: controller,
          focusNode: focusNode,
          keyboardType: keyboardType,
          obscureText: obscureText,
          maxLength: maxLength,
          maxLengthEnforcement: MaxLengthEnforcement.none,
          // No counter while the text fits, so the Figma layout is unchanged.
          buildCounter:
              (
                context, {
                required currentLength,
                required isFocused,
                required maxLength,
              }) {
                if (maxLength == null || currentLength <= maxLength) {
                  return null;
                }
                return Text(
                  maxLengthMessage ?? '$currentLength / $maxLength',
                  style: TextStyle(
                    color: AppColors.errorRed,
                    fontSize: AppResponsive.font(context, 12),
                    fontWeight: FontWeight.w600,
                  ),
                );
              },
          cursorColor: AppColors.green,
          textAlignVertical: TextAlignVertical.center,
          style: TextStyle(
            color: AppColors.darkGreen,
            fontSize: AppResponsive.font(context, 14.5),
            fontWeight: FontWeight.w500,
          ),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: TextStyle(
              color: AppColors.mutedGreen,
              fontSize: AppResponsive.font(context, 14.5),
            ),
            // 50 high at the default text size; grows with large text.
            contentPadding: EdgeInsets.symmetric(
              horizontal: AppResponsive.value(context, 16),
              vertical: AppResponsive.value(context, 14.5),
            ),
            suffixIcon:
                suffixIcon ??
                (onToggleObscure == null
                    ? null
                    : IconButton(
                        onPressed: onToggleObscure,
                        icon: Icon(
                          obscureText
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          color: AppColors.green,
                          size: 21 * scale,
                        ),
                      )),
            filled: true,
            fillColor: AppColors.surfaceGreen,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(
                AppResponsive.value(context, 18),
              ),
              borderSide: const BorderSide(color: AppColors.borderGreen),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(
                AppResponsive.value(context, 18),
              ),
              borderSide: const BorderSide(color: AppColors.green),
            ),
          ),
        ),
      ],
    );
  }
}
