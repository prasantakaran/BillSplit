import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../features/auth/domain/entities/app_user.dart';
import '../../features/friends/data/repositories/friends_repository_impl.dart';
import '../../features/friends/domain/repositories/friends_repository.dart';
import '../../features/history/data/repositories/bills_repository_impl.dart';
import '../../features/history/domain/repositories/bills_repository.dart';
import '../../features/notifications/data/repositories/notifications_repository_impl.dart';
import '../../features/notifications/domain/repositories/notifications_repository.dart';
import '../../features/results/data/repository/save_bill_impl_repo.dart';
import '../../features/results/domain/repository/save_bill_repo.dart';
import '../../features/rooms/data/repositories/room_cycles_repository_impl.dart';
import '../../features/rooms/data/repositories/room_expenses_repository_impl.dart';
import '../../features/rooms/data/repositories/rooms_repository_impl.dart';
import '../../features/rooms/data/services/platform_month_report_exporter.dart';
import '../../features/rooms/domain/repositories/room_cycles_repository.dart';
import '../../features/rooms/domain/repositories/room_expenses_repository.dart';
import '../../features/rooms/domain/repositories/rooms_repository.dart';
import '../../features/rooms/domain/services/month_report_exporter.dart';

List<SingleChildWidget> buildRepositoryProviders({
  FirebaseFirestore? firestore,
}) {
  // Resolve only once a user is signed in. The auth/splash path also runs in
  // widget tests where Firebase intentionally has not been initialized.
  FirebaseFirestore db() => firestore ?? FirebaseFirestore.instance;

  return [
    Provider<MonthReportExporter>(
      create: (_) => const PlatformMonthReportExporter(),
    ),
    ProxyProvider<AppUser?, FriendsRepository?>(
      update: (_, user, _) => user == null
          ? null
          : FriendsRepositoryImpl(firestore: db(), uid: user.uid),
    ),

    ProxyProvider<AppUser?, BillsRepository?>(
      update: (_, user, _) => user == null
          ? null
          : BillsRepositoryImpl(firestore: db(), uid: user.uid),
    ),

    ProxyProvider<AppUser?, SaveBillRepository?>(
      update: (_, user, _) => user == null
          ? null
          : SaveBillImplRepo(firestore: db(), uid: user.uid),
    ),

    ProxyProvider<AppUser?, RoomsRepository?>(
      update: (_, user, _) => user == null
          ? null
          : RoomsRepositoryImpl(firestore: db(), uid: user.uid),
    ),

    // Room-scoped data takes the roomId per call rather than at construction,
    // because the selected room changes as the user navigates.
    ProxyProvider<AppUser?, RoomExpensesRepository?>(
      update: (_, user, _) => user == null
          ? null
          : RoomExpensesRepositoryImpl(firestore: db(), uid: user.uid),
    ),

    ProxyProvider<AppUser?, RoomCyclesRepository?>(
      update: (_, user, _) =>
          user == null ? null : RoomCyclesRepositoryImpl(firestore: db()),
    ),

    // Only the trusted sender creates inbox entries.
    ProxyProvider<AppUser?, NotificationsRepository?>(
      update: (_, user, _) => user == null
          ? null
          : NotificationsRepositoryImpl(firestore: db(), uid: user.uid),
    ),
  ];
}
