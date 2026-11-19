import 'package:f1ow/services/log_redaction.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('redacts emails echoed by OpenVPN management', () {
    expect(
      redactLogMessage("MANAGEMENT: CMD 'username 'Auth' someone@example.com'"),
      "MANAGEMENT: CMD 'username 'Auth' ***'",
    );
  });

  test('redacts password assignments without touching explanatory text', () {
    expect(
      redactLogMessage('password = test-secret'),
      'password = ***',
    );
    expect(
      redactLogMessage('password: abc123'),
      'password: ***',
    );
    expect(
      redactLogMessage('password will be verified at connect time'),
      'password will be verified at connect time',
    );
  });
}
