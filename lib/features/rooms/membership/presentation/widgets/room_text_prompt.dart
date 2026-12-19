import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../shared/widgets/app_text_field.dart';

class RoomTextPrompt extends StatefulWidget {
  const RoomTextPrompt({
    super.key,
    required this.title,
    required this.hint,
    required this.icon,
    required this.initial,
    required this.allowEmpty,
    this.validator,
  });

  final String title;
  final String hint;
  final IconData icon;
  final String initial;
  final bool allowEmpty;
  final String? Function(String?)? validator;

  @override
  State<RoomTextPrompt> createState() => _RoomTextPromptState();
}

class _RoomTextPromptState extends State<RoomTextPrompt> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final String value = _controller.text.trim();
    if (value.isEmpty && !widget.allowEmpty) {
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.lightBackground,
      shape: RoundedRectangleBorder(borderRadius: AppRadii.panel),
      title: Text(
        widget.title,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: AppColors.lightTextPrimary,
        ),
      ),
      content: Form(
        key: _formKey,
        child: AppTextField(
          controller: _controller,
          hint: widget.hint,
          prefixIcon: widget.icon,
          validator: widget.validator,
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => _save(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(
            'Cancel',
            style: TextStyle(color: AppColors.lightTextSecondary),
          ),
        ),
        FilledButton(
          onPressed: _save,
          style: FilledButton.styleFrom(backgroundColor: AppColors.brandBlue),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
