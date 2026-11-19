# 实现状态 · docs/implementation-status.md

> 诚实原则：仅当有真实代码/真实测试证据时才标「已实现」；原生数据面未接入的一律「待接入」，UI 标「未验证」，绝不伪造连通。

## 协议实现矩阵

| 协议 | 参数解析/构建 | 传输/适配 | 原生内核 + TUN | 真实连通 |
|---|---|---|---|---|
| WireGuard | ✅ .conf 解析 + toConf/toUapi | ✅ MethodChannel 桥（Kotlin 诚实桩） | ⛔ 待接入（GoBackend） | 未验证 |
| OpenVPN | ✅ .ovpn 解析 + 模板构建 | —（需原生 OpenVPN） | ⛔ 待接入（ics-openvpn/OpenVPN3） | 未验证 |
| IKEv2 / IPSec | ✅ ss.php profile 解析 + charon/系统 Profile 映射 | ✅ MethodChannel 桥（Kotlin 诚实桩） | ⛔ 待接入（系统 Ikev2VpnProfile / strongSwan） | 未验证 |
| TLS HTTPS | – | ✅ 外层 TLS443 + HTTP CONNECT（回环测试通过） | ⛔ 待接入（OpenVPN + TUN） | 未验证 |
| TLS SMTP | – | ✅ 外层 TLS465 + 伪 SMTP（回环测试通过） | ⛔ 待接入（OpenVPN + TUN） | 未验证 |
| SSH | – | ✅ dartssh2 direct-tcpip → 127.0.0.1:1194 | ⛔ 待接入（TUN） | 未验证 |

## 模块清单

- UI：`views/{dashboard,nodes,configs,logs,settings}`、`widgets/*`、`navigation/root_scaffold`。
- 状态：`providers/app_providers.dart`（connection/logs/theme/protocol/nodes/configs）。
- 服务：`services/{config_parsers, wireguard_codec, wireguard_native, ikev2_profile_parser, ikev2_native, tls_tunnel, ssh_tunnel, ovpn_builder, network_probe, storage_service}`。
- Backend：`backends/{tunnel_backend, protocol_backends}`（6 实现 + 统一状态机）。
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

- 原生 WireGuard/OpenVPN/IKEv2 内核 + TUN 数据面（需真实 Android 构建 + 真机）。
- APK 构建：本沙箱对 Gradle/Maven 依赖下载限速（~7KB/s）导致 `flutter build apk` 无法完成；属环境限制。Dart 侧 `flutter analyze` 无问题、`flutter test` 全绿。
- 真机验收（安装/启动/横竖屏/性能/连通）——未进行。
