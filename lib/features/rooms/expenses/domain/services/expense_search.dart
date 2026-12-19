import '../models/room_expense.dart';

/// Dates are inclusive and compared in local calendar days.
class ExpenseSearch {
  ExpenseSearch({String query = '', DateTime? start, DateTime? end})
    : _text = query.trim().toLowerCase(),
      _first = start == null ? null : _day(start),
      _last = end == null ? null : _day(end);

  static int _day(DateTime d) => d.year * 10000 + d.month * 100 + d.day;
  final String _text;
  final int? _first;
  final int? _last;

  List<RoomExpense> filter(
    List<RoomExpense> expenses,
    String Function(DateTime) label,
  ) {
    if (_text.isEmpty && _first == null && _last == null) return expenses;
    return expenses
        .where((expense) {
          final day = _day(expense.spentAt);
          return (_first == null || day >= _first) &&
              (_last == null || day <= _last) &&
              (_text.isEmpty ||
                  label(expense.spentAt).toLowerCase().contains(_text));
        })
        .toList(growable: false);
  }
}
