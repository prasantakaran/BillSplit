import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../shared/presentation/room_style.dart';
import '../../domain/models/room_payment.dart';
import '../../domain/models/settlement_transfer.dart';
import '../../domain/services/payment_ledger.dart';
import 'payment_sheet.dart';
import 'payment_stamp.dart';

class PendingPayment extends StatelessWidget {
  const PendingPayment({
    super.key,
    required this.transfer,
    required this.ledger,
    required this.roomId,
    required this.myUid,
    required this.nameOf,
  });
  final SettlementTransfer transfer;
  final PaymentLedger ledger;
  final String roomId;
  final String myUid;
  final String Function(String) nameOf;

  @override
  Widget build(BuildContext context) {
    final paying = transfer.fromUid == myUid;
    final receiving = transfer.toUid == myUid;
    final color = paying
        ? AppColors.negativeAmount
        : receiving
        ? AppColors.positiveAmount
        : AppColors.lightTextSecondary;
    final from = nameOf(transfer.fromUid);
    final to = receiving ? 'you' : nameOf(transfer.toUid);
    return Row(
      children: [
        Expanded(
          child: Text(
            paying ? 'You pay $to' : '$from pays $to',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              roomMoney(transfer.amountPaise),
              style: TextStyle(color: color, fontWeight: FontWeight.w700),
            ),
          ),
        ),
        if (ledger.canConfirm(myUid, transfer)) ...[
          const SizedBox(width: 8),
          FilledButton(
            onPressed: () => showPaymentSheet(
              context,
              roomId: roomId,
              ledger: ledger,
              myUid: myUid,
              payer: from,
              transfer: transfer,
            ),
            style: FilledButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: AppColors.brandBlue,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              minimumSize: const Size(64, 36),
            ),
            child: const Text('Clear', style: TextStyle(fontSize: 13)),
          ),
        ],
      ],
    );
  }
}

class PaymentReceipt extends StatelessWidget {
  const PaymentReceipt({
    super.key,
    required this.receipt,
    required this.myUid,
    required this.nameOf,
    this.reversed = false,
  });
  final RoomPayment receipt;
  final String myUid;
  final String Function(String) nameOf;
  final bool reversed;

  @override
  Widget build(BuildContext context) {
    final from = receipt.fromUid == myUid ? 'You' : nameOf(receipt.fromUid);
    final receiving = receipt.toUid == myUid;
    final to = receiving ? 'you' : nameOf(receipt.toUid);
    return Row(
      children: [
        Expanded(
          child: Text(
            '$from paid $to  ${roomMoney(receipt.amountPaise)}',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
              color: reversed
                  ? AppColors.lightTextSecondary
                  : AppColors.brandNavy,
            ),
          ),
        ),
        const SizedBox(width: 6),
        PaymentStamp(
          label: reversed
              ? 'REVERSED'
              : receiving
              ? 'RECEIVED'
              : 'PAID',
          color: reversed
              ? AppColors.lightTextSecondary
              : AppColors.positiveAmount,
        ),
      ],
    );
  }
}
