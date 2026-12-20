import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:couple/core/backend/backend_client.dart';
import 'package:couple/core/errors/friendly_error.dart';
import 'package:couple/features/auth/data/auth_repository.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_test/flutter_test.dart';

class _Auth extends Fake implements FirebaseAuth {
  _Auth(this.code, {this.user});
  final String? code;
  User? user;

  final log = <String>[];

  @override
  User? get currentUser => user;

  @override
  Future<void> signOut() async => log.add('signOut');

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
    this.reauthError,
  });

  /// Thrown by reauthenticateWithCredential, if set.
  final String? reauthError;

  @override
  String? get email => 'a@b.com';

  @override
  Future<UserCredential> reauthenticateWithCredential(AuthCredential credential) async {
    calls.add('reauth(${credential.providerId})');
    if (reauthError != null) throw FirebaseAuthException(code: reauthError!);
    return _Credential();
  }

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

class _Credential extends Fake implements UserCredential {}

class _Db extends Fake implements FirebaseFirestore {}

class _Messaging extends Fake implements FirebaseMessaging {
  final log = <String>[];

  @override
  Future<void> deleteToken() async => log.add('deleteToken');
}

class _Backend extends Fake implements BackendClient {
  _Backend({this.status});

  /// Fail every call with this status, if set.
  final int? status;
  final paths = <String>[];

  @override
  Future<Map<String, dynamic>> post(String path, Map<String, Object?> body) async {
    paths.add(path);
    if (status != null) throw BackendException('fail', statusCode: status);
    return {'ok': true};
  }
}

void main() {
  Future<void> reset(String? code) => AuthRepository(
    _Auth(code),
    _Db(),
    _Messaging(),
    _Backend(),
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
        AuthRepository(auth, _Db(), _Messaging(), _Backend()).refreshEmailVerified();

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

  group('delete account', () {
    test('asks for the password again, refreshes the token, has the Worker delete everything, then signs out',
        () async {
      final user = _User(emailVerified: true);
      final auth = _Auth(null, user: user);
      final messaging = _Messaging();
      final backend = _Backend();
      await AuthRepository(auth, _Db(), messaging, backend).deleteAccount('secret');
      expect(user.calls, ['reauth(password)', 'getIdToken(true)']);
      expect(backend.paths, ['/account/delete']);
      expect(messaging.log, ['deleteToken']);
      expect(auth.log, ['signOut']);
    });

    test('a wrong password says so and deletes nothing', () async {
      for (final code in ['wrong-password', 'invalid-credential']) {
        final backend = _Backend();
        final auth = _Auth(null, user: _User(emailVerified: true, reauthError: code));
        await expectLater(
          AuthRepository(auth, _Db(), _Messaging(), backend).deleteAccount('nope'),
          throwsA(isA<FriendlyException>().having((e) => e.message, 'message', "That password isn't right.")),
        );
        expect(backend.paths, isEmpty);
        expect(auth.log, isEmpty);
      }
    });

    test('when the Worker fails the person stays signed in and can try again', () async {
      final auth = _Auth(null, user: _User(emailVerified: true));
      await expectLater(
        AuthRepository(auth, _Db(), _Messaging(), _Backend(status: 500)).deleteAccount('secret'),
        throwsA(isA<BackendException>()),
      );
      expect(auth.log, isEmpty);
    });

    test('signed out: asks to sign in again', () async {
      await expectLater(
        AuthRepository(_Auth(null), _Db(), _Messaging(), _Backend()).deleteAccount('x'),
        throwsA(isA<FriendlyException>()),
      );
    });
  });

  test('other reset failures are still reported', () async {
    await expectLater(
      reset('network-request-failed'),
      throwsA(isA<FirebaseAuthException>()),
    );
  });
}
