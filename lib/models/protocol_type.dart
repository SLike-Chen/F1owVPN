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

  /// Plain-language description for ordinary users (settings page).
  String get plainIntro => switch (this) {
    tlsHttps => '伪装成普通网页流量，绝大多数网络都能连上，连接最稳。不知道选哪个就选它。',
    openvpn => '最常见、速度快。但部分公司、校园或运营商网络会拦截它；网络畅通时用它速度最好。',
    tlsSmtp => '伪装成邮件流量。当“TLS HTTPS”连不上时，可以换它试试。',
    ssh => '借用加密远程通道转发，适合网络限制很严的环境，速度会稍慢一些。',
    ikev2 => '手机系统自带的协议，省电、切换 Wi-Fi/流量时很稳。目前服务器还没提供所需证书，暂时连不上。',
    wireguard => '新一代轻量协议，速度很快。App 里还没有接入，暂不能使用。',
  };

  /// Short recommendation tag shown next to the protocol, or null.
  String? get recommendation => switch (this) {
    tlsHttps => '首选 · 最稳',
    openvpn => '速度最快',
    tlsSmtp => '备选',
    ssh => '备选',
    _ => null,
  };
}
