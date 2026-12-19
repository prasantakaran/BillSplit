import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../shared/widgets/app_button.dart';
import '../../../membership/domain/models/room_member.dart';
import '../../../shared/domain/models/member_balance.dart';
import '../../../shared/presentation/room_style.dart';
import '../../domain/services/expense_projection.dart';
import '../providers/room_expense_draft.dart';

class ExpenseSaveBar extends StatefulWidget {
  const ExpenseSaveBar({
    super.key,
    required this.draft,
    required this.members,
    required this.previousBalances,
    required this.isSaving,
    required this.onSave,
  });

  final RoomExpenseDraft draft;
  final List<RoomMember> members;
  final List<MemberBalance> previousBalances;
  final ValueNotifier<bool> isSaving;
  final VoidCallback onSave;

  @override
  State<ExpenseSaveBar> createState() => _ExpenseSaveBarState();
}

class _ExpenseSaveBarState extends State<ExpenseSaveBar> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final RoomExpenseDraft draft = widget.draft;
    final String? blocker = draft.validationMessage;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
      decoration: const BoxDecoration(
        color: AppColors.lightSurface,
        border: Border(top: BorderSide(color: AppColors.lightBorder)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Text(
                'Total',
                style: TextStyle(color: AppColors.lightTextSecondary),
              ),
              const Spacer(),
              Text(
                roomMoney(draft.totalPaise),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.brandNavy,
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: _expanded
                    ? 'Hide who pays and receives'
                    : 'Show who pays and receives',
                onPressed: () => setState(() => _expanded = !_expanded),
                icon: Icon(
                  _expanded ? Icons.expand_less : Icons.expand_more,
                  color: AppColors.brandBlue,
                ),
              ),
            ],
          ),
          if (_expanded)
            _MemberProjections(
              draft: draft,
              members: widget.members,
              previousBalances: widget.previousBalances,
            ),
          if (blocker != null) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                blocker,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.warning,
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          ValueListenableBuilder<bool>(
            valueListenable: widget.isSaving,
            builder: (context, saving, _) => AppButton(
              label: draft.isEditing ? 'Save Changes' : 'Save Expense',
              isLoading: saving,
              onPressed: draft.isValid ? widget.onSave : null,
            ),
          ),
        ],
      ),
    );
  }
}

/// Per member: their share of this expense, and where that leaves their
/// overall balance once it's added on top of what the room already owed
/// them.
class _MemberProjections extends StatelessWidget {
  const _MemberProjections({
    required this.draft,
    required this.members,
    required this.previousBalances,
  });

  final RoomExpenseDraft draft;
  final List<RoomMember> members;
  final List<MemberBalance> previousBalances;

  @override
  Widget build(BuildContext context) {
    final projection = ExpenseProjection(
      items: draft.items,
      previous: previousBalances,
      payerUid: draft.payerUid,
      totalPaise: draft.totalPaise,
    );

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        children: [
          const Divider(height: 1, color: AppColors.lightBorder),
          const SizedBox(height: 8),
          for (final RoomMember member in members)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _MemberProjectionRow(
                member: member,
                sharePaise: projection.shareOf(member.uid),
                previousNetPaise: projection.previousNet(member.uid),
                projectedNetPaise: projection.projectedNet(member.uid),
              ),
            ),
        ],
      ),
    );
  }
}

class _MemberProjectionRow extends StatelessWidget {
  const _MemberProjectionRow({
    required this.member,
    required this.sharePaise,
    required this.previousNetPaise,
    required this.projectedNetPaise,
  });

  final RoomMember member;
  final int sharePaise;
  final int previousNetPaise;
  final int projectedNetPaise;

  String _statusLabel(int netPaise) {
    if (netPaise == 0) {
      return 'Settled';
    }
    return netPaise > 0
        ? 'To Receive ${roomMoney(netPaise)}'
        : 'To Pay ${roomMoney(-netPaise)}';
  }

  Color _statusColor(int netPaise) {
    if (netPaise == 0) {
      return AppColors.lightTextSecondary;
    }
    return netPaise > 0 ? AppColors.positiveAmount : AppColors.negativeAmount;
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            member.displayName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.lightTextPrimary,
            ),
          ),
        ),
        Expanded(
          child: Text(
            'Share ${roomMoney(sharePaise)}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12.5,
              color: AppColors.lightTextSecondary,
            ),
          ),
        ),
        Text(
          _statusLabel(projectedNetPaise),
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: _statusColor(projectedNetPaise),
          ),
        ),
      ],
    );
  }
}
