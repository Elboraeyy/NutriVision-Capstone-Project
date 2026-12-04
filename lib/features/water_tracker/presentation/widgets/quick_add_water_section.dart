import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';

class QuickAddWaterSection extends StatelessWidget {
  const QuickAddWaterSection({
    super.key,
    required this.selectedAmountMl,
    required this.onAddWater,
  });

  static const List<int> amountsMl = [150, 250, 500];

  final int selectedAmountMl;
  final ValueChanged<int> onAddWater;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Quick add',
          style: TextStyle(
            color: AppColors.darkGreen,
            fontSize: AppResponsive.font(context, 16),
            fontWeight: FontWeight.w800,
            height: 1.45,
          ),
        ),
        SizedBox(height: AppResponsive.value(context, 10)),
        Row(
          children: [
            for (final amount in amountsMl) ...[
              if (amount != amountsMl.first)
                SizedBox(width: AppResponsive.value(context, 8)),
              Expanded(
                child: _QuickAddButton(
                  amountMl: amount,
                  isSelected: selectedAmountMl == amount,
                  onTap: () => onAddWater(amount),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _QuickAddButton extends StatelessWidget {
  const _QuickAddButton({
    required this.amountMl,
    required this.isSelected,
    required this.onTap,
  });

  final int amountMl;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final backgroundColor = isSelected
        ? AppColors.green
        : AppColors.surfaceGreen;
    final textColor = isSelected ? Colors.white : AppColors.green;
    final iconColor = isSelected ? AppColors.lime : AppColors.green;
    final radius = BorderRadius.circular(AppResponsive.value(context, 16));

    return Semantics(
      button: true,
      selected: isSelected,
      label: 'Add $amountMl ml water',
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Ink(
            // Grows with large text instead of clipping the label.
            padding: EdgeInsets.symmetric(
              vertical: AppResponsive.value(context, 4),
            ),
            decoration: BoxDecoration(
              color: backgroundColor,
              borderRadius: radius,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: AppResponsive.value(context, 64 - 8),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.add,
                    color: iconColor,
                    size: AppResponsive.value(context, 16),
                  ),
                  SizedBox(height: AppResponsive.value(context, 3)),
                  Text(
                    '$amountMl ml',
                    maxLines: 1,
                    style: TextStyle(
                      color: textColor,
                      fontSize: AppResponsive.font(context, 13),
                      fontWeight: FontWeight.w700,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
