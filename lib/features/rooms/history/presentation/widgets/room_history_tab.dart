import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../../shared/widgets/dashboard_message.dart';
import '../../../shared/presentation/room_style.dart';
import '../providers/room_history_state.dart';
import '../screens/month_report_screen.dart';
import 'month_summary_card.dart';

class RoomHistoryTab extends StatelessWidget {
  const RoomHistoryTab({
    super.key,
    required this.currentId,
    required this.roomName,
    required this.myUid,
  });
  final String currentId;
  final String roomName;
  final String myUid;

  @override
  Widget build(BuildContext context) {
    final history = context.watch<RoomHistoryState>();
    if (history.hasError) {
      return const Center(child: Text('Could not load room history.'));
    }
    if (history.loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (history.ids.isEmpty) {
      return const DashboardMessage(
        icon: Icons.history_outlined,
        title: 'No history yet',
        subtitle:
            'Your monthly reports will appear here after the first expense.',
      );
    }
    return ListView.builder(
      key: const PageStorageKey('room-history'),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
      itemCount: history.ids.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text(
              'Tap a month for details. Use Clear only after receiving money.',
              style: roomCaption,
            ),
          );
        }
        final id = history.ids[index - 1];
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: MonthSummaryCard(
            key: ValueKey(id),
            roomId: history.roomId,
            report: history.report(id)!,
            myUid: myUid,
            isCurrent: id == currentId,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => MonthReportScreen(
                  history: history,
                  initialId: id,
                  roomName: roomName,
                  myUid: myUid,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
