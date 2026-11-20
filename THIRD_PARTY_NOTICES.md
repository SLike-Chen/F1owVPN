# THIRD_PARTY_NOTICES

本项目（F1ow，FlowVPN 独立客户端，`com.f1ow.slike.app`）自身代码为独立实现。下列第三方组件按其各自许可证分发，使用/集成时须履行相应义务。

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

## Android 原生依赖

| 组件 | 版本 | 许可证 | 义务 |
|---|---|---|---|
| openvpn_flutter | 2.0.0 | **GPL-3.0** | 分发须提供对应源码/书面要约；关于页声明 |
| ics-openvpn（随 openvpn_flutter 引入） | 2.7.x | **GPL-2.0** | 同上；分发 APK 时须一并履行 GPL 义务 |
| strongSwan（IKEv2/IPSec，`android/ikev2` 内置源码 + `libcharon.so`/`libstrongswan.so`/`libandroidbridge.so`） | 6.0.3 | **GPLv2** | 同上；`android/ikev2/LICENSE` 保留原始许可证全文 |
| com.orban.ikev2_vpn 桥接（`android/app/src/main/kotlin/com/orban/ikev2_vpn`） | — | **LGPL-2.1+** | 保留版权头与许可证声明 |
| WireGuard Android Tunnel | `com.wireguard.android:tunnel:1.0.20260102` | MIT / Apache-2.0 | 保留版权与许可声明 |
| sshj | 0.40.0 | Apache-2.0 | 保留 NOTICE |
| hev-socks5-tunnel | — | MIT | 保留声明 |

> 注意：不能因为第三方库“作为依赖引入”就认为无许可证义务。OpenVPN 引擎（openvpn_flutter + ics-openvpn）与 strongSwan 均为 GPL，**公开分发 APK 时必须同时提供对应源码或书面要约**（本仓库即为对应源码，strongSwan 源码在 `android/ikev2/`，预编译 `.so` 在 `android/ikev2/src/main/libs/`）。若只在本机自用，则不分发、不触发对外提供义务。

## 协议素材

- `assets/ovpn/fort_funston_{ca,cert,key}.pem` 与官方 FlowVPN Android APK 内置的 OpenVPN 客户端证书一致，仅用于登录本账号的 FlowVPN 服务；不属于开源许可素材，请勿单独分发。

（本文件为阶段性清单，随原生依赖实际接入持续更新。）
