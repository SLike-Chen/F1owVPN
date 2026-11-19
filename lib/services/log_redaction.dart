final RegExp _email = RegExp(r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}');

/// `username 'Auth' someone` — the OpenVPN management log echoes the account.
final RegExp _managementUsername =
    RegExp(r"(username\s+'[^']*'\s+)([^\s']+)", caseSensitive: false);

/// `password=...`, `pwd: ...`, `private-key = ...`.
final RegExp _secretValue = RegExp(
  r'\b(password|passwd|pwd|private-key)\b(\s*[:=]\s*)(\S+)',
  caseSensitive: false,
);

/// Removes credentials before a tunnel log reaches the UI. Logs are useful for
/// diagnosing a failed handshake; they must never carry the account away.
String redactLogMessage(String message) {
  var result = message.replaceAllMapped(
    _managementUsername,
    (match) => "${match.group(1)}***",
  );
  result = result.replaceAllMapped(
    _secretValue,
    (match) => "${match.group(1)}${match.group(2)}***",
  );
  return result.replaceAll(_email, '***@***');
}
