import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/app_colors.dart';
import '../theme/app_responsive.dart';
import 'app_food_image.dart';
import 'app_motion.dart';

const double _kCardRadius = 30;

final NumberFormat _numberFormat = NumberFormat.decimalPattern();

/// Dark green AI meal suggestion card with an "Add to diary" action.
class AppMealSuggestionCard extends StatelessWidget {
  const AppMealSuggestionCard({
    super.key,
    required this.title,
    required this.description,
    required this.tag,
    required this.imageUrl,
    required this.calories,
    required this.proteinGrams,
    required this.carbsGrams,
    required this.fatGrams,
    required this.onTap,
    required this.onAddToDiary,
    this.onRefresh,
    this.refreshLabel = 'Suggest another meal',
    this.label = 'AI suggestion',
  });

  final String title;
  final String description;
  final String tag;
  final String imageUrl;
  final int calories;
  final int proteinGrams;
  final int carbsGrams;
  final int fatGrams;
  final VoidCallback onTap;

  /// Null while the suggestion is being added, which disables the action.
  final VoidCallback? onAddToDiary;

  /// Optional lime "suggest another" circle at the bottom left (AI
  /// Conversation); hidden when null.
  final VoidCallback? onRefresh;
  final String refreshLabel;

  /// The small heading, "AI suggestion" unless the suggestion is not from
  /// an AI model.
  final String label;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(
      AppResponsive.value(context, _kCardRadius),
    );
    final photo = AppResponsive.value(context, 100);
    final gap = SizedBox(height: AppResponsive.value(context, 12));

    return AppPressable(
      scale: .98,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Ink(
            padding: EdgeInsets.all(AppResponsive.value(context, 20)),
            decoration: BoxDecoration(
              color: AppColors.green,
              borderRadius: radius,
            ),
            child: Stack(
              children: [
                Positioned(
                  top: 0,
                  right: 0,
                  child: AppFoodImage(
                    imageUrl: imageUrl,
                    size: photo,
                    fallbackIcon: Icons.restaurant_menu_rounded,
                    fallbackColor: AppColors.lime,
                    fallbackBackground: AppColors.darkGreen,
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(right: photo + 8),
                      child: Wrap(
                        spacing: AppResponsive.value(context, 8),
                        runSpacing: AppResponsive.value(context, 6),
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            label,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: AppResponsive.font(context, 12),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: AppResponsive.value(context, 10),
                              vertical: AppResponsive.value(context, 5),
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.lime,
                              borderRadius: BorderRadius.circular(100),
                            ),
                            child: Text(
                              tag,
                              style: TextStyle(
                                color: AppColors.green,
                                fontSize: AppResponsive.font(context, 11),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    gap,
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: AppResponsive.value(context, 64),
                      ),
                      child: Padding(
                        padding: EdgeInsets.only(right: photo - 4),
                        child: Text(
                          title,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: AppResponsive.font(context, 22),
                            fontWeight: FontWeight.w800,
                            height: 1.15,
                          ),
                        ),
                      ),
                    ),
                    gap,
                    Text(
                      description,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: AppResponsive.font(context, 13),
                        height: 1.5,
                      ),
                    ),
                    gap,
                    Text(
                      'Est. ${_numberFormat.format(calories)} kcal · '
                      '$proteinGrams g protein\n'
                      '$carbsGrams g carbs · $fatGrams g fat',
                      style: TextStyle(
                        color: AppColors.softGreen,
                        fontSize: AppResponsive.font(context, 12),
                        height: 1.35,
                      ),
                    ),
                    gap,
                    if (onRefresh == null)
                      Align(
                        alignment: Alignment.centerRight,
                        child: _AddToDiaryButton(onPressed: onAddToDiary),
                      )
                    else
                      Row(
                        children: [
                          _RefreshButton(
                            label: refreshLabel,
                            onPressed: onRefresh!,
                          ),
                          const Spacer(),
                          _AddToDiaryButton(onPressed: onAddToDiary),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RefreshButton extends StatelessWidget {
  const _RefreshButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final size = AppResponsive.value(context, 40);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: SizedBox(
        width: AppResponsive.value(context, 44),
        height: AppResponsive.value(context, 44),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Material(
            color: AppColors.lime,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onPressed,
              child: SizedBox(
                width: size,
                height: size,
                child: Icon(
                  Icons.sync_rounded,
                  color: AppColors.green,
                  size: AppResponsive.value(context, 22),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AddToDiaryButton extends StatelessWidget {
  const _AddToDiaryButton({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final circle = AppResponsive.value(context, 20);
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: 'Add to diary',
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(100),
          child: Ink(
            height: AppResponsive.value(context, 36),
            padding: EdgeInsets.only(
              left: AppResponsive.value(context, 18),
              right: AppResponsive.value(context, 8),
            ),
            decoration: BoxDecoration(
              color: onPressed == null
                  ? AppColors.lime.withValues(alpha: .6)
                  : AppColors.lime,
              borderRadius: BorderRadius.circular(100),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Add to diary',
                  style: TextStyle(
                    color: AppColors.green,
                    fontSize: AppResponsive.font(context, 12),
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(width: AppResponsive.value(context, 6)),
                Container(
                  width: circle,
                  height: circle,
                  decoration: const BoxDecoration(
                    color: AppColors.green,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.check_rounded,
                    color: AppColors.lime,
                    size: AppResponsive.value(context, 14),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
