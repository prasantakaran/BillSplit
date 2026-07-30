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
import '../providers/room_expense_draft.dart';
import '../widgets/member_chip_selector.dart';

/// Records what someone bought for the room.
class AddRoomExpenseScreen extends StatefulWidget {
  const AddRoomExpenseScreen({super.key, required this.members});

  final List<RoomMember> members;

  @override
  State<AddRoomExpenseScreen> createState() => _AddRoomExpenseScreenState();
}

class _AddRoomExpenseScreenState extends State<AddRoomExpenseScreen> {
  late final RoomExpensesRepository _repository;
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();
  final ValueNotifier<bool> _isSaving = ValueNotifier<bool>(false);

  static final DateFormat _dateFormat = DateFormat('EEE d MMM yyyy');

  @override
  void initState() {
    super.initState();
    _repository = context.read<RoomExpensesRepository?>()!;
    final RoomExpenseDraft draft = context.read<RoomExpenseDraft>();
    _descriptionController.text = draft.description;
    if (draft.amountPaise > 0) {
      _amountController.text = Money.toRupees(
        draft.amountPaise,
      ).toStringAsFixed(2);
    }
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _amountController.dispose();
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
      // Keep the time of day so same-day entries stay in the order they
      // were added.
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
                  _Label('What was it?'),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _descriptionController,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: editFieldDecoration(
                      hint: 'e.g. Chicken, tomato, masala',
                    ),
                    onChanged: draft.setDescription,
                  ),
                  const SizedBox(height: 18),

                  _Label('Who paid?'),
                  const SizedBox(height: 8),
                  MemberChipSelector(
                    members: members,
                    selectedUids: [draft.payerUid],
                    onToggle: draft.setPayer,
                  ),
                  const SizedBox(height: 18),

                  _Label('When?'),
                  const SizedBox(height: 8),
                  _DateRow(
                    label: _dateFormat.format(draft.spentAt),
                    onTap: () => _pickDate(draft),
                  ),
                  const SizedBox(height: 18),

                  _ItemModeToggle(
                    enabled: draft.itemMode,
                    onChanged: draft.setItemMode,
                  ),
                  const SizedBox(height: 14),

                  if (!draft.itemMode) ...[
                    _Label('How much?'),
                    const SizedBox(height: 8),
                    TextField(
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
                      onChanged: (value) =>
                          draft.setAmount(double.tryParse(value) ?? 0),
                    ),
                    const SizedBox(height: 18),
                    _Label('Who shares this?'),
                    const SizedBox(height: 8),
                    MemberChipSelector(
                      members: members,
                      selectedUids: draft.participantUids,
                      onToggle: draft.toggleParticipant,
                    ),
                  ] else ...[
                    _Label('Items'),
                    const SizedBox(height: 4),
                    const Text(
                      'Untick anyone who didn\'t share a line — that\'s how '
                      '"only dudh" works.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.lightTextSecondary,
                      ),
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
                    TextButton.icon(
                      onPressed: () => draft.addItem(),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Add item'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.brandBlue,
                      ),
                    ),
                  ],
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
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: AppColors.lightTextPrimary,
      ),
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
                color: AppColors.lightTextSecondary,
              ),
              const SizedBox(width: 10),
              Text(
                label,
                style: const TextStyle(color: AppColors.lightTextPrimary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ItemModeToggle extends StatelessWidget {
  const _ItemModeToggle({required this.enabled, required this.onChanged});

  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
      decoration: BoxDecoration(
        color: AppColors.lightSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.lightBorder),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              'Split by items',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.lightTextPrimary,
              ),
            ),
          ),
          Switch(
            value: enabled,
            activeThumbColor: AppColors.brandBlue,
            onChanged: onChanged,
          ),
        ],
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
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.lightSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          // An item nobody is on would silently vanish from the split.
          color: widget.item.participantUids.isEmpty
              ? AppColors.warning
              : AppColors.lightBorder,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                flex: 3,
                child: TextField(
                  controller: _nameController,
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
                  decoration: editFieldDecoration(hint: '0.00', prefixText: '₹ '),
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
          Align(
            alignment: Alignment.centerLeft,
            child: MemberChipSelector(
              members: widget.members,
              selectedUids: widget.item.participantUids,
              dense: true,
              onToggle: (uid) =>
                  widget.draft.toggleItemParticipant(widget.item.id, uid),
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
