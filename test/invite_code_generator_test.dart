import 'package:bill_split/features/rooms/membership/domain/invite_code_generator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('InviteCodeGenerator.generate', () {
    test('produces 6 characters from the safe alphabet', () {
      for (int i = 0; i < 200; i++) {
        final String code = InviteCodeGenerator.generate();

        expect(code, hasLength(6));
        for (final int unit in code.codeUnits) {
          expect(
            InviteCodeGenerator.alphabet,
            contains(String.fromCharCode(unit)),
          );
        }
      }
    });

    test('omits the characters people misread off a phone screen', () {
      for (final String excluded in ['I', 'L', 'O', '0', '1']) {
        expect(InviteCodeGenerator.alphabet, isNot(contains(excluded)));
      }
    });
  });

  group('InviteCodeGenerator.normalize', () {
    test('uppercases and strips spacing people add when reading aloud', () {
      expect(InviteCodeGenerator.normalize(' 7k2 qx9 '), '7K2QX9');
      expect(InviteCodeGenerator.normalize('7k2-qx9'), '7K2QX9');
    });
  });

  group('InviteCodeGenerator.validate', () {
    test('accepts a well-formed code however it was typed', () {
      expect(InviteCodeGenerator.validate('AB23CD'), isNull);
      expect(InviteCodeGenerator.validate(' ab23-cd '), isNull);
    });

    test('rejects empty, wrong length, and excluded characters', () {
      expect(InviteCodeGenerator.validate(null), isNotNull);
      expect(InviteCodeGenerator.validate('   '), isNotNull);
      expect(InviteCodeGenerator.validate('AB23C'), isNotNull);
      expect(InviteCodeGenerator.validate('AB23CDE'), isNotNull);
      // O and 0 are not in the alphabet, so they can never be part of a code.
      expect(InviteCodeGenerator.validate('AB23C0'), isNotNull);
      expect(InviteCodeGenerator.validate('ABO3CD'), isNotNull);
    });
  });
}
