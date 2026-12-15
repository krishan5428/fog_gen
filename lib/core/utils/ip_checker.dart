import 'package:flutter/services.dart';

/// Restricts IP address input to valid IPv4 characters (digits and up to 3
/// non-consecutive dots, max 3 digits per octet).
class IpInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;

    if (!RegExp(r'^[0-9.]*$').hasMatch(text)) {
      return oldValue;
    }

    if (text.contains('..')) {
      return oldValue;
    }

    if ('.'.allMatches(text).length > 3) {
      return oldValue;
    }

    final parts = text.split('.');
    for (final part in parts) {
      if (part.length > 3) {
        return oldValue;
      }
    }

    return newValue;
  }
}

final RegExp _ipv4Regex = RegExp(
  r'^((25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9]?[0-9])\.){3}(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9]?[0-9])$',
);

bool isValidIpv4(String ip) => _ipv4Regex.hasMatch(ip.trim());

bool isValidPort(String port) {
  final p = int.tryParse(port.trim());
  return p != null && p >= 1 && p <= 65535;
}
