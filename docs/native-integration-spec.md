# 原生层对接规格 · docs/native-integration-spec.md

> 给「有 Android 构建环境 + 真机」的后续开发者：把本项目 Dart 侧的占位 MethodChannel（`com.f1ow.slike.app/{wireguard,ikev2,openvpn}`）替换为真实原生实现所需的全部参数与注意点。全部取自官方 APK 静态分析（见 `protocol-notes.md`）。

## 1. MethodChannel 契约

| 通道 | 方法 | 入参 | 期望返回 |
|---|---|---|---|
| `com.f1ow.slike.app/wireguard` | `isSupported` | – | bool（GoBackend/VpnService 可用） |
| | `up` | `{name, config}`（config=`WireGuardCodec.toUapi`） | 'ok' / 'error:…' |
| | `down` | – | void |
| | `status` | – | string |
| `com.f1ow.slike.app/ikev2` | `isSupported` | – | bool（API≥30 且系统 Ikev2 可用） |
| | `start` | `Map`(from `Ikev2Profile.toSystemProfileMap`)：server/identity/username/password/dnsServers | 'ok' / 'error:…' |
| | `stop` | – | void |
| `com.f1ow.slike.app/openvpn` | `isSupported` | – | bool |
| | `start` | `{name, config}`（完整 .ovpn 文本） | 'ok' / 'error:…' |
| | `stop` | – | void |

## 2. WireGuard
- 依赖：`com.wireguard.android:tunnel:1.0.20260102`（repo1.maven.org）。
- 实现：自定义 `VpnService` + `GoBackend`，`tunnel.Config.parse` 接受 `.conf`（base64 私钥）或 UAPI。`up` 时 `GoBackend.setState(Tunnel.State.UP)` 并 `VpnService.Builder` 建 TUN；DNS/AllowedIPs 用解析结果。
- 注意：私钥仅从 `flutter_secure_storage` 取，不得写日志。

## 3. IKEv2 / IPSec
- API 30+：`android.net.vpn.Ikev2VpnProfile.Builder(serverAddr, identity)` + `setAuthUsernamePassword(user, pass)` + `setDnsServers([...])`；`Ikev2VpnProfile` 交给 `android.net.VpnService`（`VpnManager`/`startProvisionedVpnProfile`）。
- `identity` = APK 逻辑中的 server_identity = 网关 host（`protocol-notes.md §4.2`）。**不要**把 `bewhereprojects` 当作 IKEv2 PSK。
- 具体 IKE/ESP 提案、远端 ID、证书来自服务端 `ss.php` profile（`Ikev2ProfileParser`）；把 `ikeProposal/espProposal` 映射到 strongSwan 或系统支持的能力（系统 API 不支持自定义提案时以协商默认）。
- API 26–29：系统无 `Ikev2VpnProfile`；需内置 strongSwan（GPLv2）或标注设备不支持。

## 4. OpenVPN
- 依赖：`openvpn_flutter: 2.0.0`（封装 ics-openvpn 2.6.x，GPLv2）或直接 ics-openvpn。
- 配置：`OvpnBuilder.build(...)` 生成与官方一致的 .ovpn；**官方内置 Fort-Funston 客户端 cert/key/CA 是共享凭据**（从 APK 提取），本项目需以「用户导入/安全存储」方式提供，不写死源码。
- 传输：官方为 `tcp-client` 1194；本项目 TLS HTTPS/TLS SMTP/SSH 模式下，OpenVPN 侧 `remote 127.0.0.1:<本地隧道端口> tcp-client`。

## 5. TLS HTTPS / TLS SMTP（已在 Dart 实现，原生可按需下沉）
- Dart 已实现 `TlsTunnelProxy`（`lib/services/tls_tunnel.dart`），回环测试通过：
  - TLS HTTPS：外层 `SecureSocket`→`host:443`，发送 `CONNECT 127.0.0.1:1194 HTTP/1.1`，校验 `200`；
  - TLS SMTP：外层 `SecureSocket`→`host:465`，`220/250/354` 伪 SMTP 握手。
- 若要下沉原生（供 OpenVPN TCP 直接使用），用 Android `SSLSocket` + `X509TrustManager`；**官方用 TrustAll（不安全）**，本项目建议严格校验/固定指纹。SNI 需显式设置（`SSLParameters.setServerNames`，官方 SNI 缺省 `www.domain.com`）。

## 6. SSH
- Dart 已实现 `SshTunnelProxy`（dartssh2）：登录 `host:2222`（密码=账号），`forwardLocal('127.0.0.1', 1194)` 即 `direct-tcpip` 到服务器 `127.0.0.1:1194`。
- 官方用 `PromiscuousVerifier`（不校验 host key）。本项目应做 TOFU 指纹固定。

## 7. TUN / 全局接管
- WireGuard/OpenVPN 各自持有 `VpnService`+TUN；IKEv2 由系统 VpnService。
- SSH/TLS 模式：本地隧道代理 + OpenVPN 内核的 VpnService 负责 TUN；或改造为 tun2socks（`hev-socks5-tunnel`，MIT）经 SOCKS5 出口。
- 避免双 VpnService 抢占、TUN 重复创建、fd 泄漏；切换节点先释放旧连接。

## 8. 前台服务与权限
- `flutter_foreground_task: 11.0.3` 负责通知栏（节点/协议/速率/状态/断开）。
- targetSdk 36：需声明前台服务类型、`POST_NOTIFICATIONS`、`FOREGROUND_SERVICE_SPECIAL_USE` 等（已在 `AndroidManifest.xml` 加基础权限）。

## 9. 验收（必须真机）
- 逐协议：connect 成功 → 实际访问互联网 → DNS/IPv4/IPv6 → 真实速率 → 断网重连 → 切换节点 → 后台保活。
- 未能实测的一律标「未验证」，禁止伪造连通（本项目当前全部协议均「未验证」）。
