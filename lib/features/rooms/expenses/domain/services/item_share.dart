import '../../../shared/domain/money.dart';

/// What one item costs each person sharing it.
///
/// Built on the same [Money.splitPaise] the settlement calculator uses, so the
/// figure shown while typing is exactly the figure that gets charged. When an
/// amount doesn't divide evenly the odd paisa is reported rather than hidden —
/// ₹89 across three people is ₹29.67 for two of them and ₹29.66 for the third,
/// not a rounded ₹29.67 that quietly fails to add up.
class ItemShare {
  const ItemShare({
    required this.people,
    required this.perHeadPaise,
    required this.oddPerHeadPaise,
    required this.oddCount,
  });

  final int people;

  /// What most people pay.
  final int perHeadPaise;

  /// What the remainder-bearing people pay, when the split is uneven.
  final int? oddPerHeadPaise;

  /// How many people pay [oddPerHeadPaise].
  final int oddCount;

  bool get isEven => oddPerHeadPaise == null;

  /// Null when there is nothing to show — no one selected, or no amount yet.
  static ItemShare? of({
    required int amountPaise,
    required List<String> participantUids,
  }) {
    if (participantUids.isEmpty || amountPaise <= 0) {
      return null;
    }

    final Map<String, int> shares = Money.splitPaise(
      amountPaise,
      participantUids,
    );
    final List<int> values = shares.values.toList()..sort();

    final int low = values.first;
    final int high = values.last;
    if (low == high) {
      return ItemShare(
        people: values.length,
        perHeadPaise: high,
        oddPerHeadPaise: null,
        oddCount: 0,
      );
    }

    // splitPaise only ever produces two distinct values, one paisa apart.
    return ItemShare(
      people: values.length,
      perHeadPaise: high,
      oddPerHeadPaise: low,
      oddCount: values.where((v) => v == low).length,
    );
  }
}
