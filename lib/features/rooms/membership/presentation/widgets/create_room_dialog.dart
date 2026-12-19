import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/utils/validation.dart';
import '../../../../../shared/widgets/app_button.dart';
import '../../../../../shared/widgets/app_text_field.dart';

/// What the user typed when creating a room.
class CreateRoomResult {
  const CreateRoomResult({required this.name, this.upiId});

  final String name;
  final String? upiId;
}

class CreateRoomDialog extends StatefulWidget {
  const CreateRoomDialog({super.key, this.initialUpiId});

  /// Prefills the UPI field when the user already gave one for another room.
  final String? initialUpiId;

  static Future<CreateRoomResult?> show(
    BuildContext context, {
    String? initialUpiId,
  }) {
    return showDialog<CreateRoomResult>(
      context: context,
      builder: (_) => CreateRoomDialog(initialUpiId: initialUpiId),
    );
  }

  @override
  State<CreateRoomDialog> createState() => _CreateRoomDialogState();
}

class _CreateRoomDialogState extends State<CreateRoomDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  late final TextEditingController _upiController = TextEditingController(
    text: widget.initialUpiId ?? '',
  );

  @override
  void dispose() {
    _nameController.dispose();
    _upiController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    final String upiId = _upiController.text.trim();
    Navigator.of(context).pop(
      CreateRoomResult(
        name: _nameController.text.trim(),
        upiId: upiId.isEmpty ? null : upiId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
      child: Dialog(
        backgroundColor: AppColors.lightBackground,
        shape: RoundedRectangleBorder(borderRadius: AppRadii.panel),
        insetPadding: const EdgeInsets.symmetric(horizontal: 30),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Create Room',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.lightTextPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Share the invite code with your roommates so they can '
                    'add what they buy.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.lightTextSecondary,
                    ),
                  ),
                  const SizedBox(height: 20),
                  AppTextField(
                    controller: _nameController,
                    hint: 'Room name (e.g. Our Room)',
                    prefixIcon: Icons.meeting_room_outlined,
                    textInputAction: TextInputAction.next,
                    validator: (value) =>
                        Validators.required(value, field: 'Room name'),
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _upiController,
                    hint: 'Your UPI ID (optional)',
                    prefixIcon: Icons.currency_rupee,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _submit(),
                    validator: Validators.upiId,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Roommates need this to pay you back. You can add it '
                    'later.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.lightTextSecondary,
                    ),
                  ),
                  const SizedBox(height: 24),
                  AppButton(label: 'Create Room', onPressed: _submit),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text(
                      'Cancel',
                      style: TextStyle(color: AppColors.lightTextSecondary),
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
