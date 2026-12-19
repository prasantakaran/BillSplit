import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../../core/exceptions/data_exception.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../shared/widgets/app_snackbar.dart';
import '../../../../../shared/widgets/app_top_bar.dart';
import '../../../../auth/domain/entities/app_user.dart';
import '../../../membership/domain/models/room_member.dart';
import '../../../shared/domain/models/member_balance.dart';
import '../../domain/repositories/room_expenses_repository.dart';
import '../providers/room_expense_draft.dart';
import '../widgets/expense_date_picker.dart';
import '../widgets/expense_item_row.dart';
import '../widgets/expense_save_bar.dart';
import '../widgets/member_chip_selector.dart';

/// Records one day's shopping for the room.
///
/// Laid out the way the group already writes it down: the day, who paid, then
/// the things that were bought with their prices.
///
/// The same screen corrects an entry that is already saved — the draft is
/// opened with [RoomExpenseDraft.startEditing] instead of
/// [RoomExpenseDraft.startNewExpense], and everything below follows from
/// [RoomExpenseDraft.isEditing]. Correcting a mistyped price is the same act
/// as typing it, so it deserves the same screen rather than a parallel one
/// that could drift from it.
class AddRoomExpenseScreen extends StatefulWidget {
  const AddRoomExpenseScreen({
    super.key,
    required this.members,
    this.previousBalances = const [],
  });

  final List<RoomMember> members;

  /// Where everyone stood before this expense, so the save bar can show the
  /// effect of adding it rather than just this expense's own split. When
  /// correcting an entry this must exclude that entry, or its old figures
  /// would be counted twice.
  final List<MemberBalance> previousBalances;

  @override
  State<AddRoomExpenseScreen> createState() => _AddRoomExpenseScreenState();
}

class _AddRoomExpenseScreenState extends State<AddRoomExpenseScreen> {
  late final RoomExpenseWriter _repository;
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

  Future<void> _save(RoomExpenseDraft draft) async {
    // Read up front so nothing touches `context` after the await.
    final AppUser? user = context.read<AppUser?>();
    final String? uid = user?.uid;
    if (uid == null || !draft.isValid || _isSaving.value) {
      return;
    }
    // Read before the save, because `draft.reset()` clears the mode.
    final bool isEdit = draft.isEditing;

    _isSaving.value = true;
    try {
      await draft.save(_repository, uid);
      if (!mounted) {
        return;
      }
      draft.reset();
      Navigator.of(context).pop();
    } on DataException catch (e) {
      if (!mounted) {
        return;
      }
      AppSnackbar.showError(
        context,
        isEdit
            ? 'Could not save the changes: ${e.message}'
            : 'Could not save the expense: ${e.message}',
      );
    } finally {
      if (mounted) _isSaving.value = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final RoomExpenseDraft draft = context.watch<RoomExpenseDraft>();
    final List<RoomMember> members = _activeMembers;
    final items = draft.items;

    return Scaffold(
      backgroundColor: AppColors.lightBackground,
      appBar: AppTopBar(
        title: draft.isEditing ? 'Edit Expense' : 'Add Expense',
      ),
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
                    onTap: () => pickExpenseDate(context, draft),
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
                  ...items.map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: ExpenseItemRow(
                        key: ValueKey<String>(item.id),
                        item: item,
                        members: members,
                        draft: draft,
                        canRemove: items.length > 1,
                      ),
                    ),
                  ),
                  _AddItemButton(onTap: () => draft.addItem()),
                ],
              ),
            ),
            ExpenseSaveBar(
              draft: draft,
              members: members,
              previousBalances: widget.previousBalances,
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
      borderRadius: AppRadii.control,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.control,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: AppRadii.control,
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

/// Full-width call to action for a new line — bigger than a text link since
/// it is the primary way to build up the list of things bought.
class _AddItemButton extends StatelessWidget {
  const _AddItemButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.brandBlue.withValues(alpha: 0.06),
      borderRadius: AppRadii.panel,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.panel,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 13),
          decoration: BoxDecoration(
            borderRadius: AppRadii.panel,
            border: Border.all(
              color: AppColors.brandBlue.withValues(alpha: 0.4),
              width: 1.2,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.add_circle_outline,
                size: 19,
                color: AppColors.brandBlue,
              ),
              const SizedBox(width: 8),
              const Text(
                'Add new item',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.brandBlue,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
