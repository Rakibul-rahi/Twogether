// The Firestore classes are faked by hand: there is no emulator in unit tests.
// ignore_for_file: subtype_of_sealed_class
import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:couple/core/analytics/analytics.dart';
import 'package:couple/core/backend/backend_client.dart';
import 'package:couple/core/utils/cloudinary_url.dart';
import 'package:couple/core/widgets/network_photo.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:couple/features/profile/data/user_repository.dart';
import 'package:couple/features/profile/domain/app_user.dart';
import 'package:couple/features/profile/presentation/profile_photo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

String _url(String id, [String uid = 'me']) =>
    'https://res.cloudinary.com/demo/image/upload/v1/users/$uid/profile/$id.jpg';

class _Users extends Fake implements UserRepository {
  final log = <String>[];
  Completer<void>? wait;
  bool fail = false;

  @override
  Future<void> setPhoto(String uid, File file, {String? replacing}) async {
    await wait?.future;
    if (fail) throw Exception('secret detail');
    log.add('set $uid ${file.path} replacing $replacing');
  }

  @override
  Future<void> removePhoto(String uid, String? current) async =>
      log.add('remove $uid $current');
}

class _Backend extends Fake implements BackendClient {
  _Backend(this.log);
  final List<String> log;
  bool failDelete = false;

  @override
  Future<Map<String, dynamic>> post(
    String path,
    Map<String, Object?> body,
  ) async {
    log.add('$path $body');
    if (failDelete && path == '/media/delete') throw Exception('down');
    return {};
  }
}

class _Db extends Fake implements FirebaseFirestore {
  _Db(this.log);
  final List<String> log;
  bool failWrite = false;

  @override
  DocumentReference<Map<String, dynamic>> doc(String path) => _Doc(this, path);
  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      _Collection(this);
}

class _Collection extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  _Collection(this.db);
  final _Db db;
  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) =>
      _Doc(db, 'users/new1');
}

class _Doc extends Fake implements DocumentReference<Map<String, dynamic>> {
  _Doc(this.db, this.path);
  final _Db db;
  @override
  final String path;
  @override
  String get id => path.split('/').last;
  @override
  Future<void> set(Map<String, dynamic> data, [SetOptions? options]) async {
    if (db.failWrite) throw Exception('refused');
    expect(options?.merge, isTrue, reason: 'the rest of the profile stays');
    final v = data['photoUrl'];
    db.log.add('write $path ${data.keys} ${v is FieldValue ? 'deleted' : v}');
  }
}

void main() {
  group('UserRepository', () {
    late List<String> log;
    late _Backend backend;
    late _Db db;
    late UserRepository repo;
    setUp(() {
      log = [];
      backend = _Backend(log);
      db = _Db(log);
      repo = UserRepository(
        db,
        backend,
        upload: (_, file) async {
          log.add('upload ${file.path}');
          return _url('new1');
        },
      );
    });

    test('uploads, saves, and only then deletes the old photo', () async {
      await repo.setPhoto('me', File('a.jpg'), replacing: _url('old1'));
      expect(log, [
        '/media/sign {profilePhotoId: new1}',
        'upload a.jpg',
        'write users/me (photoUrl) ${_url('new1')}',
        '/media/delete {profilePhotoId: old1}',
      ]);
    });

    test('a refused save keeps the old photo and cleans up the new', () async {
      db.failWrite = true;
      await expectLater(
        repo.setPhoto('me', File('a.jpg'), replacing: _url('old1')),
        throwsException,
      );
      expect(log.last, '/media/delete {profilePhotoId: new1}');
      expect(log.join(), isNot(contains('old1')));
    });

    test('a failed cleanup does not fail the change', () async {
      backend.failDelete = true;
      await repo.setPhoto('me', File('a.jpg'), replacing: _url('old1'));
      await repo.removePhoto('me', _url('new1'));
      expect(log, contains('write users/me (photoUrl) deleted'));
    });

    test('only finds ids of my own uploads', () {
      String? id(String? url) => UserRepository.profilePhotoId('me', url);
      expect(id(_url('abc1')), 'abc1');
      expect(id(_url('abc1', 'you')), isNull);
      expect(id('https://example.com/a.jpg'), isNull);
      expect(id(null), isNull);
    });
  });

  test('a profile photo is cropped around the face', () {
    expect(
      cloudinarySquare(_url('a'), 320, face: true),
      contains('/upload/c_fill,g_face,w_320,h_320,q_auto,f_auto/v1/users/'),
    );
    expect(cloudinarySquare(_url('a'), 320), isNot(contains('g_face')));
  });

  group('ProfilePhotoEditor', () {
    late _Users users;
    late List<String> events;
    String? picked;

    Future<void> pump(WidgetTester tester, {String? photoUrl}) async {
      NetworkPhoto.testMode = true;
      addTearDown(() => NetworkPhoto.testMode = false);
      users = _Users();
      events = [];
      picked = 'picked.jpg';
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUidProvider.overrideWithValue('me'),
            currentUserProfileProvider.overrideWith(
              (ref) => Stream.value(
                AppUser(id: 'me', displayName: 'Me', photoUrl: photoUrl),
              ),
            ),
            userRepositoryProvider.overrideWithValue(users),
            profilePhotoPickerProvider.overrideWithValue((_) async => picked),
            analyticsProvider.overrideWithValue(
              AppAnalytics((name, _) async => events.add(name)),
            ),
          ],
          child: const MaterialApp(home: Scaffold(body: ProfilePhotoEditor())),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> choose(WidgetTester tester, String open, String item) async {
      await tester.tap(find.text(open));
      await tester.pumpAndSettle();
      await tester.tap(find.text(item));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    testWidgets('adds a first photo and shows that it is saving', (t) async {
      await pump(t);
      users.wait = Completer();
      await choose(t, 'Add a photo', 'Choose from gallery');
      expect(find.text('Saving…'), findsOneWidget);
      expect(events, isEmpty);
      users.wait!.complete();
      await t.pumpAndSettle();
      expect(find.text('Saving…'), findsNothing);
      expect(users.log, ['set me picked.jpg replacing null']);
      expect(events, ['profile_photo_set']);
    });

    testWidgets('without a photo there is nothing to remove', (t) async {
      await pump(t);
      await t.tap(find.text('Add a photo'));
      await t.pumpAndSettle();
      expect(find.text('Remove photo'), findsNothing);
    });

    testWidgets('changes and removes a photo', (t) async {
      await pump(t, photoUrl: _url('old1'));
      await choose(t, 'Change photo', 'Take a photo');
      await t.pumpAndSettle();
      await choose(t, 'Change photo', 'Remove photo');
      await t.pumpAndSettle();
      expect(users.log, [
        'set me picked.jpg replacing ${_url('old1')}',
        'remove me ${_url('old1')}',
      ]);
    });

    testWidgets('cancelling the picker changes nothing', (t) async {
      await pump(t);
      picked = null;
      await choose(t, 'Add a photo', 'Choose from gallery');
      await t.pumpAndSettle();
      expect(users.log, isEmpty);
      expect(events, isEmpty);
    });

    testWidgets('a failure is explained and can be retried', (t) async {
      await pump(t);
      users.fail = true;
      await choose(t, 'Add a photo', 'Choose from gallery');
      expect(find.textContaining('save your photo'), findsOneWidget);
      expect(find.textContaining('secret detail'), findsNothing);
      expect(find.text('Add a photo'), findsOneWidget);
      expect(events, isEmpty);
    });
  });
}
