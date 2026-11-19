# THIRD_PARTY_NOTICES

本项目（FlowVPN 独立客户端，`com.yg.flowvpn.app`）自身代码为独立实现。下列第三方组件按其各自许可证分发，使用/集成时须履行相应义务。

## 参考（非代码依赖）

- **FlClash v0.9.3** — GPL-3.0。本项目**仅参考其视觉与交互**，未复制其 Dart 源码，未 Fork，未引入其私有实现或 prue_ui 插件源码。若未来复制其任何源码，须整体遵循 GPL-3.0。

## Flutter / Dart 依赖

| 包 | 版本 | 许可证 |
|---|---|---|
| flutter_riverpod | 3.5.0 | MIT |
| dynamic_color | 2.1.0 | BSD-3-Clause |
| yaml | 3.1.4 | MIT |
| file_picker | 13.4.0 | MIT |
| flutter_secure_storage | 11.2.0 | BSD-3-Clause |
| flutter_foreground_task | 11.0.3 | MIT |
| dartssh2 | 4.1.0 | MIT |
| socks5_proxy | 2.1.2 | MIT |

## Android 原生依赖（计划/待接入）

| 组件 | 版本 | 许可证 | 义务 |
|---|---|---|---|
| OpenVPN 3 / ics-openvpn（openvpn_flutter 封装） | ics-openvpn 2.6.x / openvpn_flutter 2.0.0 | **GPLv2**（ics-openvpn） | 分发须提供对应源码/书面要约；关于页声明 |
| strongSwan（IKEv2/IPSec） | 系统/AAR | **GPLv2**（strongSwan） | 同上 |
| WireGuard Android Tunnel | `com.wireguard.android:tunnel:1.0.20260102` | MIT / Apache-2.0 | 保留版权与许可声明 |
| sshj | 0.40.0 | Apache-2.0 | 保留 NOTICE |
| hev-socks5-tunnel | — | MIT | 保留声明 |

> 注意：不能因为第三方库“作为依赖引入”就认为无许可证义务。对 AAR、SO、原生库、Flutter 插件需分别核查许可证。ics-openvpn / strongSwan 的 GPLv2 义务在分发 APK 时尤其需要履行。

（本文件为阶段性清单，随原生依赖实际接入持续更新。）
