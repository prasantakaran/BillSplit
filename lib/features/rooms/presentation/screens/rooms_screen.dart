import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/exceptions/data_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/app_snackbar.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../auth/domain/entities/app_user.dart';
import '../../../home/presentation/widgets/dashboard_message.dart';
import '../../domain/models/room.dart';
import '../../domain/models/room_member.dart';
import '../../domain/repositories/rooms_repository.dart';
import '../widgets/create_room_dialog.dart';
import '../widgets/join_room_dialog.dart';
import '../widgets/room_card.dart';
import 'room_detail_screen.dart';

/// Lists the shared household ledgers the signed-in user belongs to.
class RoomsScreen extends StatefulWidget {
  const RoomsScreen({super.key});

  @override
  State<RoomsScreen> createState() => _RoomsScreenState();
}

class _RoomsScreenState extends State<RoomsScreen> {
  late final RoomsRepository _repository;
  late final Stream<List<Room>> _roomsStream;

  final ValueNotifier<bool> _isBusy = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    _repository = context.read<RoomsRepository?>()!;
    _roomsStream = _repository.watchMyRooms();
  }

  @override
  void dispose() {
    _isBusy.dispose();
    super.dispose();
  }

  /// Builds this user's member record from their auth profile.
  RoomMember _meAs(AppUser user, {String? upiId}) {
    return RoomMember(
      uid: user.uid,
      displayName: user.displayName?.trim().isNotEmpty == true
          ? user.displayName!.trim()
          : (user.email ?? 'Me'),
      photoUrl: user.photoUrl,
      upiId: upiId,
      joinedAt: DateTime.now(),
    );
  }

  Future<void> _createRoom() async {
    final AppUser? user = context.read<AppUser?>();
    if (user == null) {
      return;
    }

    final CreateRoomResult? result = await CreateRoomDialog.show(context);
    if (result == null || !mounted) {
      return;
    }

    _isBusy.value = true;
    try {
      final Room room = await _repository.createRoom(
        name: result.name,
        owner: _meAs(user, upiId: result.upiId),
      );
      if (!mounted) {
        return;
      }
      AppSnackbar.showSuccess(context, 'Room created. Share the code below.');
      _openRoom(room);
    } on DataException catch (e) {
      _reportError('Could not create the room: ${e.message}');
    } on InviteCodeException catch (e) {
      _reportError(e.message);
    } finally {
      _isBusy.value = false;
    }
  }

  Future<void> _joinRoom() async {
    final AppUser? user = context.read<AppUser?>();
    if (user == null) {
      return;
    }

    final JoinRoomResult? result = await JoinRoomDialog.show(context);
    if (result == null || !mounted) {
      return;
    }

    _isBusy.value = true;
    try {
      await _repository.joinRoomByCode(
        code: result.code,
        member: _meAs(user, upiId: result.upiId),
      );
      if (!mounted) {
        return;
      }
      AppSnackbar.showSuccess(context, 'You\'re in! The room is in your list.');
    } on InviteCodeException catch (e) {
      _reportError(e.message);
    } on DataException catch (e) {
      _reportError('Could not join the room: ${e.message}');
      debugPrint(e.toString());
    } finally {
      _isBusy.value = false;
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
