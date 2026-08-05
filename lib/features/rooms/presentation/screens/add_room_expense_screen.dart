import 'dart:async';
import 'dart:ui';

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
import '../../../notifications/domain/models/app_notification.dart';
import '../../../notifications/domain/repositories/notifications_repository.dart';
import '../../../scan/presentation/widgets/edit_field_decoration.dart';
import '../../domain/models/member_balance.dart';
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
  const AddRoomExpenseScreen({
    super.key,
    required this.members,
    required this.roomName,
    this.previousBalances = const [],
  });

  final List<RoomMember> members;

  /// Titles the notification the other members receive, so someone in several
  /// rooms can tell which one this was.
  final String roomName;

  /// Where everyone stood before this expense, so the save bar can show the
  /// effect of adding it rather than just this expense's own split.
  final List<MemberBalance> previousBalances;

  @override
  State<AddRoomExpenseScreen> createState() => _AddRoomExpenseScreenState();
}

class _AddRoomExpenseScreenState extends State<AddRoomExpenseScreen> {
  late final RoomExpensesRepository _repository;
  late final NotificationsRepository? _notifications;
  final ValueNotifier<bool> _isSaving = ValueNotifier<bool>(false);

  /// Leads with the day name — that is how entries are recognised in the list.
  static final DateFormat _dayFormat = DateFormat('EEEE, d MMM yyyy');

  @override
  void initState() {
    super.initState();
    _repository = context.read<RoomExpensesRepository?>()!;
    _notifications = context.read<NotificationsRepository?>();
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
      builder: (context, child) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 8.0, sigmaY: 8.0),
          child: Transform.scale(
            scale: 0.85,
            child: Theme(
              data: Theme.of(context).copyWith(
                datePickerTheme: DatePickerThemeData(
                  backgroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(5),
                  ),
                  headerBackgroundColor: AppColors.brandNavy,
                  headerForegroundColor: Colors.white,
                  headerHeadlineStyle: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                  headerHelpStyle: const TextStyle(
                    fontSize: 13,
                    color: Colors.white70,
                    fontWeight: FontWeight.w500,
                  ),
                  weekdayStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.lightTextSecondary,
                  ),
                  dayStyle: const TextStyle(fontSize: 14),
                  dayForegroundColor: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.selected)) {
                      return Colors.white;
                    }
                    if (states.contains(WidgetState.disabled)) {
                      return AppColors.lightTextSecondary;
                    }
                    return AppColors.lightTextPrimary;
                  }),
                  dayBackgroundColor: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.selected)) {
                      return AppColors.brandNavy;
                    }
                    return Colors.transparent;
                  }),
                  dayOverlayColor: WidgetStateProperty.all(
                    AppColors.brandTeal.withValues(alpha: 0.08),
                  ),
                  todayForegroundColor: WidgetStateProperty.resolveWith((
                    states,
                  ) {
                    if (states.contains(WidgetState.selected)) {
                      return Colors.white;
                    }
                    return AppColors.brandNavy;
                  }),
                  todayBackgroundColor: WidgetStateProperty.resolveWith((
                    states,
                  ) {
                    if (states.contains(WidgetState.selected)) {
                      return AppColors.brandNavy;
                    }
                    return Colors.transparent;
                  }),
                  todayBorder: const BorderSide(
                    color: AppColors.brandNavy,
                    width: 1.5,
                  ),
                  yearForegroundColor: WidgetStateProperty.resolveWith((
                    states,
                  ) {
                    if (states.contains(WidgetState.selected)) {
                      return Colors.white;
                    }
                    return AppColors.brandNavy;
                  }),
                  yearBackgroundColor: WidgetStateProperty.resolveWith((
                    states,
                  ) {
                    if (states.contains(WidgetState.selected)) {
                      return AppColors.brandNavy;
                    }
                    return Colors.transparent;
                  }),
                  yearOverlayColor: WidgetStateProperty.all(
                    AppColors.brandTeal.withValues(alpha: 0.08),
                  ),
                  surfaceTintColor: Colors.transparent,
                  elevation: 8,
                  shadowColor: AppColors.brandTeal.withValues(alpha: 0.2),
                  confirmButtonStyle: TextButton.styleFrom(
                    foregroundColor: AppColors.brandNavy,
                    textStyle: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  cancelButtonStyle: TextButton.styleFrom(
                    foregroundColor: AppColors.brandBlue,
                    textStyle: const TextStyle(
                      fontWeight: FontWeight.w500,
                      fontSize: 14,
                    ),
                  ),
                  dividerColor: Colors.transparent,
                ),
              ),
              child: child!,
            ),
          ),
        );
      },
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

  /// Tells the rest of the room, without making the save depend on it.
  ///
  /// The expense is already committed by this point, so a failed fan-out is
  /// logged and dropped — losing a notification is far better than making a
  /// saved expense look like it failed.
  void _notifyOthers(String actorName, String roomId, RoomExpense expense) {
    final NotificationsRepository? notifications = _notifications;
    if (notifications == null) {
      return;
    }
    unawaited(
      notifications
          .notifyRoomEvent(
            type: NotificationType.expenseAdded,
            roomId: roomId,
            roomName: widget.roomName,
            actorName: actorName,
            recipientUids: _activeMembers.map((m) => m.uid).toList(),
            amountPaise: expense.totalPaise,
            description: expense.description,
          )
          .catchError(
            (Object e) => debugPrint('Expense saved, notification failed: $e'),
          ),
    );
  }

  /// The name the other members will see. The room profile wins over the
  /// Google account name, because that is the name they already know.
  String _actorName(AppUser? user) {
    for (final RoomMember member in widget.members) {
      if (member.uid == user?.uid && member.displayName.trim().isNotEmpty) {
        return member.displayName;
      }
    }
    return user?.displayName ?? 'Someone';
  }

  Future<void> _save(RoomExpenseDraft draft) async {
    // Read up front so nothing touches `context` after the await.
    final AppUser? user = context.read<AppUser?>();
    final String? uid = user?.uid;
    if (uid == null || !draft.isValid) {
      return;
    }
    final String actorName = _actorName(user);

    _isSaving.value = true;
    try {
      final RoomExpense expense = draft.toExpense(createdByUid: uid);
      await _repository.addExpense(roomId: draft.roomId, expense: expense);
      _notifyOthers(actorName, draft.roomId, expense);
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
        'Could not save the expense: ${e.message}',
      );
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
                  _AddItemButton(onTap: () => draft.addItem()),
                ],
              ),
            ),
            _SaveBar(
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

/// Full-width call to action for a new line — bigger than a text link since
/// it is the primary way to build up the list of things bought.
class _AddItemButton extends StatelessWidget {
  const _AddItemButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.brandBlue.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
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

    final String each = CurrencyFormatter.format(
      Money.toRupees(share.perHeadPaise),
    );
    final String text = share.isEven
        ? '$each each'
        : '$each each · ${share.oddCount} '
              'pays ${CurrencyFormatter.format(Money.toRupees(share.oddPerHeadPaise!))}';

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

class _SaveBar extends StatefulWidget {
  const _SaveBar({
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
  State<_SaveBar> createState() => _SaveBarState();
}

class _SaveBarState extends State<_SaveBar> {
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
                CurrencyFormatter.format(Money.toRupees(draft.totalPaise)),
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
              label: 'Save Expense',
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
    final Map<String, int> shares = {
      for (final RoomMember member in members) member.uid: 0,
    };
    for (final RoomExpenseItem item in draft.items) {
      final Map<String, int> itemShares = Money.splitPaise(
        item.amountPaise,
        item.participantUids,
      );
      for (final MapEntry<String, int> share in itemShares.entries) {
        shares[share.key] = (shares[share.key] ?? 0) + share.value;
      }
    }

    final Map<String, int> previousNet = {
      for (final MemberBalance balance in previousBalances)
        balance.uid: balance.netPaise,
    };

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
                sharePaise: shares[member.uid] ?? 0,
                previousNetPaise: previousNet[member.uid] ?? 0,
                projectedNetPaise:
                    (previousNet[member.uid] ?? 0) +
                    (member.uid == draft.payerUid ? draft.totalPaise : 0) -
                    (shares[member.uid] ?? 0),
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
        ? 'To Receive ${CurrencyFormatter.format(Money.toRupees(netPaise))}'
        : 'To Pay ${CurrencyFormatter.format(Money.toRupees(-netPaise))}';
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
            'Share ${CurrencyFormatter.format(Money.toRupees(sharePaise))}',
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
