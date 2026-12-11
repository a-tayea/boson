/// UI rule for registration and the new-password screen.
///
/// Login only checks that a password was entered. Supabase enforces the
/// same minimum. There is no character-class rule.
const authPasswordMinimumLength = 8;

final _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

/// Whether [value] is an email address the auth forms will submit.
///
/// Surrounding whitespace is ignored. The check is the shape used by the
/// screens, not a full RFC parser.
bool isAcceptableAuthEmail(String value) {
  return _email.hasMatch(value.trim());
}

/// Why a login password cannot be submitted.
enum AuthPasswordIssue { empty, tooShort }

/// Login accepts any non-empty password. Length is not checked here.
AuthPasswordIssue? loginPasswordIssue(String value) {
  if (value.isEmpty) {
    return AuthPasswordIssue.empty;
  }
  return null;
}

/// Registration and new-password require [authPasswordMinimumLength].
AuthPasswordIssue? newPasswordIssue(String value) {
  if (value.length < authPasswordMinimumLength) {
    return AuthPasswordIssue.tooShort;
  }
  return null;
}

/// Confirm matches when it is non-empty and equal to [password].
bool authPasswordsMatch({required String password, required String confirm}) {
  return confirm.isNotEmpty && confirm == password;
}
