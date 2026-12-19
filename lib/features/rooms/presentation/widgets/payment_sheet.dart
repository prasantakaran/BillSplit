import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../shared/widgets/app_snackbar.dart';
import '../../domain/cycle_id.dart';
import '../../domain/models/room_payment.dart';
import '../../domain/models/settlement_transfer.dart';
import '../../domain/money.dart';
import '../../domain/repositories/room_cycles_repository.dart';
import '../../domain/services/payment_ledger.dart';
import 'history_style.dart';

Future<void> showPaymentSheet(
  BuildContext context, {
  required String roomId,
  required PaymentLedger ledger,
  required String myUid,
  required String payer,
  SettlementTransfer? transfer,
  RoomPayment? receipt,
}) async {
  assert((transfer == null) != (receipt == null));
  final repository = context.read<RoomCyclesRepository?>();
  if (repository == null) {
    AppSnackbar.showError(context, 'Sign in to confirm payments.');
    return;
  }
  final result = await showModalBottomSheet<PaymentOutcome>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    isDismissible: false,
    enableDrag: false,
    builder: (_) => _PaymentSheet(
      monthLabel: CycleId.label(ledger.cycleId),
      payer: payer,
      transfer: transfer,
      receipt: receipt,
      submit: (amount, method, note) => repository.submitPayment(
        roomId: roomId,
        request: receipt != null
            ? ledger.reverse(myUid, receipt, note)
            : ledger.confirm(
                uid: myUid,
                transfer: transfer!,
                amountPaise: amount,
                method: method,
                note: note,
              ),
      ),
    ),
  );
  if (!context.mounted || result == null) return;
  switch (result) {
    case PaymentOutcome.confirmed:
      AppSnackbar.showSuccess(
        context,
        receipt == null ? 'Payment received.' : 'Payment reversed.',
      );
    case PaymentOutcome.queued:
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Awaiting server confirmation. The balance will update when verified.',
          ),
        ),
      );
    case PaymentOutcome.changed:
      AppSnackbar.showError(
        context,
        'The balance changed. Check the latest payments.',
      );
    case PaymentOutcome.rejected:
      AppSnackbar.showError(
        context,
        'This payment could not be confirmed. Check the room and month.',
      );
  }
}

class _PaymentSheet extends StatefulWidget {
  const _PaymentSheet({
    required this.monthLabel,
    required this.payer,
    required this.transfer,
    required this.receipt,
    required this.submit,
  });
  final String monthLabel;
  final String payer;
  final SettlementTransfer? transfer;
  final RoomPayment? receipt;
  final Future<PaymentOutcome> Function(int, PaymentMethod, String) submit;

  @override
  State<_PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<_PaymentSheet> {
  final _form = GlobalKey<FormState>();
  final _note = TextEditingController();
  late final int _limit =
      widget.transfer?.amountPaise ?? widget.receipt!.amountPaise;
  late final _amount = TextEditingController(
    text: '${_limit ~/ 100}.${(_limit % 100).toString().padLeft(2, '0')}',
  );
  PaymentMethod _method = PaymentMethod.cash;
  bool _busy = false;
  String? _error;
  bool get _reverse => widget.receipt != null;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await widget.submit(
        _reverse ? _limit : Money.parseRupees(_amount.text)!,
        _method,
        _note.text.trim(),
      );
      if (mounted) Navigator.pop(context, result);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error =
              'Could not verify the payment. Check your connection and payment history before retrying.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _reverse ? 'Reverse payment' : 'Confirm payment received',
                style: historyHeading.copyWith(fontSize: 20),
              ),
              const SizedBox(height: 4),
              Text(widget.monthLabel, style: historyCaption),
              const SizedBox(height: 14),
              Text('${widget.payer} → You', style: historyHeading),
              Text(
                '${_reverse ? "Received" : "Outstanding"}  ${historyMoney(_limit)}',
              ),
              const SizedBox(height: 12),
              Text(
                _reverse
                    ? 'This reopens the balance and keeps the original receipt in History. No money will be transferred.'
                    : 'Only confirm money you have already received. Enter a smaller amount for a partial payment.',
                style: historyCaption,
              ),
              const SizedBox(height: 16),
              if (!_reverse) ...[
                TextFormField(
                  controller: _amount,
                  enabled: !_busy,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Amount received',
                    prefixText: '₹ ',
                  ),
                  validator: (value) {
                    final amount = Money.parseRupees(value ?? '');
                    if (amount == null || amount < 1) {
                      return 'Enter a positive amount with up to two decimals';
                    }
                    if (amount > _limit) {
                      return 'Amount exceeds the outstanding balance';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                const Text('Payment method'),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final method in PaymentMethod.values)
                      ChoiceChip(
                        label: Text(method.label),
                        selected: _method == method,
                        onSelected: _busy
                            ? null
                            : (_) => setState(() => _method = method),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              TextFormField(
                controller: _note,
                enabled: !_busy,
                maxLength: 200,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: _reverse
                      ? 'Reason for reversal'
                      : 'Note (optional)',
                  helperText: 'Visible to room members',
                ),
                validator: (value) => _reverse && (value ?? '').trim().isEmpty
                    ? 'Enter a reason'
                    : null,
              ),
              if (_error != null)
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _busy ? null : _submit,
                child: Text(
                  _busy
                      ? 'Verifying…'
                      : _reverse
                      ? 'Confirm reversal'
                      : 'Confirm received',
                ),
              ),
              TextButton(
                onPressed: _busy ? null : () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
