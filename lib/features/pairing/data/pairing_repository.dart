import 'package:cloud_functions/cloud_functions.dart';

class Invite {
  const Invite({required this.code, required this.expiresAt});

  final String code;
  final DateTime expiresAt;

  /// TODO: replace with your own domain and configure Android App Links / iOS Universal Links.
  String get link => 'https://couple.app/invite/$code';
}

/// Pairing goes through Cloud Functions so invite codes can't be guessed, reused or forged.
class PairingRepository {
  PairingRepository(this._functions);

  final FirebaseFunctions _functions;

  /// [firstLetterTitle]/[firstLetterBody]: an optional sealed letter waiting for the partner
  /// when they join ("Alex wrote you a sealed letter 💌").
  Future<Invite> createInvite({String? firstLetterTitle, String? firstLetterBody}) async {
    final res = await _functions.httpsCallable('createInvite').call<Map<String, dynamic>>({
      if (firstLetterBody != null && firstLetterBody.trim().isNotEmpty)
        'firstLetter': {'title': firstLetterTitle ?? 'Open when you join', 'body': firstLetterBody},
    });
    return Invite(
      code: res.data['code'] as String,
      expiresAt: DateTime.fromMillisecondsSinceEpoch(res.data['expiresAt'] as int),
    );
  }

  Future<void> acceptInvite(String code) =>
      _functions.httpsCallable('acceptInvite').call({'code': code.trim().toUpperCase()});

  Future<void> unpair() => _functions.httpsCallable('unpair').call();
}
