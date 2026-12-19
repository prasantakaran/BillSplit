import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../domain/services/entry_filter.dart';
import '../../domain/services/month_report.dart';
import '../screens/room_expense_detail_screen.dart';
import 'entry_filter_sheet.dart';
import 'history_style.dart';

String _shareLabel(MonthReport report, String uid, String myUid) =>
    uid == myUid ? 'Your share' : "${report.nameOf(uid)}'s share";

class MonthEntries extends StatefulWidget {
  const MonthEntries({
    super.key,
    required this.report,
    required this.myUid,
    required this.initialFilter,
  });
  final MonthReport report;
  final String myUid;
  final EntryFilter initialFilter;

  @override
  State<MonthEntries> createState() => _MonthEntriesState();
}

class _MonthEntriesState extends State<MonthEntries>
    with AutomaticKeepAliveClientMixin {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  final _collapsed = <int>{};
  late EntryFilter _filter = widget.initialFilter;
  late EntryResults _results;
  late Map<int, List<ReportEntry>> _groups;
  static final _date = DateFormat('EEE, d MMM');

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void didUpdateWidget(MonthEntries oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.report != oldWidget.report) _refresh();
  }

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _refresh() {
    _results = _filter.apply(widget.report.entries, _search.text);
    _groups = {};
    if (!_filter.byAmount) {
      for (final entry in _results.entries) {
        _groups.putIfAbsent(entry.day, () => []).add(entry);
      }
    }
  }

  void _apply(EntryFilter filter) {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      _filter = filter;
      _collapsed.clear();
      _refresh();
    });
  }

  void _reset() {
    _search.clear();
    _apply(const EntryFilter());
  }

  Future<void> _advanced() async {
    FocusScope.of(context).unfocus();
    final selected = await showModalBottomSheet<EntryFilter>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => EntryFilterSheet(filter: _filter, report: widget.report),
    );
    if (selected != null && mounted) _apply(selected);
  }

  String _description() {
    final f = _filter;
    final name = widget.report.nameOf;
    final uid = f.participantUid;
    final first = f.firstDay;
    final last = f.lastDay;
    String month() =>
        DateFormat.MMM().format(widget.report.summary.expenses.first.spentAt);
    return [
      if (f.payerUid != null) 'Paid by ${name(f.payerUid!)}',
      if (f.creatorUid != null) 'Added by ${name(f.creatorUid!)}',
      if (uid != null)
        '${_shareLabel(widget.report, uid, widget.myUid)} ${historyMoney(_results.participantTotalPaise!)}',
      if (first != null && last != null)
        first == last ? '$first ${month()}' : '$first–$last ${month()}',
      if (f.minPaise != null) 'Min ${historyMoney(f.minPaise!)}',
      if (f.maxPaise != null) 'Max ${historyMoney(f.maxPaise!)}',
      if (f.order != EntryOrder.newest) orderLabels[f.order]!,
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final filtered = _filter.hasLimits || _search.text.trim().isNotEmpty;
    final description = _description();
    return CustomScrollView(
      controller: _scroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _search,
                        onChanged: (_) => _apply(_filter),
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: 'Search items or description',
                          isDense: true,
                          filled: true,
                          fillColor: Colors.white,
                          prefixIcon: const Icon(Icons.search),
                          hintStyle: historyCaption,
                          border: OutlineInputBorder(
                            borderRadius: AppRadii.control,
                          ),
                          suffixIcon: _search.text.isEmpty
                              ? null
                              : IconButton(
                                  icon: const Icon(Icons.close),
                                  tooltip: 'Clear search',
                                  onPressed: () {
                                    _search.clear();
                                    _apply(_filter);
                                  },
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      tooltip: 'Filter and sort',
                      onPressed: _advanced,
                      icon: Badge(
                        isLabelVisible: description.isNotEmpty,
                        child: const Icon(Icons.tune),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _choice('All', !_filter.hasLimits, const EntryFilter()),
                      _choice(
                        'Paid by me',
                        _filter.payerUid == widget.myUid,
                        EntryFilter(payerUid: widget.myUid),
                      ),
                      _choice(
                        'My share',
                        _filter.participantUid == widget.myUid,
                        EntryFilter(participantUid: widget.myUid),
                      ),
                    ],
                  ),
                ),
                if (description.isNotEmpty || filtered)
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (description.isNotEmpty)
                              Text(description, style: historyCaption),
                            if (filtered)
                              Text(
                                '${entryCount(_results.entries.length)} · Filtered total ${historyMoney(_results.totalPaise)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.brandNavy,
                                  fontSize: 13,
                                ),
                              ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: _reset,
                        child: const Text('Clear all'),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        if (_results.entries.isEmpty)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Text(
                'No entries match your search or filters.',
                textAlign: TextAlign.center,
              ),
            ),
          )
        else if (_filter.byAmount)
          _list(_results.entries)
        else
          for (final group in _groups.entries) ...[
            SliverToBoxAdapter(child: _dayHeader(group.key, group.value.first)),
            if (!_collapsed.contains(group.key)) _list(group.value),
          ],
        const SliverToBoxAdapter(child: SizedBox(height: 32)),
      ],
    );
  }

  Widget _choice(String label, bool selected, EntryFilter value) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      side: BorderSide(
        color: selected ? AppColors.brandBlue : AppColors.lightBorder,
      ),
      selectedColor: AppColors.brandBlue,
      backgroundColor: Colors.white,
      labelStyle: TextStyle(
        color: selected ? Colors.white : AppColors.brandNavy,
        fontWeight: FontWeight.w600,
      ),
      onSelected: (_) => _apply(selected ? const EntryFilter() : value),
    ),
  );

  Widget _dayHeader(int day, ReportEntry first) => InkWell(
    onTap: () => setState(() {
      if (!_collapsed.remove(day)) _collapsed.add(day);
    }),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 16),
      child: Row(
        children: [
          Expanded(
            child: Text(
              _date.format(first.expense.spentAt),
              style: historyHeading.copyWith(fontSize: 14),
            ),
          ),
          Expanded(
            child: FittedBox(
              alignment: Alignment.centerRight,
              fit: BoxFit.scaleDown,
              child: Text(
                historyMoney(_results.dayTotals[day]!),
                style: historyHeading.copyWith(fontSize: 14),
              ),
            ),
          ),
          Icon(
            _collapsed.contains(day) ? Icons.expand_more : Icons.expand_less,
            size: 20,
          ),
        ],
      ),
    ),
  );

  Widget _list(List<ReportEntry> values) => SliverList.builder(
    itemCount: values.length,
    itemBuilder: (context, index) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: _EntryCard(
        entry: values[index],
        report: widget.report,
        myUid: widget.myUid,
        participantUid: _filter.participantUid,
        showDate: _filter.byAmount,
      ),
    ),
  );
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({
    required this.entry,
    required this.report,
    required this.myUid,
    required this.participantUid,
    required this.showDate,
  });
  final ReportEntry entry;
  final MonthReport report;
  final String myUid;
  final String? participantUid;
  final bool showDate;

  static final _clock = DateFormat('h:mm a');
  static final _dateTime = DateFormat('d MMM, h:mm a');

  @override
  Widget build(BuildContext context) {
    final expense = entry.expense;
    final count = expense.items.length;
    final payer = expense.payerUid == myUid
        ? 'You'
        : report.nameOf(expense.payerUid);
    final attribution = expense.createdByUid == expense.payerUid
        ? '$payer paid and added this'
        : '$payer paid · Added by ${expense.createdByUid == myUid ? 'you' : report.nameOf(expense.createdByUid)}';
    final uid = participantUid ?? myUid;
    final share = entry.shares[uid];
    final who = _shareLabel(report, uid, myUid);
    return HistoryPanel(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => RoomExpenseDetailScreen(
            expense: expense,
            members: report.members,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: Text(
                  entry.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: historyHeading.copyWith(fontSize: 15),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: FittedBox(
                  alignment: Alignment.centerRight,
                  fit: BoxFit.scaleDown,
                  child: Text(
                    historyMoney(entry.totalPaise),
                    style: historyHeading,
                  ),
                ),
              ),
              const Icon(
                Icons.chevron_right,
                color: AppColors.lightTextSecondary,
                size: 19,
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            attribution,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 10,
            runSpacing: 4,
            children: [
              Text(
                '${(showDate ? _dateTime : _clock).format(expense.spentAt)} · ${count > 0 ? (count == 1 ? '1 item' : '$count items') : memberCount(entry.shares.length)}',
                style: historyCaption,
              ),
              Text(
                share == null ? 'Not in split' : '$who ${historyMoney(share)}',
                style: historyCaption.copyWith(
                  color: AppColors.brandBlue,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
