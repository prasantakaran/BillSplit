import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../rooms/board/presentation/screens/room_detail_screen.dart';
import '../../../rooms/expenses/domain/models/room_expense.dart';
import '../../../rooms/expenses/domain/repositories/room_expenses_repository.dart';
import '../../../rooms/membership/domain/models/room.dart';
import '../../../rooms/membership/domain/repositories/rooms_repository.dart';
import '../../../rooms/membership/domain/services/home_room_preference.dart';
import '../../../rooms/shared/domain/cycle_id.dart';
import '../../../rooms/shared/domain/money.dart';
import 'scan_bill_card.dart';

/// Dashboard shortcut into the room the user is actually living in, so adding
/// a grocery expense is one tap from the home screen.
///
/// With a single room it simply shows that one. With several, the pinned
/// choice is remembered per account and can be switched from the tile.
class HomeRoomTile extends StatefulWidget {
  const HomeRoomTile({
    super.key,
    required this.uid,
    required this.onOpenRoomsTab,
  });

  final String uid;

  /// Used when there is no room yet, to send the user somewhere useful.
  final VoidCallback onOpenRoomsTab;

  @override
  State<HomeRoomTile> createState() => _HomeRoomTileState();
}

class _HomeRoomTileState extends State<HomeRoomTile> {
  late final HomeRoomPreference _preference;
  late final RoomsRepository _rooms;
  late final RoomExpenseReader _expenses;
  late final Stream<List<Room>> _roomsStream;
  late final String _cycleId;

  /// What the user pinned, before it is reconciled against the rooms that
  /// actually exist. Null until the stored value has loaded.
  final ValueNotifier<String?> _pinnedRoomId = ValueNotifier<String?>(null);

  /// Cached per room so rebuilding doesn't resubscribe to Firestore.
  final Map<String, Stream<List<RoomExpense>>> _monthStreams = {};

  @override
  void initState() {
    super.initState();
    _preference = context.read<HomeRoomPreference>();
    _rooms = context.read<RoomsRepository?>()!;
    _expenses = context.read<RoomExpensesRepository?>()!;
    _roomsStream = _rooms.watchMyRooms();
    _cycleId = CycleId.forDate(DateTime.now());
    _loadPinned();
  }

  Future<void> _loadPinned() async {
    final String? stored = await _preference.read(widget.uid);
    if (mounted && stored != null) {
      _pinnedRoomId.value = stored;
    }
  }

  @override
  void dispose() {
    _pinnedRoomId.dispose();
    super.dispose();
  }

  Stream<List<RoomExpense>> _monthStreamFor(String roomId) {
    return _monthStreams.putIfAbsent(
      roomId,
      () => _expenses.watchExpenses(roomId: roomId, cycleId: _cycleId),
    );
  }

  void _openRoom(Room room) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RoomDetailScreen(roomId: room.id, roomName: room.name),
      ),
    );
  }

  Future<void> _switchRoom(List<Room> rooms, String currentId) async {
    final String? chosen = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.lightBackground,
      shape: const RoundedRectangleBorder(borderRadius: AppRadii.sheet),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.lightBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Show on home',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.lightTextPrimary,
                  ),
                ),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                children: [
                  for (final Room room in rooms)
                    ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: AppRadii.control,
                      ),
                      leading: Icon(
                        room.id == currentId
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                        color: room.id == currentId
                            ? AppColors.brandBlue
                            : AppColors.lightTextSecondary,
                      ),
                      title: Text(
                        room.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${room.memberUids.length} '
                        '${room.memberUids.length == 1 ? 'member' : 'members'}',
                      ),
                      onTap: () => Navigator.of(sheetContext).pop(room.id),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    if (chosen == null) {
      return;
    }
    _pinnedRoomId.value = chosen;
    await _preference.write(widget.uid, chosen);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Room>>(
      stream: _roomsStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _RoomTileShell(
            onTap: widget.onOpenRoomsTab,
            icon: Icons.error_outline,
            title: 'Rooms',
            subtitle: 'Couldn\'t load',
          );
        }
        if (!snapshot.hasData) {
          return const _RoomTileShell(
            icon: Icons.meeting_room_outlined,
            title: 'Room',
            subtitle: 'Loading…',
          );
        }

        final List<Room> rooms = snapshot.data!;
        if (rooms.isEmpty) {
          return _RoomTileShell(
            onTap: widget.onOpenRoomsTab,
            icon: Icons.add_home_outlined,
            title: 'Add a Room',
            subtitle: 'Share costs with roommates',
          );
        }

        return ValueListenableBuilder<String?>(
          valueListenable: _pinnedRoomId,
          builder: (context, pinned, _) {
            final String roomId = HomeRoomPreference.resolve(
              availableRoomIds: [for (final Room r in rooms) r.id],
              storedRoomId: pinned,
            )!;
            final Room room = rooms.firstWhere((r) => r.id == roomId);

            return StreamBuilder<List<RoomExpense>>(
              stream: _monthStreamFor(room.id),
              builder: (context, expenseSnapshot) {
                final int totalPaise =
                    expenseSnapshot.data?.fold(
                      0,
                      (sum, expense) => sum! + expense.totalPaise,
                    ) ??
                    0;

                return _RoomTileShell(
                  onTap: () => _openRoom(room),
                  icon: Icons.meeting_room_outlined,
                  title: room.name,
                  subtitle: expenseSnapshot.hasData
                      ? '${CurrencyFormatter.format(Money.toRupees(totalPaise))}'
                            ' this month'
                      : 'Tap to add an expense',
                  // Only offer switching when there is something to switch to.
                  onSwitch: rooms.length > 1
                      ? () => _switchRoom(rooms, room.id)
                      : null,
                );
              },
            );
          },
        );
      },
    );
  }
}

/// The tile chrome, matching [ScanBillCard]'s footprint.
class _RoomTileShell extends StatelessWidget {
  const _RoomTileShell({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.onSwitch,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final VoidCallback? onSwitch;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: ScanBillCard.tileHeight,
      child: Material(
        color: AppColors.lightSurface,
        borderRadius: AppRadii.panel,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadii.panel,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: AppRadii.panel,
              border: Border.all(color: AppColors.lightBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppColors.brandTeal.withValues(alpha: 0.16),
                        borderRadius: AppRadii.control,
                      ),
                      child: Icon(icon, color: AppColors.brandNavy, size: 21),
                    ),
                    const Spacer(),
                    if (onSwitch != null)
                      InkWell(
                        onTap: onSwitch,
                        borderRadius: AppRadii.badge,
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(
                            Icons.unfold_more,
                            size: 18,
                            color: AppColors.lightTextSecondary,
                          ),
                        ),
                      ),
                  ],
                ),
                const Spacer(),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.lightTextPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.lightTextSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
