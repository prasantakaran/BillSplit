import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../../core/exceptions/data_exception.dart';
import '../../../../core/models/friend.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/app_showcase_display_service.dart';
import '../../../../core/utils/showcase_keys.dart';
import '../../../../shared/widgets/app_snackbar.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/show_case_widget.dart';
import '../../../auth/domain/entities/app_user.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../../../friends/domain/repositories/friends_repository.dart';
import '../../../friends/presentation/screens/friends_screen.dart';
import '../../../friends/presentation/widgets/add_friend_dialog.dart';
import '../../../history/presentation/screens/history_screen.dart';
import '../../../notifications/presentation/services/room_push_service.dart';
import '../../../notifications/presentation/widgets/notification_bell.dart';
import '../../../rooms/board/presentation/screens/room_detail_screen.dart';
import '../../../rooms/board/presentation/screens/rooms_screen.dart';
import '../../../scan/presentation/screens/scan_screen.dart';
import '../widgets/filtered_friends_list.dart';
import '../widgets/home_header.dart';
import '../widgets/home_nav_bar.dart';
import '../widgets/logout_dialog.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final FriendsRepository _repository;
  late final Stream<List<Friend>> _friendsStream;

  final ValueNotifier<String> _searchQuery = ValueNotifier<String>('');

  /// 0 = dashboard, 1 = shared rooms, 2 = bill history.
  final ValueNotifier<int> _tabIndex = ValueNotifier<int>(0);

  bool _navigatedAway = false;

  DateTime? _lastBackPressTime;
  static const Duration _exitPromptWindow = Duration(seconds: 2);

  @override
  void initState() {
    super.initState();
    _repository = context.read<FriendsRepository?>()!;
    _friendsStream = _repository.watchFriends();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      // Wait until both splash navigation and authentication have completed.
      // A cold-start push stays queued until this handler is available.
      final user = context.read<AppUser?>();
      if (user != null) {
        RoomPushService.instance.taps.attach(user.uid, (
          roomId,
          roomName,
        ) {
          if (!mounted) return;
          _navigatedAway = true;
          _push(RoomDetailScreen(roomId: roomId, roomName: roomName));
        });
      }
      await _resumeLostScan();
      if (mounted && !_navigatedAway) {
        AppShowcaseService.startIfUnseen(ShowcaseKeys.homeScreenId);
      }
    });
  }

  @override
  void dispose() {
    RoomPushService.instance.taps.detach();
    _searchQuery.dispose();
    _tabIndex.dispose();
    super.dispose();
  }

  Future<void> _resumeLostScan() async {
    try {
      final LostDataResponse response = await ImagePicker().retrieveLostData();
      if (!mounted || response.isEmpty) {
        return;
      }
      final List<XFile>? files = response.files;
      if (files == null || files.isEmpty) {
        return;
      }
      AppSnackbar.show(
        context,
        'Recovered your bill photo — continuing the scan.',
      );
      _navigatedAway = true;
      _push(ScanScreen(initialImagePath: files.first.path));
    } on Exception {
      // Nothing to resume; stay on the dashboard.
    }
  }

  Future<void> _addFriend() async {
    final Friend? friend = await AddFriendDialog.show(context);
    if (friend == null) {
      return;
    }
    try {
      await _repository.addFriend(friend);
    } on DataException catch (e) {
      if (!mounted) {
        return;
      }
      AppSnackbar.showError(context, 'Could not add friend: ${e.message}');
    }
  }

  void _push(Widget screen) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  Future<void> _confirmLogout() async {
    final bool confirmed = await LogoutDialog.show(context);
    if (!confirmed || !mounted) {
      return;
    }
    try {
      await context.read<AuthRepository>().signOut();
    } catch (_) {
      if (mounted) {
        AppSnackbar.showError(
          context,
          'Could not log out. Check your connection and try again.',
        );
      }
    }
  }

  void _onBackPressed() {
    final DateTime now = DateTime.now();
    final DateTime? last = _lastBackPressTime;
    if (last != null && now.difference(last) <= _exitPromptWindow) {
      SystemNavigator.pop();
      return;
    }
    _lastBackPressTime = now;
    AppSnackbar.show(context, 'Press again to exit.');
  }

  @override
  Widget build(BuildContext context) {
    final AppUser? user = context.watch<AppUser?>();

    return ValueListenableBuilder<int>(
      valueListenable: _tabIndex,
      builder: (context, tabIndex, _) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) {
            return;
          }
          _onBackPressed();
        },
        child: Scaffold(
          backgroundColor: AppColors.lightBackground,
          body: IndexedStack(
            index: tabIndex,
            children: [
              _buildDashboard(user),
              const RoomsScreen(),
              const HistoryScreen(),
            ],
          ),
          bottomNavigationBar: HomeNavBar(
            currentIndex: tabIndex,
            onTap: (index) => _tabIndex.value = index,
          ),
        ),
      ),
    );
  }

  /// The Home tab: greeting, scan card, searchable friends list.
  Widget _buildDashboard(AppUser? user) {
    return Scaffold(
      backgroundColor: AppColors.lightBackground,
      appBar: AppTopBar(
        title: 'BillSplit',
        actions: [
          const NotificationBell(),
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: _confirmLogout,
          ),
        ],
      ),
      floatingActionButton: AppShowcase(
        showcaseKey: ShowcaseKeys.homeAddFriendFab,
        group: ShowcaseKeys.homeGroup,
        title: 'Add Friends',
        description:
            'Add the people you split bills with — you\'ll pick '
            'from this list when assigning items.',
        icon: Icons.person_add_alt_1,
        child: FloatingActionButton.extended(
          // The tabs live in an IndexedStack, so every tab's FAB is mounted
          // at once and they would otherwise all claim the default hero tag.
          // Shared with FriendsScreen's identical FAB so it keeps morphing
          // across the push instead of fading.
          heroTag: addFriendFabHeroTag,
          onPressed: _addFriend,
          backgroundColor: AppColors.brandBlue,
          foregroundColor: Colors.white,
          icon: const Icon(Icons.person_add_alt_1),
          label: const Text('Add Friend'),
        ),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HomeHeader(
              welcomeName: user?.displayName ?? user?.email ?? 'there',
              uid: user?.uid ?? '',
              onScanTap: () => _push(const ScanScreen()),
              onSearchChanged: (value) => _searchQuery.value = value,
              onSeeAllTap: () => _push(const FriendsScreen()),
              onOpenRoomsTab: () => _tabIndex.value = 1,
            ),
            Expanded(
              child: StreamBuilder<List<Friend>>(
                stream: _friendsStream,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'Could not load friends.\n${snapshot.error}',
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
                  return FilteredFriendsList(
                    friends: snapshot.data!,
                    searchQuery: _searchQuery,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
