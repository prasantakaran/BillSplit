import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../settlements/domain/services/payment_ledger.dart';
import '../../../settlements/presentation/widgets/payment_rows.dart';
import '../../../shared/presentation/room_style.dart';

class CycleHeaderCard extends StatelessWidget {
  const CycleHeaderCard({
    super.key,
    required this.cycleLabel,
    required this.ledger,
    required this.myUid,
    required this.nameOf,
  });

  final String cycleLabel;
  final PaymentLedger ledger;
  final String myUid;
  final String Function(String) nameOf;

  @override
  Widget build(BuildContext context) {
    final result = ledger.result;
    final balance = result.balanceOf(myUid);
    final transfers = result.transfersFor(myUid);
    final receipt = ledger.confirmed
        .where((p) => p.fromUid == myUid || p.toUid == myUid)
        .firstOrNull;
    final settled = balance?.isSettled ?? false;
    final receiving = balance?.isOwed ?? false;
    final color = receiving
        ? AppColors.positiveAmount
        : AppColors.negativeAmount;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.lightSurface,
        borderRadius: AppRadii.panel,
        border: Border.all(color: AppColors.lightBorder),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(
                Icons.calendar_month_outlined,
                size: 14,
                color: AppColors.lightTextSecondary,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(cycleLabel, style: roomCaption),
                ),
              ),
              const SizedBox(width: 8),
              if (settled)
                const Text('Settled', style: roomCaption)
              else if (balance != null)
                Text(receiving ? 'To Receive' : 'To Pay', style: roomCaption),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Spent ${roomMoney(result.totalSpentPaise)}',
                    style: roomHeading.copyWith(fontSize: 14),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (balance != null && !settled)
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      roomMoney(balance.netPaise.abs()),
                      style: roomHeading.copyWith(color: color),
                    ),
                  ),
                ),
            ],
          ),
          if (transfers.isNotEmpty || receipt != null) ...[
            const SizedBox(height: 4),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 84),
              child: SingleChildScrollView(
                primary: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final transfer in transfers)
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              receiving
                                  ? '${nameOf(transfer.fromUid)} pays you'
                                  : 'You pay ${nameOf(transfer.toUid)}',
                              style: roomCaption.copyWith(
                                color: color,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (transfers.length > 1)
                            Text(
                              roomMoney(transfer.amountPaise),
                              style: roomCaption.copyWith(color: color),
                            ),
                        ],
                      ),
                    if (receipt != null)
                      PaymentReceipt(
                        receipt: receipt,
                        myUid: myUid,
                        nameOf: nameOf,
                      ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
