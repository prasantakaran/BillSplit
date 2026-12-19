import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/constants/app_const.dart';
import '../core/flavor/app_flavor.dart';
import '../core/theme/app_theme.dart';
import '../features/auth/data/services/auth_service.dart';
import '../features/auth/domain/entities/app_user.dart';
import '../features/auth/presentation/providers/auth_provider.dart';
import '../features/notifications/domain/repositories/notifications_repository.dart';
import '../features/notifications/presentation/providers/notification_inbox_state.dart';
import '../features/rooms/presentation/providers/room_expense_draft.dart';
import '../features/splash/presentation/screens/splash_screen.dart';
import '../shared/providers/bill_flow_state.dart';
import '../shared/providers/repository_providers.dart';

/// Root widget
class BillSplitApp extends StatefulWidget {
  const BillSplitApp({super.key, this.authService});

  final AuthService? authService;

  /// Tapping a notification has to navigate from outside the widget tree.
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  @override
  State<BillSplitApp> createState() => _BillSplitAppState();
}

class _BillSplitAppState extends State<BillSplitApp> {
  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ...buildAuthProviders(widget.authService ?? AuthService()),
        ...buildRepositoryProviders(),
        ChangeNotifierProvider<BillFlowState>(create: (_) => BillFlowState()),
        // App-wide like BillFlowState: the scan flow pushes routes, and the
        // draft has to survive them.
        ChangeNotifierProvider<RoomExpenseDraft>(
          create: (_) => RoomExpenseDraft(),
        ),
        // App-wide so activity in any room is picked up, not just the one
        // currently open.
        ChangeNotifierProxyProvider2<
          AppUser?,
          NotificationsRepository?,
          NotificationInboxState
        >(
          // Eager: providers are lazy by default, which would tie the start of
          // the listener to something rendering the bell.
          lazy: false,
          create: (_) => NotificationInboxState(),
          update: (_, user, repository, inbox) =>
              inbox!..bind(uid: user?.uid, repository: repository),
        ),
      ],
      child: MaterialApp(
        navigatorKey: BillSplitApp.navigatorKey,
        title: AppConstants.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light.copyWith(
          textTheme: AppTheme.light.textTheme.apply(fontFamily: 'Outfit'),
        ),
        themeMode: ThemeMode.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: MediaQuery.textScalerOf(
              context,
            ).clamp(minScaleFactor: 0.85, maxScaleFactor: 1.3),
          ),
          child: AppFlavorConfig.isProd
              ? child!
              : Banner(
                  message: AppFlavorConfig.current.label,
                  location: BannerLocation.topEnd,
                  color: Colors.red.shade700,
                  child: child,
                ),
        ),
        home: const SplashScreen(),
      ),
    );
  }
}
