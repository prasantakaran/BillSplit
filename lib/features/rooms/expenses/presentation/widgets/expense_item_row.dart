import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../shared/widgets/edit_field_decoration.dart';
import '../../../membership/domain/models/room_member.dart';
import '../../../shared/domain/money.dart';
import '../../../shared/presentation/room_style.dart';
import '../../domain/models/room_expense.dart';
import '../../domain/services/item_share.dart';
import '../providers/room_expense_draft.dart';
import 'member_chip_selector.dart';

class ExpenseItemRow extends StatefulWidget {
  const ExpenseItemRow({
    super.key,
    required this.item,
    required this.members,
    required this.draft,
    required this.canRemove,
  });

  final RoomExpenseItem item;
  final List<RoomMember> members;
  final RoomExpenseDraft draft;
  final bool canRemove;

  @override
  State<ExpenseItemRow> createState() => _ExpenseItemRowState();
}

class _ExpenseItemRowState extends State<ExpenseItemRow> {
  late final TextEditingController _nameController = TextEditingController(
    text: widget.item.name,
  );
  late final TextEditingController _amountController = TextEditingController(
    text: widget.item.amountPaise == 0
        ? ''
        : Money.toRupees(widget.item.amountPaise).toStringAsFixed(2),
  );

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool unassigned = widget.item.participantUids.isEmpty;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.lightSurface,
        borderRadius: AppRadii.panel,
        border: Border.all(
          // An item nobody is on would silently vanish from the split.
          color: unassigned ? AppColors.warning : AppColors.lightBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                flex: 3,
                child: TextField(
                  controller: _nameController,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: editFieldDecoration(hint: 'Item'),
                  onChanged: (value) =>
                      widget.draft.updateItem(widget.item.id, name: value),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: TextField(
                  controller: _amountController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
                  ],
                  decoration: editFieldDecoration(
                    hint: '0.00',
                    prefixText: '₹ ',
                  ),
                  onChanged: (value) => widget.draft.updateItem(
                    widget.item.id,
                    amount: double.tryParse(value) ?? 0,
                  ),
                ),
              ),
              if (widget.canRemove)
                IconButton(
                  tooltip: 'Remove item',
                  onPressed: () => widget.draft.removeItem(widget.item.id),
                  icon: const Icon(
                    Icons.close,
                    size: 18,
                    color: AppColors.lightTextSecondary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  unassigned ? 'Shared by — nobody yet' : 'Shared by',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: unassigned
                        ? AppColors.warning
                        : AppColors.lightTextSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              _PerHeadLine(
                amountPaise: widget.item.amountPaise,
                participantUids: widget.item.participantUids,
              ),
            ],
          ),
          const SizedBox(height: 6),
          MemberChipSelector(
            members: widget.members,
            selectedUids: widget.item.participantUids,
            dense: true,
            onToggle: (uid) =>
                widget.draft.toggleItemParticipant(widget.item.id, uid),
          ),
        ],
      ),
    );
  }
}

/// "₹10.00 each" beside an item's "Shared by" label, using the same split
/// the settlement will apply.
class _PerHeadLine extends StatelessWidget {
  const _PerHeadLine({
    required this.amountPaise,
    required this.participantUids,
  });

  final int amountPaise;
  final List<String> participantUids;

  @override
  Widget build(BuildContext context) {
    final ItemShare? share = ItemShare.of(
      amountPaise: amountPaise,
      participantUids: participantUids,
    );
    if (share == null) {
      return const SizedBox.shrink();
    }

    final String each = roomMoney(share.perHeadPaise);
    final String text = share.isEven
        ? '$each each'
        : '$each each · ${share.oddCount} '
              'pays ${roomMoney(share.oddPerHeadPaise!)}';

    return Flexible(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          const Icon(
            Icons.pie_chart_outline,
            size: 14,
            color: AppColors.brandTeal,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.brandNavy,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
