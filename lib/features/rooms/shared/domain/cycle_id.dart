/// A room's expenses are grouped into monthly cycles identified by a
/// `'YYYY-MM'` string.
///
/// The string form is deliberate: it is the Firestore document id, it sorts
/// chronologically as plain text, and `<=` / `>=` on two ids compares months
/// without parsing. Recurring charges rely on that comparison.
abstract final class CycleId {
  static const List<String> _monthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static String forDate(DateTime date) => _format(date.year, date.month);

  static String next(String id) {
    final (int year, int month) = _parse(id);
    return month == 12 ? _format(year + 1, 1) : _format(year, month + 1);
  }

  static String previous(String id) {
    final (int year, int month) = _parse(id);
    return month == 1 ? _format(year - 1, 12) : _format(year, month - 1);
  }

  /// Half-open range for the cycle: `start <= spentAt < end`.
  static ({DateTime start, DateTime end}) range(String id) {
    final (int year, int month) = _parse(id);
    return (
      start: DateTime(year, month),
      // DateTime normalises month 13 to January of the next year.
      end: DateTime(year, month + 1),
    );
  }

  static String label(String id) {
    final (int year, int month) = _parse(id);
    return '${_monthNames[month - 1]} $year';
  }

  /// Number of days in the cycle's month, accounting for leap years.
  static int daysInMonth(String id) {
    final (int year, int month) = _parse(id);
    return DateTime(year, month + 1, 0).day;
  }

  static String _format(int year, int month) =>
      '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}';

  static (int, int) _parse(String id) {
    final List<String> parts = id.split('-');
    final int? year = parts.length == 2 ? int.tryParse(parts[0]) : null;
    final int? month = parts.length == 2 ? int.tryParse(parts[1]) : null;
    if (year == null || month == null || month < 1 || month > 12) {
      throw FormatException('Invalid cycle id: $id');
    }
    return (year, month);
  }
}
