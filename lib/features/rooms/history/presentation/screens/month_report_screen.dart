import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../shared/widgets/app_snackbar.dart';
import '../../../shared/presentation/room_style.dart';
import '../../domain/services/entry_filter.dart';
import '../../domain/services/month_report.dart';
import '../../domain/services/month_report_exporter.dart';
import '../providers/room_history_state.dart';
import '../widgets/history_style.dart';
import '../widgets/month_entries.dart';
import '../widgets/month_insights.dart';
import '../widgets/month_members.dart';
import '../widgets/month_payments.dart';

enum _ReportAction { save, share }

class MonthReportScreen extends StatefulWidget {
  const MonthReportScreen({
    super.key,
    required this.history,
    required this.initialId,
    required this.roomName,
    required this.myUid,
  });
  final RoomHistoryState history;
  final String initialId;
  final String roomName;
  final String myUid;

  @override
  State<MonthReportScreen> createState() => _MonthReportScreenState();
}

class _MonthReportScreenState extends State<MonthReportScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 4, vsync: this);
  late String _id = widget.initialId;
  EntryFilter _initialFilter = const EntryFilter();
  int _selection = 0;
  bool _exporting = false;

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _select(String id) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _id = id;
      _initialFilter = const EntryFilter();
    });
  }

  void _viewEntries(EntryFilter filter) {
    setState(() {
      _initialFilter = filter;
      _selection++;
    });
    _tabs.animateTo(0);
  }

  Future<void> _export(_ReportAction action, MonthReport report) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final exporter = context.read<MonthReportExporter>();
      if (action == _ReportAction.save) {
        final saved = await exporter.save(widget.roomName, report);
        if (mounted && saved) {
          AppSnackbar.showSuccess(context, 'Monthly report saved.');
        }
      } else {
        await exporter.share(widget.roomName, report);
      }
    } catch (error) {
      debugPrint('Report export failed: ${error.runtimeType}');
      if (mounted) {
        AppSnackbar.showError(
          context,
          'Could not export the report. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.history,
    builder: (context, _) {
      final history = widget.history;
      final report = history.report(_id);
      if (report == null || history.hasError) {
        return Scaffold(
          appBar: AppBar(title: const Text('Room history')),
          body: Center(
            child: Text(
              history.hasError
                  ? 'Could not load this month.'
                  : 'No entries left in this month.',
            ),
          ),
        );
      }
      final ids = history.ids;
      final index = ids.indexOf(_id);
      final summary = report.summary;
      return Scaffold(
        backgroundColor: AppColors.lightBackground,
        appBar: AppBar(
          toolbarHeight: kMinInteractiveDimension,
          centerTitle: true,
          title: Text(
            summary.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          backgroundColor: AppColors.brandNavy,
          foregroundColor: Colors.white,
          actions: [
            if (_exporting)
              const Padding(
                padding: EdgeInsets.all(16),
                child: SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                ),
              )
            else
              PopupMenuButton<_ReportAction>(
                tooltip: 'Export full month',
                icon: const Icon(Icons.ios_share_rounded),
                onSelected: (action) => _export(action, report),
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: _ReportAction.save,
                    child: Text('Save full month as PDF'),
                  ),
                  PopupMenuItem(
                    value: _ReportAction.share,
                    child: Text('Share monthly PDF'),
                  ),
                ],
              ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              if (MediaQuery.viewInsetsOf(context).bottom == 0)
                ColoredBox(
                  color: AppColors.brandNavy,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
                    child: Row(
                      children: [
                        _Arrow(
                          older: true,
                          onTap: index + 1 < ids.length
                              ? () => _select(ids[index + 1])
                              : null,
                        ),
                        Expanded(
                          child: Column(
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  roomMoney(summary.totalPaise),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 24,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              Text(
                                '${entryCount(summary.entryCount)} · ${memberCount(report.balances.length)}',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        _Arrow(
                          older: false,
                          onTap: index > 0
                              ? () => _select(ids[index - 1])
                              : null,
                        ),
                      ],
                    ),
                  ),
                ),
              Material(
                color: Colors.white,
                child: TabBar(
                  controller: _tabs,
                  labelColor: AppColors.brandBlue,
                  unselectedLabelColor: AppColors.lightTextSecondary,
                  indicatorColor: AppColors.brandBlue,
                  dividerColor: AppColors.lightBorder,
                  labelPadding: const EdgeInsets.symmetric(horizontal: 3),
                  labelStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  textScaler: MediaQuery.textScalerOf(
                    context,
                  ).clamp(maxScaleFactor: 1.25),
                  tabs: const [
                    Tab(text: 'All entries'),
                    Tab(text: 'Members'),
                    Tab(text: 'Payments'),
                    Tab(text: 'Insights'),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabs,
                  children: [
                    if (summary.entryCount == 0)
                      const Center(child: Text('No expenses dated this month.'))
                    else
                      MonthEntries(
                        key: ValueKey((_id, _selection)),
                        report: report,
                        myUid: widget.myUid,
                        initialFilter: _initialFilter,
                      ),
                    MonthMembers(
                      key: ValueKey('members-$_id'),
                      report: report,
                      myUid: widget.myUid,
                      onView: _viewEntries,
                    ),
                    MonthPayments(
                      key: ValueKey('payments-$_id'),
                      report: report,
                      roomId: history.roomId,
                      myUid: widget.myUid,
                    ),
                    if (summary.entryCount == 0)
                      const Center(
                        child: Text('No spending to analyse this month.'),
                      )
                    else
                      MonthInsightsView(
                        key: ValueKey('insights-$_id'),
                        report: report,
                        previousTotal: history.previousTotal(_id),
                        onView: _viewEntries,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _Arrow extends StatelessWidget {
  const _Arrow({required this.older, this.onTap});
  final bool older;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onTap,
    tooltip: older ? 'Previous month with entries' : 'Next month with entries',
    color: Colors.white,
    disabledColor: Colors.white24,
    icon: Icon(older ? Icons.chevron_left : Icons.chevron_right),
  );
}
