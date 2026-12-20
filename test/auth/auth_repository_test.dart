import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:couple/features/auth/data/auth_repository.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_test/flutter_test.dart';

class _Auth extends Fake implements FirebaseAuth {
  _Auth(this.code, {this.user});
  final String? code;
  User? user;

  @override
  User? get currentUser => user;

  @override
  Future<void> sendPasswordResetEmail({
    required String email,
    ActionCodeSettings? actionCodeSettings,
  }) async {
    if (code != null) throw FirebaseAuthException(code: code!);
  }
}

class _User extends Fake implements User {
  _User({
    required this.emailVerified,
    this.tokenVerified = false,
    this.onReload,
  });

  @override
  final bool emailVerified;
  final bool tokenVerified;
  final void Function()? onReload;
  final calls = <String>[];

  @override
  Future<void> reload() async {
    calls.add('reload');
    onReload?.call();
  }

  @override
  Future<IdTokenResult> getIdTokenResult([bool forceRefresh = false]) async =>
      _Token(tokenVerified);

  @override
  Future<String?> getIdToken([bool forceRefresh = false]) async {
    calls.add('getIdToken($forceRefresh)');
    return 'token';
  }
}

class _Token extends Fake implements IdTokenResult {
  _Token(this._verified);
  final bool _verified;

  @override
  Map<String, dynamic>? get claims => {'email_verified': _verified};
}

class _Db extends Fake implements FirebaseFirestore {}

class _Messaging extends Fake implements FirebaseMessaging {}

void main() {
  Future<void> reset(String? code) => AuthRepository(
    _Auth(code),
    _Db(),
    _Messaging(),
  ).sendPasswordReset('a@b.com');

  test(
    'a reset for an unknown email looks the same as for a known one',
    () async {
      await expectLater(reset(null), completes);
      await expectLater(reset('user-not-found'), completes);
    },
  );

  group('email confirmed?', () {
    Future<bool> check(_Auth auth) =>
        AuthRepository(auth, _Db(), _Messaging()).refreshEmailVerified();

    test('signed out or still unconfirmed: no', () async {
      expect(await check(_Auth(null)), isFalse);
      final user = _User(emailVerified: false);
      expect(await check(_Auth(null, user: user)), isFalse);
      expect(user.calls, ['reload']);
    });

    test('just confirmed: gets a new ID token, which the rules read', () async {
      final fresh = _User(emailVerified: true);
      final auth = _Auth(null);
      auth.user = _User(
        emailVerified: false,
        onReload: () => auth.user = fresh,
      );
      expect(await check(auth), isTrue);
      expect(fresh.calls, ['getIdToken(true)']);
    });

    test('known to be confirmed: no extra requests', () async {
      final user = _User(emailVerified: true, tokenVerified: true);
      expect(await check(_Auth(null, user: user)), isTrue);
      expect(user.calls, isEmpty);
    });
  });

  test('other reset failures are still reported', () async {
    await expectLater(
      reset('network-request-failed'),
      throwsA(isA<FirebaseAuthException>()),
    );
  });
}
