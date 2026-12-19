import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../shared/presentation/room_style.dart';
import '../../domain/services/entry_filter.dart';
import '../../domain/services/month_report.dart';
import 'entry_filter_sheet.dart';
import 'history_style.dart';
import 'month_entry_card.dart';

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
    _groups = _filter.byAmount ? const {} : _results.groupByDay();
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
        '${shareLabel(widget.report, uid, widget.myUid)} ${roomMoney(_results.participantTotalPaise!)}',
      if (first != null && last != null)
        first == last ? '$first ${month()}' : '$first–$last ${month()}',
      if (f.minPaise != null) 'Min ${roomMoney(f.minPaise!)}',
      if (f.maxPaise != null) 'Max ${roomMoney(f.maxPaise!)}',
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
                          hintStyle: roomCaption,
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
                              Text(description, style: roomCaption),
                            if (filtered)
                              Text(
                                '${entryCount(_results.entries.length)} · Filtered total ${roomMoney(_results.totalPaise)}',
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
              style: roomHeading.copyWith(fontSize: 14),
            ),
          ),
          Expanded(
            child: FittedBox(
              alignment: Alignment.centerRight,
              fit: BoxFit.scaleDown,
              child: Text(
                roomMoney(_results.dayTotals[day]!),
                style: roomHeading.copyWith(fontSize: 14),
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
      child: MonthEntryCard(
        entry: values[index],
        report: widget.report,
        myUid: widget.myUid,
        participantUid: _filter.participantUid,
        showDate: _filter.byAmount,
      ),
    ),
  );
}
