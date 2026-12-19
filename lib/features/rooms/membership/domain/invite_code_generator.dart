import 'dart:math';

/// Generates the short codes people paste into WhatsApp to invite a roommate.
abstract final class InviteCodeGenerator {
  /// Excludes `I`, `L`, `O`, `0` and `1` — the pairs that get misread when a
  /// code is copied off someone else's phone screen.
  static const String alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

  static const int length = 6;

  static final Random _random = Random.secure();

  static String generate() {
    final StringBuffer code = StringBuffer();
    for (int i = 0; i < length; i++) {
      code.write(alphabet[_random.nextInt(alphabet.length)]);
    }
    return code.toString();
  }

  /// Cleans up what the user typed: trims, uppercases, and drops the spaces
  /// and dashes people add when reading a code aloud.
  static String normalize(String input) =>
      input.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');

  /// Null when [code] is a well-formed invite code, otherwise the reason it
  /// is not — shaped like [Validators] so it can be used as a field validator.
  static String? validate(String? code) {
    final String normalized = normalize(code ?? '');
    if (normalized.isEmpty) {
      return 'Enter the invite code';
    }
    if (normalized.length != length) {
      return 'Invite codes are $length characters';
    }
    for (final int unit in normalized.codeUnits) {
      if (!alphabet.contains(String.fromCharCode(unit))) {
        return 'That code contains characters we don\'t use';
      }
    }
    return null;
  }
}
