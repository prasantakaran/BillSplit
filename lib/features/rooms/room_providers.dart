import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../auth/domain/entities/app_user.dart';
import '../payment/data/services/share_plus_sharing_service.dart';
import '../payment/domain/services/sharing_service.dart';
import 'expenses/data/repositories/room_expenses_repository_impl.dart';
import 'expenses/domain/repositories/room_expenses_repository.dart';
import 'history/data/services/platform_month_report_exporter.dart';
import 'history/domain/services/month_report_exporter.dart';
import 'membership/data/repositories/rooms_repository_impl.dart';
import 'membership/data/repositories/shared_home_room_preference.dart';
import 'membership/domain/repositories/rooms_repository.dart';
import 'membership/domain/services/home_room_preference.dart';
import 'settlements/data/repositories/room_cycles_repository_impl.dart';
import 'settlements/domain/repositories/room_cycles_repository.dart';

/// Lazily open Firestore only after authentication. Each repository is
/// replaced when the signed-in user changes.
List<SingleChildWidget> roomProviders(FirebaseFirestore Function() db) {
  return [
    Provider<HomeRoomPreference>(
      create: (_) => const SharedHomeRoomPreference(),
    ),
    Provider<SharingService>(create: (_) => SharePlusSharingService()),
    Provider<MonthReportExporter>(
      create: (_) => const PlatformMonthReportExporter(),
    ),
    ProxyProvider<AppUser?, RoomsRepository?>(
      update: (_, user, _) => user == null
          ? null
          : RoomsRepositoryImpl(firestore: db(), uid: user.uid),
    ),
    ProxyProvider<AppUser?, RoomExpensesRepository?>(
      update: (_, user, _) => user == null
          ? null
          : RoomExpensesRepositoryImpl(firestore: db(), uid: user.uid),
    ),
    ProxyProvider<AppUser?, RoomCyclesRepository?>(
      update: (_, user, _) =>
          user == null ? null : RoomCyclesRepositoryImpl(firestore: db()),
    ),
  ];
}
