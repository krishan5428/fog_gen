/// True when the server's reply means the typed code can't be used any more
/// and the user must ask for a new one (expired, or too many wrong tries).
/// The OTP dialogs then empty the code field.
bool otpNeedsNewCode(String serverMessage) => RegExp(
  r'expired|request a new one|too many wrong codes',
  caseSensitive: false,
).hasMatch(serverMessage);
