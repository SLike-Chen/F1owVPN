import '../widgets/app_icons.dart';

/// The six protocol entry points managed by the app.
///
/// [verified] reflects whether this build has a *verified real tunnel* for the
/// protocol. Per the protocol investigation (docs/protocol-notes.md), none of
/// the transports have been verified end-to-end on a real device yet, so all
/// default to false and the UI must show 「未验证」 honestly.
enum ProtocolType {
  wireguard('WireGuard', '独立 WireGuard 内核', AppIconName.wireguard, false),
  openvpn(
    'OpenVPN',
    'TCP 1194 · Fort-Funston 证书 + 账号',
    AppIconName.openvpn,
    false,
  ),
  ikev2('IPSec', 'IKEv2 · strongSwan · 用户名密码', AppIconName.ipsec, false),
  tlsHttps(
    'TLS HTTPS',
    'TLS 443 · HTTP CONNECT 隧道',
    AppIconName.tlsHttps,
    false,
  ),
  tlsSmtp('TLS SMTP', 'TLS 465 · 伪 SMTP 隧道', AppIconName.tlsSmtp, false),
  ssh('SSH', 'sshj · direct-tcpip 端口转发', AppIconName.ssh, false);

  final String label;
  final String subtitle;
  final AppIconName icon;
  final bool verified;

  const ProtocolType(this.label, this.subtitle, this.icon, this.verified);

  String get id => name;
}
