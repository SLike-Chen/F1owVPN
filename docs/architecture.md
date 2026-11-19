# 架构文档 · docs/architecture.md

F1ow（FlowVPN 独立客户端，`com.f1pw.slike.app`）采用 Flutter + Riverpod 分层架构，协议内核与 UI 完全解耦。视觉参考 FlClash v0.9.3，代码独立实现，不引入 Mihomo / Clash Meta。

## 1. 分层

```
UI 层 (lib/views, lib/widgets, lib/navigation)
   ↕ Riverpod providers (lib/providers)
状态管理层 (Notifier / NotifierProvider)
   ↕
业务服务层 (lib/services: storage, network probe)
   ↕
协议 Backend 层 (lib/backends: TunnelBackend + 6 实现)
   ↕
Android 原生适配层 (android/ : VpnService / Ikev2VpnProfile / WireGuard GoBackend / OpenVPN / tun2socks)
   ↕
安全存储层 (flutter_secure_storage)
```

- **UI 不直接触碰任何原生协议库**：所有状态经 `TunnelBackend` → Riverpod → UI。
- **统一生命周期**：`TunnelBackend` 定义 `connect() / disconnect() / status(snapshot) / testLatency() / dispose()`，6 种协议统一状态：`disconnected / connecting / connected / disconnecting / reconnecting / error / unverified`。

## 2. 目录结构（当前）

```
flowvpn/
├── android/                     # 原生工程（applicationId com.f1pw.slike.app, minSdk26, targetSdk36）
├── lib/
│   ├── main.dart                # ProviderScope + FlowVpnApp
│   ├── app.dart                 # MaterialApp + DynamicColorBuilder + 主题
│   ├── core/theme/app_theme.dart# 6 套预设 + Material You
│   ├── models/                  # protocol_type / node / log_entry / connection_state
│   ├── providers/app_providers.dart # logs / theme / tab / protocol / nodes / connection
│   ├── services/                # storage_service(安全存储) / network_probe(真实测速)
│   ├── backends/
│   │   ├── tunnel_backend.dart  # 统一接口 + BaseBackend 状态机 + 真实 TCP 测速
│   │   └── protocol_backends.dart # 6 个具体 Backend + 工厂
│   ├── views/                   # dashboard / nodes / configs / logs / settings
│   ├── widgets/                 # connect_button / speed_indicator / current_node_card / delay_indicator
│   └── navigation/root_scaffold.dart # 四页签底部导航
├── docs/                        # protocol-notes / architecture / ui-comparison / testing-report
├── pubspec.yaml
├── THIRD_PARTY_NOTICES.md
└── README.md
```

## 3. 状态管理（Riverpod 3.5）

- `connectionProvider`：`ConnectionController extends Notifier<ConnectionSnapshot>`，持有当前 `TunnelBackend`，订阅其 `changes` 流并映射到 UI 状态；`toggle()/connect()/disconnect()`。
- `logProvider`：环形日志（上限 800 条），敏感信息不落日志。
- `nodesProvider`：节点列表 + `probeAll()` 真实 TCP 测速（host:443，1.8s 超时，无响应 = `--`）。
- `protocolProvider` / `selectedNodeProvider` / `themeModeProvider` / `themePresetIndexProvider` / `dynamicColorEnabledProvider` / `tabIndexProvider`。

## 4. 六种协议 Backend 设计

| Backend | 传输本质（据 protocol-notes.md） | 原生对接 |
|---|---|---|
| `WireGuardBackend` | WireGuard 独立内核 | `com.wireguard.android:tunnel` + GoBackend（待接入） |
| `OpenVPNBackend` | OpenVPN TCP 1194 + Fort-Funston 证书 + auth-user-pass | openvpn_flutter / ics-openvpn（待接入） |
| `Ikev2Backend` | strongSwan IKEv2 + EAP | 系统 `Ikev2VpnProfile`(API30+)（待接入） |
| `TlsHttpsBackend` | 外层 TLS 443 + HTTP CONNECT + OpenVPN TCP | 原生/PCH 隧道代理 + OpenVPN（待接入） |
| `TlsSmtpBackend` | 外层 TLS 465 + 伪 SMTP + OpenVPN TCP | 同上（待接入） |
| `SshSocksTunBackend` | sshj/dartssh2 登录 + direct-tcpip 127.0.0.1:1194 + TUN | dartssh2 + tun2socks（待接入） |

> 当前里程碑：Backend 类、状态机、事件流、真实测速已实现；原生隧道交接**尚未接入**，故 `connect()` 一律进入 `unverified` 并给出明确原因，**绝不伪造“已连接”**（遵循提示词第十章）。

## 5. Android VPN Service / TUN 管理（规划）

- WireGuard / OpenVPN 各自持有自己的 `VpnService` 与 TUN（不要强行统一到单一 TUN）。
- IKEv2 使用系统 `Ikev2VpnProfile`（API 30+）；API 26–29 明确标注“系统不支持”。
- TLS HTTPS / TLS SMTP / SSH：本地 `127.0.0.1` 隧道代理 + OpenVPN；由 OpenVPN 的 `VpnService` 负责 TUN。
- 前台服务：`flutter_foreground_task` 负责通知栏展示与快捷断开；实际隧道生命周期由原生 `VpnService` 负责，避免仅靠 Flutter 插件。
- 资源释放：断开必须释放 TUN、关闭隧道代理、停止前台服务；切换节点先释旧连接。

## 6. 安全存储

- `flutter_secure_storage`（Android EncryptedSharedPreferences）保存账号/密码（后续 WireGuard 私钥等）。
- 源码零硬编码；日志脱敏；提供“清除凭据”。

## 7. 许可证隔离

- 不复制 FlClash Dart 源码，不 Fork，不引入 Mihomo/Clash Meta。
- 第三方依赖（ics-openvpn/OpenVPN3、strongSwan、sshj、WireGuard）分别核对其许可证，登记在 `THIRD_PARTY_NOTICES.md` 与关于页。
