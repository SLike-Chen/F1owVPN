import 'package:material_ui/material_ui.dart';

/// The six protocol entry points managed by the app.
///
/// [verified] reflects whether this build has a *verified real tunnel* for the
/// protocol. Per the protocol investigation (docs/protocol-notes.md), none of
/// the transports have been verified end-to-end on a real device yet, so all
/// default to false and the UI must show 「未验证」 honestly.
enum ProtocolType {
  wireguard('WireGuard', '独立 WireGuard 内核', Icons.shield_moon_outlined, false),
  openvpn(
    'OpenVPN',
    'TCP 1194 · Fort-Funston 证书 + 账号',
    Icons.vpn_lock_outlined,
    false,
  ),
  ikev2('IPSec', 'IKEv2 · strongSwan · 用户名密码', Icons.lock_outline, false),
  tlsHttps(
    'TLS HTTPS',
    'TLS 443 · HTTP CONNECT 隧道',
    Icons.http_outlined,
    false,
  ),
  tlsSmtp('TLS SMTP', 'TLS 465 · 伪 SMTP 隧道', Icons.mail_outline, false),
  ssh('SSH', 'sshj · direct-tcpip 端口转发', Icons.terminal_outlined, false);

  final String label;
  final String subtitle;
  final IconData icon;
  final bool verified;

  const ProtocolType(this.label, this.subtitle, this.icon, this.verified);

  String get id => name;
}
