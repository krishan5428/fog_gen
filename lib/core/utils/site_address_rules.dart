/// Hardware panels store NAME AND ADDRESS with at most 39 characters.
/// Matching Securico Connect's `site_address_rules.dart`.
const int kSiteAddressMaxLength = 39;

/// Null when [value] is a valid Site Address, else the validation error.
String? siteAddressError(String? value, {bool required = true}) {
  final v = (value ?? '').trim();
  if (v.isEmpty) return required ? 'Site Address is required' : null;
  if (v.length > kSiteAddressMaxLength) {
    return 'Site Address must be at most $kSiteAddressMaxLength characters';
  }
  return null;
}
