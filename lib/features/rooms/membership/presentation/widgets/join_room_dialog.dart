import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/utils/validation.dart';
import '../../../../../shared/widgets/app_button.dart';
import '../../../../../shared/widgets/app_text_field.dart';
import '../../domain/invite_code_generator.dart';

/// What the user typed when joining a room.
class JoinRoomResult {
  const JoinRoomResult({required this.code, this.upiId});

  final String code;
  final String? upiId;
}

class JoinRoomDialog extends StatefulWidget {
  const JoinRoomDialog({super.key, this.initialUpiId});

  final String? initialUpiId;

  static Future<JoinRoomResult?> show(
    BuildContext context, {
    String? initialUpiId,
  }) {
    return showDialog<JoinRoomResult>(
      context: context,
      builder: (_) => JoinRoomDialog(initialUpiId: initialUpiId),
    );
  }

  @override
  State<JoinRoomDialog> createState() => _JoinRoomDialogState();
}

class _JoinRoomDialogState extends State<JoinRoomDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _codeController = TextEditingController();
  late final TextEditingController _upiController = TextEditingController(
    text: widget.initialUpiId ?? '',
  );

  @override
  void dispose() {
    _codeController.dispose();
    _upiController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    final String upiId = _upiController.text.trim();
    Navigator.of(context).pop(
      JoinRoomResult(
        code: InviteCodeGenerator.normalize(_codeController.text),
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
                    'Join a Room',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.lightTextPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Enter the 6-character code your roommate shared.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.lightTextSecondary,
                    ),
                  ),
                  const SizedBox(height: 20),
                  AppTextField(
                    controller: _codeController,
                    hint: 'Invite code',
                    prefixIcon: Icons.vpn_key_outlined,
                    textCapitalization: TextCapitalization.characters,
                    textInputAction: TextInputAction.next,
                    inputFormatters: [
                      UpperCaseTextFormatter(),
                      LengthLimitingTextInputFormatter(8),
                    ],
                    validator: InviteCodeGenerator.validate,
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
                  const SizedBox(height: 24),
                  AppButton(label: 'Join Room', onPressed: _submit),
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

/// Invite codes are always uppercase; typing them in lowercase should still
/// work without the field looking wrong.
class UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return TextEditingValue(
      text: newValue.text.toUpperCase(),
      selection: newValue.selection,
    );
  }
}
