import 'package:flutter_test/flutter_test.dart';
import 'package:flowvpn/backends/protocol_backends.dart';
import 'package:flowvpn/models/connection_state.dart';
import 'package:flowvpn/services/config_parsers.dart';

const _ovpn = '''
client
dev tun
remote dc1.hk.flow.host 1194 tcp-client
<ca>
CA
</ca>
''';

void main() {
  test('OpenVPNBackend without node or config reports an explicit error', () async {
    final b = OpenVPNBackend((l, s, m) {});
    await b.connect();
    expect(b.snapshot.status, ConnectionStatus.error);
    expect(b.snapshot.message, contains('未选择节点'));
    await b.dispose();
  });

  test('OpenVPNBackend without credentials asks the user to log in again', () async {
    final b = OpenVPNBackend((l, s, m) {}, host: 'dc1.hk.flow.host');
    await b.connect();
    expect(b.snapshot.status, ConnectionStatus.error);
    expect(b.snapshot.message, contains('重新登录'));
    await b.dispose();
  });

  test('OpenVPN parser keeps the raw profile for real connections', () {
    final cfg = ConfigParsers.parseOpenVpn(_ovpn).value!;
    expect(cfg.raw, _ovpn);
    expect(cfg.primaryRemote?.host, 'dc1.hk.flow.host');
  });
}
