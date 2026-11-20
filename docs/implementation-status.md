# 实现状态 · docs/implementation-status.md

> 诚实原则：仅当有真实代码/真实测试证据时才标「已实现」；原生数据面未接入的一律「待接入」，UI 标「未验证」，绝不伪造连通。

## 协议实现矩阵

| 协议 | 参数解析/构建 | 传输/适配 | 原生内核 + TUN | 真实连通 |
|---|---|---|---|---|
| WireGuard | ✅ .conf 解析 + toConf/toUapi | ✅ MethodChannel 桥（Kotlin 诚实桩） | ⛔ 待接入（GoBackend） | 未验证 |
| OpenVPN | ✅ .ovpn 解析 + 官方模板构建 | ✅ `openvpn_flutter` 2.0.0（ics-openvpn） | ✅ Android VpnService + tun0，App 自身流量 `bypassPackages` 防环路 | ✅ 端口 1194 在部分网络被封锁；可达节点实测连通 |
| IKEv2 / IPSec | ✅ ss.php profile 解析（type/remote.id/eap_id） | ✅ 内置 strongSwan 6.0.3（`android/ikev2`）+ 自建 JNI 通道 | ✅ `CharonVpnService` + VpnStateService + 流量统计 | ⚠️ 协商可到 IKE_AUTH，但服务端 **不带证书**（`remote.cert` 未下发），charon 报 `no trusted RSA public key found for 'flow.host'` → 需服务端补发证书或 CA |
| TLS HTTPS | – | ✅ 外层 TLS443 + HTTP CONNECT（SNI 可配） | ✅ 内层 OpenVPN + TUN | ✅ 香港 2 实测连通，出口 `CF-RAY: ...-HKG` |
| TLS SMTP | – | ✅ 外层 TLS465 + 伪 SMTP（SNI 可配） | ✅ 内层 OpenVPN + TUN | ✅ 日本 91 实测连通，出口 `CF-RAY: ...-NRT` |
| SSH | – | ✅ dartssh2 direct-tcpip → 127.0.0.1:1194 | ✅ 内层 OpenVPN + TUN | ✅ 日本 91 实测连通，出口 `CF-RAY: ...-NRT` |

## 1.0 / 0.3 连接问题根因（已修复）

| 现象 | 根因 | 处理 |
|---|---|---|
| 显示「已连接」但打不开网页 | 外层 TLS/SSH socket 属于 App 自己，OpenVPN 建立默认路由后把它也卷进隧道，形成环路 | OpenVPN 连接时传 `bypassPackages: [com.f1ow.slike.app]` |
| 只有日本 91「能连」 | 用户网络封锁 TCP 1194，其他节点 OpenVPN 直连握手不成功；官方因此另开 TLS/SSH 外层 | 默认协议改为 TLS HTTPS（443），连接前按协议端口探活并自动换节点 |
| 选完协议点「连接」没反应 | 上一协议失败后 backend 停留在 error，协议切换未清理旧引擎 | 切换协议时 `handleProtocolChanged()` 释放旧 backend 并回到 idle |
| 测速后要一个个翻 | 缺少排序 | 节点页测速后按延迟排序 |

## 账号与凭据链路

| 环节 | 实现 | 状态 |
|---|---|---|
| 节点列表 | `GET/POST /vpn/android/getServers.php`，RSA(ue/ue2) + `anydomain=true` | ✅ 实测 95 个节点 |
| App 登录 | `/vpn/android/login.php`（官方同款参数） | ⛔ 服务端返回 200 空 body（官方客户端同样失败） |
| VPN 连接密码 | App 内嵌客户区：`/vpn/client/index.php` + 10 图动物验证码 → 解析 `#pwdtext` | ✅ 实测一次验证后成功连接 |
| 客户区 DNS | 系统 DNS 被污染时回退固定 IP `149.56.149.223` + SNI `www.flowvpn.com` | ✅ 本机污染环境下可用 |
| 凭据存储 | `flutter_secure_storage`（账号、密码、VPN 密码、节点选择） | ✅ |

## 稳定性 / 体验

- 连接超时：40 秒无进展 → 「该节点无响应，请更换节点后重试」，不会无限转圈。
- 进程被杀：OpenVPN 子进程被 LMKD 杀死（exit 137）时自动重连，最多 3 次退避重试。
- 节点选择持久化：重启 App 后恢复上次节点。
- 仪表盘：选中节点即预览该节点出口 IP、地区、网络类型与 TCP 质量；无需先连接。
- 最近活动：记录连接时间、节点、时长与实际上下行流量，保存在本机安全存储。
- 首次验证：原生 Flutter 验证码网格（5×2、动物中英对照、加载骨架动画、成功弹性动画），不打开 WebView。

## 模块清单

- UI：`views/{dashboard,nodes,configs,logs,settings}`、`widgets/*`、`navigation/root_scaffold`。
- 状态：`providers/app_providers.dart`（connection/logs/theme/protocol/nodes/configs）。
- 服务：`services/{flow_api, flow_server_parser, flow_portal, vpn_crypto, config_parsers, wireguard_codec, wireguard_native, ikev2_profile_parser, ikev2_native, tls_tunnel, ssh_tunnel, ovpn_builder, network_probe, storage_service}`。
- Backend：`backends/{tunnel_backend, protocol_backends}`（6 实现 + 统一状态机；OpenVPN 为真实引擎）。
- 界面：`views/onboarding/vpn_unlock_sheet.dart`（首次连接密码验证）。
- 模型：`models/{protocol_type, node, connection_state, log_entry, tunnel_config, ikev2_profile, app_config}`。
- 原生：`android/.../MainActivity.kt`（WireGuard / IKEv2 MethodChannel 诚实桩）。

## 测试矩阵（flutter test 全部通过）

- 配置解析：WireGuard / OpenVPN 正常与错误分支、IPv6 endpoint。
- 编解码：WireGuard toConf round-trip、toUapi 字段。
- IKEv2：ss.php 解析、charon settings、toSystemProfileMap。
- OVPN 构建：官方样式模板。
- 传输：TLS HTTPS(HTTP CONNECT) / TLS SMTP 真实 TLS 回环握手 + 字节转发。
- Backend：TLS/SSH/IKEv2/WireGuard 状态机（含原生桥 mock）。
- 数据流：configsProvider → Backend（端到端）。
- 安全存储：mock 通道读写凭据/偏好。
- UI：RootScaffold 渲染 + 四页签切换 + 「实现阶段」可见。

## 未完成 / 依赖环境

- WireGuard / IKEv2 的原生内核 + TUN 数据面仍未接入（当前为诚实桩）。
- 未在真机（非模拟器）上验收长稳、切换网络、弱网重连。
- 部分节点 TCP 1194 不可达，需要用户换节点；后续可加入节点可用性探测/自动择优。
- `login.php` 若官方恢复返回 `pe`，App 会自动保存并跳过首次验证（代码已兼容）。
