/// Shared checks for account and vendor fields typed into forms (Sign Up,
/// Login, Forgot Password, Add Vendor, My Profile). Each returns null when the
/// value is fine, else the message to show. Values are judged trimmed, as they
/// are sent — matching Securico Connect's validation rules.
library;

const int kNameMinLength = 2;
const int kNameMaxLength = 50;
const int kVendorNameMaxLength = 20;

/// `email` is varchar(100) in the backend user table.
const int kEmailMaxLength = 100;

final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$');

/// Indian mobile: 10 digits starting 6–9. Used for numbers entered for a NEW
/// record (Sign Up, Add Vendor, Update Mobile); Login and Forgot Password look
/// up existing accounts and keep the 10-digit check.
final RegExp _mobileRegex = RegExp(r'^[6-9]\d{9}$');
final RegExp _tenDigitsRegex = RegExp(r'^\d{10}$');

String? requiredError(String? value, String label) =>
    (value ?? '').trim().isEmpty ? '$label is required' : null;

String? nameError(
  String? value, {
  String label = 'Name',
  int maxLength = kNameMaxLength,
}) {
  final v = (value ?? '').trim();
  if (v.isEmpty) return '$label is required';
  if (v.length < kNameMinLength) {
    return '$label must be at least $kNameMinLength characters';
  }
  if (v.length > maxLength) {
    return '$label must be at most $maxLength characters';
  }
  return null;
}

String? mobileError(String? value, {String label = 'Mobile number'}) {
  final v = (value ?? '').trim();
  if (v.isEmpty) return '$label is required';
  if (!_tenDigitsRegex.hasMatch(v)) {
    return 'Enter a valid 10-digit mobile number';
  }
  if (!_mobileRegex.hasMatch(v)) {
    return 'Mobile number must start with 6, 7, 8 or 9';
  }
  return null;
}

/// Mobile check for existing-account lookups (Login / Forgot Password) where
/// legacy accounts may not start with 6–9.
String? loginMobileError(String? value, {String label = 'Mobile number'}) {
  final v = (value ?? '').trim();
  if (v.isEmpty) return '$label is required';
  if (!_tenDigitsRegex.hasMatch(v)) {
    return 'Enter a valid 10-digit mobile number';
  }
  return null;
}

String? emailError(String? value, {String label = 'Email'}) {
  final v = (value ?? '').trim();
  if (v.isEmpty) return '$label is required';
  if (v.length > kEmailMaxLength) {
    return '$label must be at most $kEmailMaxLength characters';
  }
  if (!_emailRegex.hasMatch(v)) return 'Enter a valid email address';
  return null;
}

/// Checks whether [value] is a valid 10-digit mobile number or a valid email.
String? emailOrMobileError(String? value) {
  final v = (value ?? '').trim();
  if (v.isEmpty) return 'Enter a valid 10-digit mobile or email';
  if (v.contains('@')) {
    return emailError(v) == null ? null : 'Enter a valid 10-digit mobile or email';
  }
  return _tenDigitsRegex.hasMatch(v)
      ? null
      : 'Enter a valid 10-digit mobile or email';
}

String? vendorStepError(String label, String value) {
  switch (label) {
    case 'Vendor Name':
      return nameError(value, label: label, maxLength: kVendorNameMaxLength);
    case 'Vendor Mobile Number':
      return mobileError(value, label: label);
    case 'Vendor E-Mail Id':
      return emailError(value, label: label);
    case 'Vendor Address':
      return requiredError(value, label);
  }
  return null;
}
