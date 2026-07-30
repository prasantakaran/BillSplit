import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/exceptions/data_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_snackbar.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../auth/domain/entities/app_user.dart';
import '../../../scan/presentation/widgets/edit_field_decoration.dart';
import '../../domain/models/room_expense.dart';
import '../../domain/models/room_member.dart';
import '../../domain/money.dart';
import '../../domain/repositories/room_expenses_repository.dart';
import '../../domain/services/item_share.dart';
import '../providers/room_expense_draft.dart';
import '../widgets/member_chip_selector.dart';

/// Records one day's shopping for the room.
///
/// Laid out the way the group already writes it down: the day, who paid, then
/// the things that were bought with their prices.
class AddRoomExpenseScreen extends StatefulWidget {
  const AddRoomExpenseScreen({super.key, required this.members});

  final List<RoomMember> members;

  @override
  State<AddRoomExpenseScreen> createState() => _AddRoomExpenseScreenState();
}

class _AddRoomExpenseScreenState extends State<AddRoomExpenseScreen> {
  late final RoomExpensesRepository _repository;
  final ValueNotifier<bool> _isSaving = ValueNotifier<bool>(false);

  /// Leads with the day name — that is how entries are recognised in the list.
  static final DateFormat _dayFormat = DateFormat('EEEE, d MMM yyyy');

  @override
  void initState() {
    super.initState();
    _repository = context.read<RoomExpensesRepository?>()!;
  }

  @override
  void dispose() {
    _isSaving.dispose();
    super.dispose();
  }

  List<RoomMember> get _activeMembers =>
      widget.members.where((m) => m.isActive).toList();

  Future<void> _pickDate(RoomExpenseDraft draft) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: draft.spentAt,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) {
      // Keep the time of day so several entries on one date stay in the
      // order they were added.
      draft.setDate(
        DateTime(
          picked.year,
          picked.month,
          picked.day,
          draft.spentAt.hour,
          draft.spentAt.minute,
        ),
      );
    }
  }

  Future<void> _save(RoomExpenseDraft draft) async {
    final String? uid = context.read<AppUser?>()?.uid;
    if (uid == null || !draft.isValid) {
      return;
    }

    _isSaving.value = true;
    try {
      final RoomExpense expense = draft.toExpense(createdByUid: uid);
      await _repository.addExpense(roomId: draft.roomId, expense: expense);
      if (!mounted) {
        return;
      }
      draft.reset();
      Navigator.of(context).pop();
    } on DataException catch (e) {
      if (!mounted) {
        return;
      }
      AppSnackbar.showError(context, 'Could not save the expense: ${e.message}');
    } finally {
      _isSaving.value = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final RoomExpenseDraft draft = context.watch<RoomExpenseDraft>();
    final List<RoomMember> members = _activeMembers;

    return Scaffold(
      backgroundColor: AppColors.lightBackground,
      appBar: const AppTopBar(title: 'Add Expense'),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: [
                  const _Label(
                    'Which day?',
                    hint: 'This is how you\'ll find the entry later.',
                  ),
                  const SizedBox(height: 8),
                  _DateRow(
                    label: _dayFormat.format(draft.spentAt),
                    onTap: () => _pickDate(draft),
                  ),
                  const SizedBox(height: 18),

                  const _Label(
                    'Who paid?',
                    hint: 'The person who actually handed over the money.',
                  ),
                  const SizedBox(height: 8),
                  MemberChipSelector(
                    members: members,
                    selectedUids: [draft.payerUid],
                    onToggle: draft.setPayer,
                  ),
                  const SizedBox(height: 22),

                  const _Label(
                    'What was bought?',
                    hint:
                        'One line per thing. Untick anyone who didn\'t share '
                        'a line.',
                  ),
                  const SizedBox(height: 10),
                  ...draft.items.map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _ItemRow(
                        key: ValueKey<String>(item.id),
                        item: item,
                        members: members,
                        draft: draft,
                        canRemove: draft.items.length > 1,
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => draft.addItem(),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Add item'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.brandBlue,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            _SaveBar(
              draft: draft,
              isSaving: _isSaving,
              onSave: () => _save(draft),
            ),
          ],
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text, {this.hint});

  final String text;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          text,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.lightTextPrimary,
          ),
        ),
        if (hint != null) ...[
          const SizedBox(height: 2),
          Text(
            hint!,
            style: const TextStyle(
              fontSize: 12.5,
              color: AppColors.lightTextSecondary,
            ),
          ),
        ],
      ],
    );
  }
}

class _DateRow extends StatelessWidget {
  const _DateRow({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.lightSurface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.lightBorder),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.event_outlined,
                size: 18,
                color: AppColors.brandBlue,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.lightTextPrimary,
                  ),
                ),
              ),
              const Icon(
                Icons.edit_outlined,
                size: 16,
                color: AppColors.lightTextSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ItemRow extends StatefulWidget {
  const _ItemRow({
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
  State<_ItemRow> createState() => _ItemRowState();
}

class _ItemRowState extends State<_ItemRow> {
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
        borderRadius: BorderRadius.circular(14),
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
          Text(
            unassigned ? 'Shared by — nobody yet' : 'Shared by',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: unassigned
                  ? AppColors.warning
                  : AppColors.lightTextSecondary,
            ),
          ),
          const SizedBox(height: 6),
          MemberChipSelector(
            members: widget.members,
            selectedUids: widget.item.participantUids,
            dense: true,
            onToggle: (uid) =>
                widget.draft.toggleItemParticipant(widget.item.id, uid),
          ),
          _PerHeadLine(
            amountPaise: widget.item.amountPaise,
            participantUids: widget.item.participantUids,
          ),
        ],
      ),
    );
  }
}

/// "₹10.00 each" under an item — the per-head arithmetic the group currently
/// does by hand, using the same split the settlement will apply.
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

    final String each = CurrencyFormatter.format(
      Money.toRupees(share.perHeadPaise),
    );
    final String text = share.isEven
        ? '$each each'
        : '$each each · ${share.oddCount} '
              'pays ${CurrencyFormatter.format(Money.toRupees(share.oddPerHeadPaise!))}';

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: [
          const Icon(
            Icons.pie_chart_outline,
            size: 14,
            color: AppColors.brandTeal,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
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

class _SaveBar extends StatelessWidget {
  const _SaveBar({
    required this.draft,
    required this.isSaving,
    required this.onSave,
  });

  final RoomExpenseDraft draft;
  final ValueNotifier<bool> isSaving;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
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
                CurrencyFormatter.format(Money.toRupees(draft.totalPaise)),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.brandNavy,
                ),
              ),
            ],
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
            valueListenable: isSaving,
            builder: (context, saving, _) => AppButton(
              label: 'Save Expense',
              isLoading: saving,
              onPressed: draft.isValid ? onSave : null,
            ),
          ),
        ],
      ),
    );
  }
}
