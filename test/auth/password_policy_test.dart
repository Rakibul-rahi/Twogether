import 'package:couple/features/auth/domain/password_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('accepts long passwords, passphrases and other scripts', () {
    for (final p in [
      'secret-password',
      'correct horse battery',
      'tr0ub4dor&3x',
      'আমারগোপনকথাটি',
    ]) {
      expect(newPasswordProblem(p), isNull, reason: p);
    }
  });

  test('refuses short, repetitive, digits-only and common passwords', () {
    for (final p in [
      '',
      'abc123',
      'x7!kQ2pLm',
      'aaaaaaaaaaaa',
      '1234567890',
      '2019-02-14!',
      'Password123!',
      'iloveyou12',
      '123qwerty456',
    ]) {
      expect(newPasswordProblem(p), isNotNull, reason: p);
    }
  });

  test('refuses the email name, but not a very short one', () {
    expect(
      newPasswordProblem('alice.smith-99', email: ' Alice.Smith@example.com '),
      isNotNull,
    );
    expect(
      newPasswordProblem('blue mountain tea', email: 'me@example.com'),
      isNull,
    );
  });
}
