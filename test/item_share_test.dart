import 'package:bill_split/features/rooms/expenses/domain/services/item_share.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ItemShare', () {
    test('reports a single figure when the amount divides evenly', () {
      // Doi ₹20 shared by both.
      final ItemShare share = ItemShare.of(
        amountPaise: 2000,
        participantUids: const ['p', 's'],
      )!;

      expect(share.people, 2);
      expect(share.perHeadPaise, 1000);
      expect(share.isEven, isTrue);
      expect(share.oddPerHeadPaise, isNull);
      expect(share.oddCount, 0);
    });

    test('one person pays the whole amount', () {
      // Dudh ₹10, only Prasanta.
      final ItemShare share = ItemShare.of(
        amountPaise: 1000,
        participantUids: const ['p'],
      )!;

      expect(share.people, 1);
      expect(share.perHeadPaise, 1000);
      expect(share.isEven, isTrue);
    });

    test('surfaces the odd paisa instead of rounding it away', () {
      // ₹89 across three: 29.67 + 29.67 + 29.66.
      final ItemShare share = ItemShare.of(
        amountPaise: 8900,
        participantUids: const ['a', 'b', 'c'],
      )!;

      expect(share.isEven, isFalse);
      expect(share.perHeadPaise, 2967);
      expect(share.oddPerHeadPaise, 2966);
      expect(share.oddCount, 1);

      // The figures shown must still add back to the item's price.
      final int total =
          share.perHeadPaise * (share.people - share.oddCount) +
          share.oddPerHeadPaise! * share.oddCount;
      expect(total, 8900);
    });

    test('always adds back to the amount for any split', () {
      for (int people = 1; people <= 6; people++) {
        final uids = List.generate(people, (i) => 'u$i');
        for (int amount = 1; amount <= 400; amount++) {
          final ItemShare share = ItemShare.of(
            amountPaise: amount,
            participantUids: uids,
          )!;

          final int total =
              share.perHeadPaise * (share.people - share.oddCount) +
              (share.oddPerHeadPaise ?? 0) * share.oddCount;

          expect(
            total,
            amount,
            reason: '$amount paise across $people people',
          );
        }
      }
    });

    test('shows nothing when there is nothing to show', () {
      expect(
        ItemShare.of(amountPaise: 2000, participantUids: const []),
        isNull,
      );
      expect(
        ItemShare.of(amountPaise: 0, participantUids: const ['p', 's']),
        isNull,
      );
      expect(
        ItemShare.of(amountPaise: -500, participantUids: const ['p']),
        isNull,
      );
    });
  });
}
