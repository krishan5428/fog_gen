/// Password length rules matching Securico Connect.
///
/// New passwords (Sign Up, Forgot Password reset, Change Password) must be
/// 6–15 characters. Login only checks minimum length (6 chars) so passwords
/// created before this rule can still sign in.
const int kPasswordMinLength = 6;
const int kPasswordMaxLength = 15;

const String kPasswordHint = '$kPasswordMinLength–$kPasswordMaxLength characters';

/// Null when [value] (trimmed, as it is sent) is a valid new password, else
/// the message to show.
String? newPasswordError(String? value, {String label = 'Password'}) {
  final v = (value ?? '').trim();
  if (v.isEmpty) return '$label is required';
  if (v.length < kPasswordMinLength || v.length > kPasswordMaxLength) {
    return '$label must be $kPasswordMinLength–$kPasswordMaxLength characters';
  }
  return null;
}

/// Login password check (allows > 15 chars for legacy passwords).
String? loginPasswordError(String? value, {String label = 'Password'}) {
  final v = (value ?? '').trim();
  if (v.isEmpty) return '$label is required';
  if (v.length < kPasswordMinLength) {
    return '$label must be at least $kPasswordMinLength characters';
  }
  return null;
}
