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

  /// Short user-facing summary shown in dashboard and protocol picker.
  String get shortSummary => switch (this) {
    tlsHttps => '稳定性与兼容性最佳，建议作为日常首选',
    openvpn => '网络畅通时传输速度较快',
    tlsSmtp => 'TLS HTTPS 无法连接时的备用方案',
    ssh => '适用于限制较严格的网络环境',
    ikev2 => '部分节点握手较慢，日常建议首选 TLS HTTPS',
    wireguard => '官方节点限速明显，当前版本暂不开放',
  };

  /// Plain-language description for ordinary users (settings page).
  String get plainIntro => switch (this) {
    tlsHttps => '将连接封装为常见网页流量，兼容性与稳定性最佳，适合绝大多数网络环境，建议作为日常首选。',
    openvpn => '经典通用协议，传输效率较高；但在部分校园网、企业网或受限网络中可能无法连接，网络畅通时速度表现更佳。',
    tlsSmtp => '采用邮件加密通道样式传输。当 TLS HTTPS 无法连接时，可切换为此协议作为备用方案。',
    ssh => '通过加密远程通道转发数据，适用于限制较为严格的网络环境，连接速度通常略慢于常规协议。',
    ikev2 => '系统原生支持的轻量协议，兼顾续航与网络切换稳定性；受部分节点响应影响可能握手较慢，连不上时建议更换节点或改用 TLS HTTPS。',
    wireguard => '新一代轻量协议；实测官方节点连接虽快但吞吐受限明显，当前版本暂不开放，日常建议使用 TLS HTTPS 或 OpenVPN。',
  };

  /// Short recommendation tag shown next to the protocol, or null.
  String? get recommendation => switch (this) {
    tlsHttps => '推荐首选',
    openvpn => '速度优先',
    tlsSmtp => '备用协议',
    ssh => '受限备用',
    _ => null,
  };
}
