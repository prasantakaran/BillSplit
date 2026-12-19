import 'package:bill_split/features/rooms/shared/domain/money.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Money.toPaise', () {
    test('rounds binary floating point noise away', () {
      // 0.1 + 0.2 is 0.30000000000000004 — truncation would give 30 paise
      // minus one, which is exactly the drift this type exists to remove.
      expect(Money.toPaise(0.1 + 0.2), 30);
      expect(Money.toPaise(142.0), 14200);
      expect(Money.toPaise(29.665), 2967);
    });

    test('round-trips through toRupees', () {
      for (final int paise in [0, 1, 99, 100, 2966, 14200, 999999]) {
        expect(Money.toPaise(Money.toRupees(paise)), paise);
      }
    });
  });

  group('Money.splitPaise', () {
    test('splits evenly when the total divides', () {
      final shares = Money.splitPaise(28400, ['p', 's']);

      expect(shares, {'p': 14200, 's': 14200});
    });

    test('hands the remainder to the first uids and still sums exactly', () {
      // ₹89 across three people: 29.67 + 29.67 + 29.66.
      final shares = Money.splitPaise(8900, ['c', 'a', 'b']);

      expect(shares, {'a': 2967, 'b': 2967, 'c': 2966});
      expect(shares.values.fold(0, (sum, v) => sum + v), 8900);
    });

    test('sums exactly for every group size and total', () {
      for (int people = 1; people <= 7; people++) {
        final uids = List.generate(people, (i) => 'u$i');
        for (int total = 0; total <= 1000; total++) {
          final shares = Money.splitPaise(total, uids);
          expect(
            shares.values.fold(0, (sum, v) => sum + v),
            total,
            reason: 'total $total across $people people',
          );
        }
      }
    });

    test('is deterministic regardless of input order', () {
      expect(
        Money.splitPaise(1000, ['c', 'a', 'b']),
        Money.splitPaise(1000, ['a', 'b', 'c']),
      );
    });

    test('handles negative totals without losing a paisa', () {
      final shares = Money.splitPaise(-8900, ['a', 'b', 'c']);

      expect(shares.values.fold(0, (sum, v) => sum + v), -8900);
    });

    test('returns empty for no uids rather than dividing by zero', () {
      expect(Money.splitPaise(500, const []), isEmpty);
    });
  });
}
