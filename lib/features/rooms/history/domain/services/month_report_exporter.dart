import 'month_report.dart';

abstract interface class MonthReportExporter {
  /// Returns false when the user dismisses the save dialog.
  Future<bool> save(String roomName, MonthReport report);
  Future<void> share(String roomName, MonthReport report);
}
