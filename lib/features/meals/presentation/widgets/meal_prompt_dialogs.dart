import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/meal_food_item.dart';

/// Single-field text prompt used by the meal review ("Make it your meal").
/// The dialog owns its [TextEditingController], so it is disposed only after
/// the closing animation, never while the field is still on screen.
Future<String?> showMealTextPrompt(
  BuildContext context, {
  required String title,
  required String initialValue,
  required String hintText,
  String confirmLabel = 'Save',
  TextInputType? keyboardType,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _MealTextPromptDialog(
      title: title,
      initialValue: initialValue,
      hintText: hintText,
      confirmLabel: confirmLabel,
      keyboardType: keyboardType,
    ),
  );
}

class _MealTextPromptDialog extends StatefulWidget {
  const _MealTextPromptDialog({
    required this.title,
    required this.initialValue,
    required this.hintText,
    required this.confirmLabel,
    this.keyboardType,
  });

  final String title;
  final String initialValue;
  final String hintText;
  final String confirmLabel;
  final TextInputType? keyboardType;

  @override
  State<_MealTextPromptDialog> createState() => _MealTextPromptDialogState();
}

class _MealTextPromptDialogState extends State<_MealTextPromptDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialValue,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.cream,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: widget.keyboardType,
        decoration: InputDecoration(hintText: widget.hintText),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

/// "Add a missed food": asks for one ingredient and its portion in grams and
/// returns it as a [MealFoodItem], or null when cancelled. Macros are left at
/// the item defaults so the meals bloc can look the name up in the food
/// database.
Future<MealFoodItem?> showAddMissedFoodDialog(BuildContext context) {
  return showDialog<MealFoodItem>(
    context: context,
    builder: (_) => const _AddMissedFoodDialog(),
  );
}

class _AddMissedFoodDialog extends StatefulWidget {
  const _AddMissedFoodDialog();

  @override
  State<_AddMissedFoodDialog> createState() => _AddMissedFoodDialogState();
}

class _AddMissedFoodDialogState extends State<_AddMissedFoodDialog> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _amount = TextEditingController(text: '100');
  String? _nameError;
  String? _amountError;

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    final amount = double.tryParse(_amount.text.trim());
    setState(() {
      _nameError = name.isEmpty ? 'Enter the ingredient name' : null;
      _amountError = amount == null || amount <= 0
          ? 'Enter grams greater than 0'
          : null;
    });
    if (_nameError != null || _amountError != null) return;
    Navigator.pop(
      context,
      MealFoodItem(
        name: name,
        amount: amount!.toStringAsFixed(
          amount.truncateToDouble() == amount ? 0 : 1,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.cream,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text('Add a missed food'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const ValueKey('missedFoodName'),
            controller: _name,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: 'Ingredient',
              hintText: 'e.g. Olive oil',
              errorText: _nameError,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('missedFoodAmount'),
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: 'Amount (g)',
              errorText: _amountError,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(onPressed: _submit, child: const Text('Add')),
      ],
    );
  }
}
