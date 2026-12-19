import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/exceptions/data_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/utils/validation.dart';
import '../../../../shared/widgets/app_snackbar.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../auth/domain/entities/app_user.dart';
import '../../../payment/data/services/share_plus_sharing_service.dart';
import '../../../payment/domain/services/sharing_service.dart';
import '../../domain/models/room.dart';
import '../../domain/models/room_member.dart';
import '../../domain/repositories/rooms_repository.dart';
import '../widgets/invite_code_card.dart';
import '../widgets/member_avatar.dart';

class RoomSettingsScreen extends StatefulWidget {
  const RoomSettingsScreen({
    super.key,
    required this.roomId,
    this.sharingService,
  });

  final String roomId;

  /// Injectable so tests don't reach the platform share sheet.
  final SharingService? sharingService;

  @override
  State<RoomSettingsScreen> createState() => _RoomSettingsScreenState();
}

class _RoomSettingsScreenState extends State<RoomSettingsScreen> {
  late final RoomsRepository _repository;
  late final SharingService _sharingService;
  late final Stream<Room?> _roomStream;
  late final Stream<List<RoomMember>> _membersStream;

  @override
  void initState() {
    super.initState();
    _repository = context.read<RoomsRepository?>()!;
    _sharingService = widget.sharingService ?? SharePlusSharingService();
    _roomStream = _repository.watchRoom(widget.roomId);
    _membersStream = _repository.watchMembers(widget.roomId);
  }

  Future<void> _guard(Future<void> Function() action, String failure) async {
    try {
      await action();
    } on DataException catch (e) {
      if (!mounted) {
        return;
      }
      AppSnackbar.showError(context, '$failure: ${e.message}');
    } on InviteCodeException catch (e) {
      if (!mounted) {
        return;
      }
      AppSnackbar.showError(context, e.message);
    }
  }

  Future<void> _shareCode(Room room) {
    return _sharingService.share(
      'Join "${room.name}" on BillSplit to split our room expenses.\n'
      'Invite code: ${room.inviteCode}',
    );
  }

  Future<void> _rename(Room room) async {
    final String? name = await _promptForText(
      title: 'Rename Room',
      hint: 'Room name',
      icon: Icons.meeting_room_outlined,
      initial: room.name,
      validator: (value) => Validators.required(value, field: 'Room name'),
    );
    if (name == null) {
      return;
    }
    await _guard(
      () => _repository.renameRoom(roomId: room.id, name: name),
      'Could not rename the room',
    );
  }

  Future<void> _editMyUpi(RoomMember me) async {
    final String? upiId = await _promptForText(
      title: 'Your UPI ID',
      hint: 'name@bank',
      icon: Icons.currency_rupee,
      initial: me.upiId ?? '',
      validator: Validators.upiId,
      allowEmpty: true,
    );
    if (upiId == null) {
      return;
    }
    await _guard(
      () => _repository.updateMember(
        roomId: widget.roomId,
        member: me.copyWith(upiId: upiId.isEmpty ? null : upiId),
      ),
      'Could not save your UPI ID',
    );
  }

  Future<void> _regenerate(Room room) async {
    final bool confirmed = await _confirm(
      title: 'Generate a new code?',
      message:
          'The current code stops working straight away. Anyone who hasn\'t '
          'joined yet will need the new one.',
      confirmLabel: 'Generate',
    );
    if (!confirmed) {
      return;
    }
    await _guard(
      () => _repository.regenerateInviteCode(room),
      'Could not generate a new code',
    );
  }

  Future<void> _leave(Room room, String uid) async {
    final bool confirmed = await _confirm(
      title: 'Leave ${room.name}?',
      message:
          'The room disappears from your list. Your past expenses stay in the '
          'room so everyone\'s balances still add up.',
      confirmLabel: 'Leave',
      isDestructive: true,
    );
    if (!confirmed) {
      return;
    }
    await _guard(
      () => _repository.leaveRoom(roomId: room.id, uid: uid),
      'Could not leave the room',
    );
    if (mounted && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final String? myUid = context.watch<AppUser?>()?.uid;

    return Scaffold(
      backgroundColor: AppColors.lightBackground,
      appBar: const AppTopBar(title: 'Room Settings'),
      body: SafeArea(
        child: StreamBuilder<Room?>(
          stream: _roomStream,
          builder: (context, roomSnapshot) {
            if (roomSnapshot.hasError) {
              return _message(
                'Could not load this room.\n'
                '${roomSnapshot.error}',
              );
            }
            if (!roomSnapshot.hasData &&
                roomSnapshot.connectionState != ConnectionState.active) {
              return const Center(child: CircularProgressIndicator());
            }

            final Room? room = roomSnapshot.data;
            if (room == null) {
              return _message('This room is no longer available.');
            }

            return StreamBuilder<List<RoomMember>>(
              stream: _membersStream,
              builder: (context, memberSnapshot) {
                final List<RoomMember> members =
                    memberSnapshot.data ?? const [];
                final RoomMember? me = _findMe(members, myUid);

                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                  children: [
                    _RoomNameRow(
                      name: room.name,
                      onRename: () => _rename(room),
                    ),
                    const SizedBox(height: 16),
                    InviteCodeCard(
                      code: room.inviteCode,
                      onShare: () => _shareCode(room),
                      onRegenerate: room.ownerUid == myUid
                          ? () => _regenerate(room)
                          : null,
                    ),
                    const SizedBox(height: 24),
                    _SectionTitle(
                      'Members (${members.where((m) => m.isActive).length})',
                    ),
                    const SizedBox(height: 10),
                    if (memberSnapshot.hasError)
                      const Text(
                        'Could not load members.',
                        style: TextStyle(color: AppColors.lightTextSecondary),
                      )
                    else
                      ...members.map(
                        (member) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _MemberTile(
                            member: member,
                            isOwner: member.uid == room.ownerUid,
                            isMe: member.uid == myUid,
                            onEditUpi: member.uid == myUid
                                ? () => _editMyUpi(member)
                                : null,
                          ),
                        ),
                      ),
                    const SizedBox(height: 24),
                    if (me != null)
                      TextButton.icon(
                        onPressed: () => _leave(room, me.uid),
                        icon: const Icon(Icons.logout, size: 18),
                        label: const Text('Leave this room'),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.negativeAmount,
                        ),
                      ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  static RoomMember? _findMe(List<RoomMember> members, String? uid) {
    for (final RoomMember member in members) {
      if (member.uid == uid) {
        return member;
      }
    }
    return null;
  }

  Widget _message(String text) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.lightTextSecondary),
        ),
      ),
    );
  }

  Future<String?> _promptForText({
    required String title,
    required String hint,
    required IconData icon,
    required String initial,
    String? Function(String?)? validator,
    bool allowEmpty = false,
  }) {
    return showDialog<String>(
      context: context,
      builder: (_) => _TextPromptDialog(
        title: title,
        hint: hint,
        icon: icon,
        initial: initial,
        validator: validator,
        allowEmpty: allowEmpty,
      ),
    );
  }

  Future<bool> _confirm({
    required String title,
    required String message,
    required String confirmLabel,
    bool isDestructive = false,
  }) async {
    final bool? result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.lightBackground,
        shape: RoundedRectangleBorder(borderRadius: AppRadii.panel),
        title: Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.lightTextPrimary,
          ),
        ),
        content: Text(
          message,
          style: const TextStyle(color: AppColors.lightTextSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text(
              'Cancel',
              style: TextStyle(color: AppColors.lightTextSecondary),
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: isDestructive
                  ? AppColors.negativeAmount
                  : AppColors.brandBlue,
            ),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return result ?? false;
  }
}

class _TextPromptDialog extends StatefulWidget {
  const _TextPromptDialog({
    required this.title,
    required this.hint,
    required this.icon,
    required this.initial,
    required this.allowEmpty,
    this.validator,
  });

  final String title;
  final String hint;
  final IconData icon;
  final String initial;
  final bool allowEmpty;
  final String? Function(String?)? validator;

  @override
  State<_TextPromptDialog> createState() => _TextPromptDialogState();
}

class _TextPromptDialogState extends State<_TextPromptDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final String value = _controller.text.trim();
    if (value.isEmpty && !widget.allowEmpty) {
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.lightBackground,
      shape: RoundedRectangleBorder(borderRadius: AppRadii.panel),
      title: Text(
        widget.title,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: AppColors.lightTextPrimary,
        ),
      ),
      content: Form(
        key: _formKey,
        child: AppTextField(
          controller: _controller,
          hint: widget.hint,
          prefixIcon: widget.icon,
          validator: widget.validator,
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => _save(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(
            'Cancel',
            style: TextStyle(color: AppColors.lightTextSecondary),
          ),
        ),
        FilledButton(
          onPressed: _save,
          style: FilledButton.styleFrom(backgroundColor: AppColors.brandBlue),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _RoomNameRow extends StatelessWidget {
  const _RoomNameRow({required this.name, required this.onRename});

  final String name;
  final VoidCallback onRename;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      decoration: BoxDecoration(
        color: AppColors.lightSurface,
        borderRadius: AppRadii.panel,
        border: Border.all(color: AppColors.lightBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Room name',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.lightTextSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: AppColors.lightTextPrimary,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Rename',
            onPressed: onRename,
            icon: const Icon(Icons.edit_outlined, color: AppColors.brandBlue),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: AppColors.lightTextPrimary,
      ),
    );
  }
}

class _MemberTile extends StatelessWidget {
  const _MemberTile({
    required this.member,
    required this.isOwner,
    required this.isMe,
    this.onEditUpi,
  });

  final RoomMember member;
  final bool isOwner;
  final bool isMe;
  final VoidCallback? onEditUpi;

  @override
  Widget build(BuildContext context) {
    final String subtitle = member.isActive
        ? (member.upiId ?? (isMe ? 'Add your UPI ID' : 'No UPI ID'))
        : 'Left the room';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.lightSurface,
        borderRadius: AppRadii.panel,
        border: Border.all(color: AppColors.lightBorder),
      ),
      child: Row(
        children: [
          MemberAvatar(member: member),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isMe ? '${member.displayName} (you)' : member.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: member.isActive
                        ? AppColors.lightTextPrimary
                        : AppColors.lightTextSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.lightTextSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (isOwner)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Icon(
                Icons.workspace_premium_outlined,
                size: 18,
                color: AppColors.brandTeal,
              ),
            ),
          if (onEditUpi != null)
            IconButton(
              tooltip: 'Edit your UPI ID',
              onPressed: onEditUpi,
              icon: const Icon(
                Icons.edit_outlined,
                size: 18,
                color: AppColors.brandBlue,
              ),
            ),
        ],
      ),
    );
  }
}
