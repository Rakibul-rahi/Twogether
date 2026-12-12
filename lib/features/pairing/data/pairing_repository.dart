import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/backend/backend_client.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/firebase/firestore_paths.dart';

class Invite {
  const Invite({required this.code, required this.expiresAt});

  final String code;
  final DateTime expiresAt;

  bool get isLive => expiresAt.isAfter(DateTime.now());
}

/// Not offered in the UI yet (decision D7): the domain is a placeholder we don't own. Re-add a "Copy invite link"
/// button only after replacing it with our own domain and configuring Android App Links / iOS Universal Links.
String inviteLink(String code) => 'https://couple.app/invite/$code';

/// A pairing problem with a message written for the user (shown as is).
class PairingException extends FriendlyException {
  const PairingException(super.message);
}

// No 0/O/1/I so a code can be read aloud. Must match the pattern in firestore.rules.
const _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
const _codeLength = 6;
const _inviteTtl = Duration(hours: 48);
const _purgeAfter = Duration(days: 30);

/// Pairing runs in the app (no Cloud Functions on the free plan). Every step is a single
/// transaction or batch that Firestore security rules validate: codes are one-time, expire,
/// can't be listed, and can only create a couple of the inviter and the person using the code.
class PairingRepository {
  PairingRepository(this._db, this._auth, this._backend);

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;
  final BackendClient _backend;
  final _random = Random.secure();

  String get _uid {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw const PairingException('Sign in first.');
    return uid;
  }

  String _newCode() => List.generate(_codeLength, (_) => _alphabet[_random.nextInt(_alphabet.length)]).join();

  /// Makes a new one-time code, optionally with a sealed message, and cancels the previous code.
  Future<Invite> createInvite({String? firstLetterTitle, String? firstLetterBody}) async {
    final uid = _uid;
    final userRef = _db.doc(FirestorePaths.user(uid));
    final user = (await userRef.get()).data() ?? const {};
    if (user['coupleId'] != null) throw const PairingException("You're already paired.");
    final previous = user['inviteCode'] as String?;

    final body = firstLetterBody?.trim() ?? '';
    final hasLetter = body.isNotEmpty;
    final expiresAt = DateTime.now().add(_inviteTtl);

    for (var attempt = 0; attempt < 5; attempt++) {
      final code = _newCode();
      final inviteRef = _db.doc(FirestorePaths.invite(code));
      final created = await _db.runTransaction((tx) async {
        if ((await tx.get(inviteRef)).exists) return false; // taken, try another
        tx.set(inviteRef, {
          'inviterUid': uid,
          'createdAt': FieldValue.serverTimestamp(),
          'expiresAt': Timestamp.fromDate(expiresAt),
          'hasLetter': hasLetter,
        });
        if (hasLetter) {
          tx.set(_db.doc(FirestorePaths.inviteLetter(code)), {
            'title': (firstLetterTitle ?? 'Open when you join').trim(),
            'body': body,
          });
        }
        tx.update(userRef, {
          'inviteCode': code,
          'inviteExpiresAt': Timestamp.fromDate(expiresAt),
          'inviteHasLetter': hasLetter,
        });
        return true;
      });
      if (!created) continue;
      if (previous != null) await _cancel(previous);
      return Invite(code: code, expiresAt: expiresAt);
    }
    throw const PairingException('Could not make a code. Try again.');
  }

  /// Deletes an earlier, unused code. Rules refuse if it was already used; that's fine.
  Future<void> _cancel(String code) async {
    try {
      await (_db.batch()
            ..delete(_db.doc(FirestorePaths.inviteLetter(code)))
            ..delete(_db.doc(FirestorePaths.invite(code))))
          .commit();
    } on FirebaseException {
      // Already used or already gone.
    }
  }

  /// Joins the inviter's space. Returns the id of their sealed message, if they left one.
  Future<String?> acceptInvite(String rawCode) async {
    final uid = _uid;
    final code = rawCode.trim().toUpperCase();
    if (code.length != _codeLength) throw const PairingException('Enter the 6-character code.');

    // Did these two people share a space that was unpaired in the last 30 days? Then it comes back, with
    // all their moments, letters and answers, instead of starting an empty one. Entering the code is the
    // consent. A failure here stops the pairing (and is shown as "try again"): quietly starting a new,
    // empty space would make the old one impossible to get back.
    final restoredCoupleId = await _reconnect(code);
    if (restoredCoupleId != null) return _finishReconnect(code, restoredCoupleId, uid);

    final inviteRef = _db.doc(FirestorePaths.invite(code));
    final meRef = _db.doc(FirestorePaths.user(uid));
    final coupleRef = _db.collection('couples').doc();
    late String inviter;
    late bool hasLetter;

    try {
      await _db.runTransaction((tx) async {
        final invite = await tx.get(inviteRef);
        final me = await tx.get(meRef);
        final data = invite.data();
        if (data == null) throw const PairingException("That code doesn't exist.");
        if (data['usedBy'] != null) throw const PairingException('That code was already used.');
        if ((data['expiresAt'] as Timestamp).toDate().isBefore(DateTime.now())) {
          throw const PairingException('That code has expired. Ask for a new one.');
        }
        inviter = data['inviterUid'] as String;
        hasLetter = data['hasLetter'] == true;
        if (inviter == uid) throw const PairingException("You can't pair with yourself 🙂");
        if (me.data()?['coupleId'] != null) throw const PairingException("You're already paired.");

        final paired = {
          'coupleId': coupleRef.id,
          'inviteCode': FieldValue.delete(),
          'inviteExpiresAt': FieldValue.delete(),
          'inviteHasLetter': FieldValue.delete(),
        };
        tx
          ..set(coupleRef, {
            'members': [inviter, uid],
            'status': 'active',
            'createdAt': FieldValue.serverTimestamp(),
            'inviteCode': code,
          })
          ..update(inviteRef, {'usedBy': uid, 'usedAt': FieldValue.serverTimestamp(), 'coupleId': coupleRef.id})
          ..update(_db.doc(FirestorePaths.user(inviter)), paired)
          ..update(meRef, paired);
      });
    } on FirebaseException catch (e) {
      // The rules refuse when the inviter has paired with someone else in the meantime.
      if (e.code == 'permission-denied') {
        throw const PairingException('This code can no longer be used. Ask your partner for a new one.');
      }
      rethrow;
    }

    _backend.notify(coupleRef.id, 'paired');
    return hasLetter ? _claimInviteLetter(code, coupleRef.id, inviter, uid) : null;
  }

  /// Asks the Worker to re-open the earlier couple of the code's owner and this user. Returns its id, or null
  /// if there is nothing to restore (the Worker checks everything: grace period, both members, both unpaired).
  Future<String?> _reconnect(String code) async {
    final res = await _backend.post('/couple/reconnect', {'code': code});
    return res['reconnected'] == true ? res['coupleId'] as String? : null;
  }

  /// The old couple is active again and both profiles point at it. Hand over the inviter's sealed message, if
  /// there is one, and tell the partner.
  Future<String?> _finishReconnect(String code, String coupleId, String uid) async {
    final invite = (await _db.doc(FirestorePaths.invite(code)).get()).data();
    _backend.notify(coupleId, 'paired');
    if (invite?['hasLetter'] != true) return null;
    return _claimInviteLetter(code, coupleId, invite!['inviterUid'] as String, uid);
  }

  /// Copies the inviter's sealed message into the new couple as an unopened letter to the joiner.
  /// Its id is the invite code, which is how the rules tie it back to the invite.
  Future<String?> _claimInviteLetter(String code, String coupleId, String inviter, String uid) async {
    final sealed = (await _db.doc(FirestorePaths.inviteLetter(code)).get()).data();
    if (sealed == null) return null;
    await (_db.batch()
          ..set(_db.doc('${FirestorePaths.letters(coupleId)}/$code'), {
            'authorId': inviter,
            'recipientId': uid,
            'title': sealed['title'] ?? 'Open when you join',
            'unlockType': 'mood',
            'unlockAt': null,
            'status': 'sealed',
            'fromInvite': true,
            'createdAt': FieldValue.serverTimestamp(),
          })
          ..set(_db.doc(FirestorePaths.letterContent(coupleId, code)), {
            'authorId': inviter,
            'body': sealed['body'],
          }))
        .commit();
    return code;
  }

  /// Ends the couple for both. Data is kept for 30 days, then the Worker's job deletes it. If the same two
  /// people connect again within those 30 days, [acceptInvite] brings the space back.
  Future<void> unpair() async {
    final uid = _uid;
    final coupleId = (await _db.doc(FirestorePaths.user(uid)).get()).data()?['coupleId'] as String?;
    if (coupleId == null) throw const PairingException("You're not paired.");
    final coupleRef = _db.doc(FirestorePaths.couple(coupleId));
    final members = List<String>.from((await coupleRef.get()).data()?['members'] as List? ?? const []);

    final batch = _db.batch()
      ..update(coupleRef, {
        'status': 'ended',
        'endedBy': uid,
        'endedAt': FieldValue.serverTimestamp(),
        'purgeAfter': Timestamp.fromDate(DateTime.now().add(_purgeAfter)),
      });
    for (final m in members) {
      batch.update(_db.doc(FirestorePaths.user(m)), {'coupleId': FieldValue.delete()});
    }
    await batch.commit();
  }
}
