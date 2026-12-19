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
import '../../features/rooms/room_providers.dart';

List<SingleChildWidget> buildRepositoryProviders({
  FirebaseFirestore? firestore,
}) {
  // Resolve only once a user is signed in. The auth/splash path also runs in
  // widget tests where Firebase intentionally has not been initialized.
  FirebaseFirestore db() => firestore ?? FirebaseFirestore.instance;

  return [
    ...roomProviders(db),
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

    // Only the trusted sender creates inbox entries.
    ProxyProvider<AppUser?, NotificationsRepository?>(
      update: (_, user, _) => user == null
          ? null
          : NotificationsRepositoryImpl(firestore: db(), uid: user.uid),
    ),
  ];
}
