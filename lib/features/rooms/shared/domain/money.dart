/// Money for the rooms feature is held as whole paise in an [int], never as a
/// rupee [double].
///
/// Room balances are built by splitting shared costs and then netting them
/// against each other, so any per-person rounding error compounds across a
/// month of expenses. Integer paise plus [splitPaise] — which hands out the
/// remainder instead of rounding each share on its own — keeps the shares
/// summing back to the exact total.
abstract final class Money {
  static int? parseRupees(String text) {
    if (!RegExp(r'^\d{1,12}(\.\d{1,2})?$').hasMatch(text.trim())) return null;
    final parts = text.trim().split('.');
    return int.parse(parts.first) * 100 +
        (parts.length == 1 ? 0 : int.parse(parts.last.padRight(2, '0')));
  }

  static int toPaise(double rupees) => (rupees * 100).round();

  static double toRupees(int paise) => paise / 100;

  /// Splits [totalPaise] across [uids] as evenly as whole paise allow.
  ///
  /// The remainder is handed out one paisa at a time to the lexicographically
  /// first uids, so the same input always produces the same split. The result
  /// always sums to exactly [totalPaise]; ₹89 across three people gives
  /// 2967 + 2967 + 2966 paise.
  ///
  /// Returns an empty map when [uids] is empty — the caller decides what an
  /// unattributed cost means.
  static Map<String, int> splitPaise(int totalPaise, List<String> uids) {
    if (uids.isEmpty) {
      return const {};
    }

    final List<String> ordered = List<String>.of(uids)..sort();
    final int base = totalPaise ~/ ordered.length;
    // Dart truncates toward zero, so a negative total leaves a non-positive
    // remainder; `.abs()` keeps the loop bound correct either way.
    final int remainder = totalPaise - base * ordered.length;
    final int step = remainder.isNegative ? -1 : 1;

    final Map<String, int> shares = {};
    for (int i = 0; i < ordered.length; i++) {
      shares[ordered[i]] = base + (i < remainder.abs() ? step : 0);
    }
    return shares;
  }
}
