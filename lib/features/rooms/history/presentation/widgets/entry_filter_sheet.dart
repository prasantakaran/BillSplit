import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../shared/domain/cycle_id.dart';
import '../../../shared/domain/money.dart';
import '../../../shared/presentation/room_style.dart';
import '../../domain/services/entry_filter.dart';
import '../../domain/services/month_report.dart';

const orderLabels = {
  EntryOrder.newest: 'Newest first',
  EntryOrder.oldest: 'Oldest first',
  EntryOrder.highest: 'Highest amount',
  EntryOrder.lowest: 'Lowest amount',
};

class EntryFilterSheet extends StatefulWidget {
  const EntryFilterSheet({
    super.key,
    required this.filter,
    required this.report,
  });
  final EntryFilter filter;
  final MonthReport report;

  @override
  State<EntryFilterSheet> createState() => _EntryFilterSheetState();
}

class _EntryFilterSheetState extends State<EntryFilterSheet> {
  final _form = GlobalKey<FormState>();
  late final _month = CycleId.range(widget.report.summary.cycleId);
  late String? _payer = widget.filter.payerUid;
  late String? _creator = widget.filter.creatorUid;
  late String? _participant = widget.filter.participantUid;
  late int? _first = widget.filter.firstDay;
  late int? _last = widget.filter.lastDay;
  late EntryOrder _order = widget.filter.order;
  late final _min = _amount(widget.filter.minPaise);
  late final _max = _amount(widget.filter.maxPaise);

  TextEditingController _amount(int? value) => TextEditingController(
    text: value == null ? '' : Money.toRupees(value).toStringAsFixed(2),
  );

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  void _apply() {
    if (!_form.currentState!.validate()) return;
    Navigator.pop(
      context,
      EntryFilter(
        payerUid: _payer,
        creatorUid: _creator,
        participantUid: _participant,
        minPaise: Money.parseRupees(_min.text),
        maxPaise: Money.parseRupees(_max.text),
        firstDay: _first,
        lastDay: _last,
        order: _order,
      ),
    );
  }

  DateTime _date(int day) =>
      DateTime(_month.start.year, _month.start.month, day);

  Future<void> _pickDates() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: _month.start,
      lastDate: _date(CycleId.daysInMonth(widget.report.summary.cycleId)),
      initialDateRange: _first == null
          ? null
          : DateTimeRange(start: _date(_first!), end: _date(_last!)),
      helpText: 'Choose one day or a date range',
    );
    if (mounted && picked != null) {
      setState(() {
        _first = picked.start.day;
        _last = picked.end.day;
      });
    }
  }

  Widget _person(
    String label,
    String? value,
    Iterable<String> ids,
    ValueChanged<String?> change,
  ) {
    final uids = {...ids, ?value}.toList()
      ..sort(
        (a, b) => widget.report.nameOf(a).compareTo(widget.report.nameOf(b)),
      );
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: DropdownButtonFormField<String>(
        isExpanded: true,
        initialValue: value ?? '',
        decoration: InputDecoration(labelText: label),
        items: [
          const DropdownMenuItem(value: '', child: Text('Anyone')),
          for (final uid in uids.where((id) => id.isNotEmpty))
            DropdownMenuItem(
              value: uid,
              child: Text(
                widget.report.nameOf(uid),
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: (uid) => change(uid == '' ? null : uid),
      ),
    );
  }

  Widget _amountField(TextEditingController controller, String label) =>
      TextFormField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: label,
          prefixText: '₹ ',
          errorMaxLines: 2,
        ),
        validator: (text) {
          if (text == null || text.trim().isEmpty) return null;
          final value = Money.parseRupees(text);
          if (value == null) return 'Enter a valid amount';
          if (controller == _max &&
              value < (Money.parseRupees(_min.text) ?? 0)) {
            return 'Below minimum';
          }
          return null;
        },
      );

  @override
  Widget build(BuildContext context) {
    final entries = widget.report.entries;
    final date = DateFormat('d MMM');
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text('Filter and sort', style: roomHeading),
                  ),
                  TextButton(
                    onPressed: () =>
                        Navigator.pop(context, const EntryFilter()),
                    child: const Text('Reset'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<EntryOrder>(
                initialValue: _order,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Sort by'),
                items: [
                  for (final order in EntryOrder.values)
                    DropdownMenuItem(
                      value: order,
                      child: Text(orderLabels[order]!),
                    ),
                ],
                onChanged: (value) => _order = value ?? _order,
              ),
              const SizedBox(height: 14),
              _person(
                'Paid by',
                _payer,
                entries.map((e) => e.expense.payerUid),
                (value) => _payer = value,
              ),
              _person(
                'Added by',
                _creator,
                entries.map((e) => e.expense.createdByUid),
                (value) => _creator = value,
              ),
              _person(
                'Included in split',
                _participant,
                widget.report.shareCounts.keys,
                (value) => _participant = value,
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _amountField(_min, 'Minimum')),
                  const SizedBox(width: 10),
                  Expanded(child: _amountField(_max, 'Maximum')),
                ],
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.date_range_outlined,
                  color: AppColors.brandBlue,
                ),
                title: Text(
                  _first == null
                      ? 'Any date in ${widget.report.summary.label}'
                      : '${date.format(_date(_first!))} – ${date.format(_date(_last!))}',
                ),
                onTap: _pickDates,
                trailing: _first == null
                    ? null
                    : IconButton(
                        tooltip: 'Remove dates',
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() {
                          _first = null;
                          _last = null;
                        }),
                      ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _apply,
                  child: const Text('Apply filters'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
