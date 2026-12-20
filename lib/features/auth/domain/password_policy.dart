/// Shortest password a new account may have. Existing accounts may have shorter ones, so sign-in never checks this.
const minNewPasswordLength = 10;

/// The words most guessed passwords are built from, alone or with digits and symbols around them.
const _commonWords = {
  'password',
  'passw',
  'iloveyou',
  'qwerty',
  'qwertyuiop',
  'asdfghjkl',
  'letmein',
  'welcome',
  'admin',
  'abc',
  'abcdefghij',
  'twogether',
  'together',
};

/// What is wrong with [password] for a new account, in words for the person choosing it, or null if it is fine.
/// UX only: Firebase's own password policy (console setting) is what a modified client can't skip.
String? newPasswordProblem(String password, {String email = ''}) {
  if (password.isEmpty) return 'Choose a password';
  // Not worded like the hint under the field, or a refused password looks as if nothing happened.
  if (password.length < minNewPasswordLength) {
    return 'Too short: ${password.length} of at least $minNewPasswordLength characters';
  }
  final lower = password.toLowerCase();
  if (lower.split('').toSet().length < 5) return 'Too easy to guess. Use more different characters';
  if (!RegExp(r'\p{L}', unicode: true).hasMatch(lower)) return 'Add some letters';
  final core = lower.replaceAll(RegExp(r'^[\d\W_]+|[\d\W_]+$'), '');
  if (_commonWords.contains(core)) return 'Too easy to guess. Try a few unrelated words';
  final mailbox = email.trim().toLowerCase().split('@').first;
  if (mailbox.length >= 4 && lower.contains(mailbox)) return "Don't use your email address in it";
  return null;
}
