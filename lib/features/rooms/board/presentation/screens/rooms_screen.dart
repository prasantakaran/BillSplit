import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../../core/exceptions/data_exception.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../shared/widgets/app_snackbar.dart';
import '../../../../../shared/widgets/app_top_bar.dart';
import '../../../../../shared/widgets/dashboard_message.dart';
import '../../../../auth/domain/entities/app_user.dart';
import '../../../membership/domain/models/room.dart';
import '../../../membership/domain/repositories/rooms_repository.dart';
import '../../../membership/domain/services/room_directory.dart';
import '../../../membership/presentation/widgets/create_room_dialog.dart';
import '../../../membership/presentation/widgets/join_room_dialog.dart';
import '../../../membership/presentation/widgets/room_card.dart';
import 'room_detail_screen.dart';

/// Lists the shared household ledgers the signed-in user belongs to.
class RoomsScreen extends StatefulWidget {
  const RoomsScreen({super.key});

  @override
  State<RoomsScreen> createState() => _RoomsScreenState();
}

class _RoomsScreenState extends State<RoomsScreen> {
  late final RoomDirectory _directory;
  late final Stream<List<Room>> _roomsStream;

  final ValueNotifier<bool> _isBusy = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    _directory = RoomDirectory(context.read<RoomsRepository?>()!);
    _roomsStream = _directory.watchRooms();
  }

  @override
  void dispose() {
    _isBusy.dispose();
    super.dispose();
  }

  Future<void> _createRoom() async {
    final user = context.read<AppUser?>();
    if (user == null) return;
    final result = await CreateRoomDialog.show(context);
    if (result == null || !mounted) return;

    await _runAction('Could not create the room', () async {
      final room = await _directory.create(
        user,
        result.name,
        upiId: result.upiId,
      );
      if (!mounted) return;
      AppSnackbar.showSuccess(context, 'Room created. Share the code below.');
      _openRoom(room);
    });
  }

  Future<void> _joinRoom() async {
    final user = context.read<AppUser?>();
    if (user == null) return;
    final result = await JoinRoomDialog.show(context);
    if (result == null || !mounted) return;

    await _runAction('Could not join the room', () async {
      await _directory.join(user, result.code, upiId: result.upiId);
      if (!mounted) return;
      AppSnackbar.showSuccess(context, 'You\'re in! The room is in your list.');
    });
  }

  Future<void> _runAction(
    String failure,
    Future<void> Function() action,
  ) async {
    if (_isBusy.value) return;
    _isBusy.value = true;
    try {
      await action();
    } on InviteCodeException catch (e) {
      _reportError(e.message);
    } on DataException catch (e) {
      _reportError('$failure: ${e.message}');
    } finally {
      if (mounted) _isBusy.value = false;
    }
  }

  void _reportError(String message) {
    if (!mounted) {
      return;
    }
    debugPrint(message);
    AppSnackbar.showError(context, message);
  }

  void _openRoom(Room room) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RoomDetailScreen(roomId: room.id, roomName: room.name),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppUser? user = context.watch<AppUser?>();

    return Scaffold(
      backgroundColor: AppColors.lightBackground,
      appBar: AppTopBar(
        title: 'Rooms',
        actions: [
          IconButton(
            tooltip: 'Join with code',
            icon: const Icon(Icons.vpn_key_outlined),
            onPressed: _joinRoom,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        // Unique per tab: HomeScreen keeps every tab mounted in an
        // IndexedStack, so two default-tagged FABs would collide.
        heroTag: 'roomsCreateFab',
        onPressed: _createRoom,
        backgroundColor: AppColors.brandBlue,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_home_outlined),
        label: const Text('Create Room'),
      ),
      body: SafeArea(
        child: ValueListenableBuilder<bool>(
          valueListenable: _isBusy,
          builder: (context, isBusy, child) =>
              AbsorbPointer(absorbing: isBusy, child: child!),
          child: StreamBuilder<List<Room>>(
            stream: _roomsStream,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                debugPrint(snapshot.error.toString());

                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Could not load rooms.\n${snapshot.error}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.lightTextSecondary,
                      ),
                    ),
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              final List<Room> rooms = snapshot.data!;
              if (rooms.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 32),
                  child: DashboardMessage(
                    icon: Icons.meeting_room_outlined,
                    title: 'No rooms yet',
                    subtitle:
                        'Create a room for the place you share, or join one '
                        'with a code from your roommate.',
                  ),
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                itemCount: rooms.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final Room room = rooms[index];
                  return RoomCard(
                    room: room,
                    isOwner: room.ownerUid == user?.uid,
                    onTap: () => _openRoom(room),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}
