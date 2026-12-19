import 'package:bill_split/features/rooms/shared/domain/cycle_id.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CycleId', () {
    test('formats a date as YYYY-MM', () {
      expect(CycleId.forDate(DateTime(2026, 7, 26)), '2026-07');
      expect(CycleId.forDate(DateTime(2026, 12, 31, 23, 59)), '2026-12');
    });

    test('rolls over the year', () {
      expect(CycleId.next('2026-12'), '2027-01');
      expect(CycleId.previous('2026-01'), '2025-12');
      expect(CycleId.next('2026-07'), '2026-08');
      expect(CycleId.previous('2026-07'), '2026-06');
    });

    test('sorts chronologically as plain strings', () {
      final ids = ['2026-10', '2025-12', '2026-02']..sort();

      expect(ids, ['2025-12', '2026-02', '2026-10']);
    });

    test('range is half-open from the 1st to the next 1st', () {
      final february = CycleId.range('2026-02');

      expect(february.start, DateTime(2026, 2));
      expect(february.end, DateTime(2026, 3));

      final december = CycleId.range('2026-12');
      expect(december.end, DateTime(2027));
    });

    test('reports days in month including leap years', () {
      expect(CycleId.daysInMonth('2026-02'), 28);
      expect(CycleId.daysInMonth('2028-02'), 29);
      expect(CycleId.daysInMonth('2026-07'), 31);
      expect(CycleId.daysInMonth('2026-04'), 30);
    });

    test('labels a cycle for display', () {
      expect(CycleId.label('2026-07'), 'July 2026');
      expect(CycleId.label('2026-01'), 'January 2026');
    });

    test('rejects malformed ids', () {
      expect(() => CycleId.label('2026'), throwsFormatException);
      expect(() => CycleId.label('2026-13'), throwsFormatException);
      expect(() => CycleId.label('not-a-cycle'), throwsFormatException);
    });
  });
}
