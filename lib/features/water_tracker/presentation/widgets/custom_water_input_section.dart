import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';

/// "Add your own amount" card with a millilitre input and an add action.
class CustomWaterInputSection extends StatefulWidget {
  const CustomWaterInputSection({
    super.key,
    required this.onAddWater,
    required this.onInvalidAmount,
  });

  final ValueChanged<int> onAddWater;

  /// Called when the user submits an empty or zero amount.
  final VoidCallback onInvalidAmount;

  @override
  State<CustomWaterInputSection> createState() =>
      _CustomWaterInputSectionState();
}

class _CustomWaterInputSectionState extends State<CustomWaterInputSection> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final amount = int.tryParse(_controller.text.trim());
    if (amount == null || amount <= 0) {
      widget.onInvalidAmount();
      return;
    }
    widget.onAddWater(amount);
    _controller.clear();
    FocusScope.of(context).unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final inputRadius = BorderRadius.circular(AppResponsive.value(context, 16));
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: inputRadius,
      borderSide: BorderSide(color: color),
    );

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(AppResponsive.value(context, 16)),
      decoration: BoxDecoration(
        color: AppColors.surfaceGreen,
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 30)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Add your own amount',
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(context, 16),
              fontWeight: FontWeight.w800,
              height: 1.45,
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 10)),
          TextField(
            controller: _controller,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            cursorColor: AppColors.green,
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(context, 13),
              fontWeight: FontWeight.w600,
            ),
            decoration: InputDecoration(
              isDense: true,
              hintText: 'Enter amount',
              hintStyle: TextStyle(
                color: AppColors.mutedGreen,
                fontSize: AppResponsive.font(context, 13),
              ),
              // Always visible, unlike suffixText, which hides when empty.
              suffixIcon: Padding(
                padding: EdgeInsets.only(
                  right: AppResponsive.value(context, 14),
                ),
                child: Text(
                  'ml',
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: AppResponsive.font(context, 13),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              suffixIconConstraints: const BoxConstraints(),
              filled: true,
              fillColor: AppColors.cream,
              constraints: BoxConstraints(
                minHeight: AppResponsive.value(context, 46),
              ),
              contentPadding: EdgeInsets.symmetric(
                horizontal: AppResponsive.value(context, 14),
                vertical: AppResponsive.value(context, 14),
              ),
              border: border(AppColors.borderGreen),
              enabledBorder: border(AppColors.borderGreen),
              focusedBorder: border(AppColors.green),
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 10)),
          _AddWaterButton(onTap: _submit),
        ],
      ),
    );
  }
}

class _AddWaterButton extends StatelessWidget {
  const _AddWaterButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final iconSize = AppResponsive.value(context, 36);

    return Semantics(
      button: true,
      label: 'Add water',
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(100),
          child: Ink(
            height: AppResponsive.value(context, 52),
            padding: EdgeInsets.only(
              left: AppResponsive.value(context, 20),
              right: AppResponsive.value(context, 8),
            ),
            decoration: BoxDecoration(
              color: AppColors.green,
              borderRadius: BorderRadius.circular(100),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Add water',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.lime,
                      fontSize: AppResponsive.font(context, 14),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Container(
                  width: iconSize,
                  height: iconSize,
                  decoration: const BoxDecoration(
                    color: AppColors.lime,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.add,
                    color: AppColors.green,
                    size: AppResponsive.value(context, 20),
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
