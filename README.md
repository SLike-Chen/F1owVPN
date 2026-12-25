# F1ow

> **Independent Android client for FlowVPN** — modern Flutter UI inspired by FlClash, with independent protocol backends and honest connection state reporting.

[![Version](https://img.shields.io/badge/version-1.3.0-blue.svg)](https://github.com/SLike-Chen/F1owVPN/releases)
[![Platform](https://img.shields.io/badge/platform-Android%20(minSdk%2026)-green.svg)](#build--development)
[![Flutter](https://img.shields.io/badge/Flutter-3.38%2B-02569B.svg)](#build--development)
[![License](https://img.shields.io/badge/license-MIT%20(own%20code)-yellow.svg)](LICENSE)

[English](#english) · [简体中文](#简体中文)

---

## English

### Overview

**F1ow** (`com.f1ow.slike.app`) is an independent, open-source Android client for FlowVPN accounts. Its visual design takes inspiration from FlClash v0.9.3, while its entire networking and protocol layer is implemented independently — **no FlClash fork, no Mihomo / Clash Meta core**.

The current release is **v1.3.0 (`1.3.0+13`)**, targeting Android `minSdk 26` / `targetSdk 36`.

### Features

- **Multi-Protocol Backends** — Unified state machine managing TLS HTTPS, OpenVPN, TLS SMTP, SSH, IPSec (IKEv2 / strongSwan), and a native WireGuard integration (temporarily disabled in UI due to server-side rate limiting).
- **Honest Connection State & Resilience** — Real tunnel state only (40-second timeout with clear error messages), `bypassPackages` loop prevention for outer TLS/SSH tunnels, and automatic backoff reconnect (up to 3 retries) if Android LMKD kills the OpenVPN child process.
- **Native Account Unlock Flow** — Because FlowVPN's Android `login.php` endpoint currently returns an empty `200` body, F1ow includes a native Flutter captcha flow (no WebView) to fetch the account's VPN password once from the client area and persist it in secure storage. Includes DNS-poisoning fallback (`149.56.149.223` + SNI `www.flowvpn.com`) when needed.
- **Node Management** — Parses `getServers.php` (95+ nodes / 69+ regions in testing), supports search, favorites, drag-to-reorder, latency probing with configurable scope, sorting, and automatic focus/keyboard dismissal across tabs and bottom sheets.
- **Modern UI & Personalization** — 6 themes, dynamic colors, spring press feedback, morphing connect button, live speed chart, redacted log viewer, scrollable settings sheets, persistent default protocol selection, and a **native 1:1 avatar cropper** (drag, 1×–5× pinch-zoom, 90° rotation, immediately usable on open).
- **UI Moments Monochrome Design & Micro-Interactions** — High-contrast monochrome palette (`#0B0B0C`/`#111113`/`#161618` dark, `#FAFAFA`/`#FFFFFF`/`#F2F2F3` light), crisp `1px` hairline borders, and physics-driven micro-interactions inspired by [UI Moments](https://github.com/guanmo-ai/ui-moments) (MIT): **Breath Orb + Tide Ring** connect button, **Ink Switch** toggles, **Plan Picker** protocol/option cards, **Odometer** rolling speed digits, **Level Bars**, **Signal Return** probe loaders, **Inline Copy** buttons, **Hold to Confirm** logout, and optional **Swipe to Confirm** disconnect guard.
- **Per-App Split Tunneling** — Select installed apps to bypass the VPN tunnel directly (with search, selected-only filter, and system-app toggle); `com.f1ow.slike.app` is always bypassed to prevent routing loops.
- **Quick Settings Tile & Network Auto-Reconnect** — Native Android `TileService` for toggling F1ow from the notification shade (syncing live state and node name), plus debounced automatic reconnect when switching between Wi-Fi and cellular networks.
- **Privacy & Security** — Credentials and VPN passwords are stored via `flutter_secure_storage`; usernames and passwords are redacted before entering the log view.

### Protocol Matrix (v1.3.0)

| Protocol | Transport | Status | Notes |
|---|---|---|---|
| **TLS HTTPS** | TLS `443` + HTTP CONNECT → OpenVPN | ✅ Recommended default | Best compatibility and stability across restrictive networks |
| **OpenVPN** | Direct TCP `1194` (`openvpn_flutter` / `ics-openvpn`) | ✅ Available | Fast on open networks; TCP `1194` may be blocked on some ISPs |
| **TLS SMTP** | TLS `465` + pseudo-SMTP → OpenVPN | ✅ Available | Backup transport when TLS HTTPS is unavailable |
| **SSH** | `dartssh2` `direct-tcpip` → `127.0.0.1:1194` | ✅ Available | Useful in strictly filtered networks |
| **IPSec (IKEv2)** | Vendored `strongSwan 6.0.3` (`android/ikev2`) | ✅ Integrated | Handshake speed/reliability varies by node |
| **WireGuard** | Native `WireGuardController` bridge | ⏸ Disabled in UI | Official FlowVPN nodes are severely rate-limited; hidden from pickers in v1.0.0 |

### Build & Development

Prerequisites: Flutter stable `3.38+` (developed on `3.50.0` / Dart `3.14.0`), Android SDK (`minSdk 26`, `targetSdk 36`).

```bash
flutter pub get
flutter analyze
flutter test --concurrency=1
flutter run                                                # requires an Android device/emulator
flutter build apk --release --target-platform android-arm64
```

Optional Gradle release signing: create `android/key.properties` (git-ignored) with `storeFile`, `storePassword`, `keyAlias`, and `keyPassword`, or pass `F1OW_KEYSTORE_PATH`, `F1OW_KEYSTORE_PASSWORD`, `F1OW_KEY_ALIAS`, and `F1OW_KEY_PASSWORD` via environment variables. When omitted, builds fall back to debug signing so local and CI builds work out of the box.

Optional Gradle override for local test installs over a higher version code: set `F1OW_VERSION_CODE` in the environment.

GitHub Actions CI (`.github/workflows/ci.yml`) runs `flutter analyze` and `flutter test --concurrency=1` on pushes and pull requests to `main`.

### Verification Status

Latest verified release build (`v1.0.0`):
- `flutter analyze`: `No issues found!`
- `flutter test --concurrency=1`: `78` passed, `1` skipped (`test/live_login_test.dart`, skipped unless `FLOWVPN_TEST_EMAIL` / `FLOWVPN_TEST_PASSWORD` are provided).
- Release arm64 APK built successfully (`48.2 MB`).

### Repository Layout

- `lib/backends/` — Unified tunnel backend interface and protocol implementations
- `lib/models/` — Nodes, protocols, configs, connection state, logs
- `lib/providers/` — Riverpod state management (session, credentials, nodes, protocols, avatar)
- `lib/services/` — FlowVPN API/portal client, parsers, crypto, storage, probes, TLS/SSH tunnels
- `lib/views/` — Dashboard, nodes, configs, logs, settings, onboarding unlock sheet, avatar cropper
- `android/ikev2/` — Vendored strongSwan 6.0.3 native engine and JNI bridge
- `docs/` — [`architecture.md`](docs/architecture.md), [`DESIGN.md`](docs/DESIGN.md), [`protocol-notes.md`](docs/protocol-notes.md), [`implementation-status.md`](docs/implementation-status.md)

### Licensing

F1ow's own source code is licensed under the **MIT License** — see [`LICENSE`](LICENSE).  
Bundled third-party components (`openvpn_flutter` / `ics-openvpn`, `strongSwan 6.0.3`, `sshj`, `WireGuard`, etc.) remain under their respective licenses (including GPLv2 / GPL-3.0). See [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md) for full details and compliance notes.

> **Disclaimer**: F1ow is an independent community client and is not affiliated with or endorsed by FlowVPN or FlClash.

---

## 简体中文

### 项目简介

**F1ow**（包名 `com.f1ow.slike.app`）是 FlowVPN 的独立开源 Android 客户端重构项目。界面视觉参考 FlClash v0.9.3，**协议内核与传输层完全独立实现**，不 Fork FlClash，也不引入 Mihomo / Clash Meta。

当前正式版本：**v1.3.0（`1.3.0+13`）**，支持 Android `minSdk 26` / `targetSdk 36`，可与官方客户端及旧版包独立共存、互不覆盖。

### 核心功能

- **多协议统一调度**：支持 TLS HTTPS、OpenVPN、TLS SMTP、SSH、IPSec（IKEv2 / strongSwan），并已集成原生 WireGuard 桥接（因官方节点限速明显，v1.0.0 暂在 UI 中隐藏入口）。
- **真实状态与连接稳定性**：连接状态仅反映真实隧道状态，40 秒超时自动提示；外层 TLS/SSH 通道启用 `bypassPackages` 防路由环路；OpenVPN 子进程被系统回收时自动退避重连（最多 3 次）。
- **原生客户区解锁流程**：FlowVPN Android 端 `login.php` 当前返回 `200 + 空响应`，App 内置原生 Flutter 验证码界面（非 WebView），首次选图验证后自动获取连接密码并写入安全存储，后续启动免重复验证；支持 DNS 污染回退（`149.56.149.223` + SNI `www.flowvpn.com`）。
- **节点管理**：解析 `getServers.php`（实测 95+ 节点 / 69+ 地区），支持搜索、收藏、长按拖拽排序、延迟测速与范围设置、自动失焦收起输入法（修复切页/弹窗误弹键盘问题）。
- **现代化界面与个性化**：6 套主题、动态取色、弹簧按压动效、实时速率曲线、日志自动脱敏、可滑动底部设置弹窗、默认协议持久化，以及**原生 1:1 头像裁剪**（支持拖拽、双指 1×–5× 缩放、90° 旋转，进入页面即可直接点击完成）。
- **UI Moments 极简黑白单色与微交互**：全面采用高对比单色层级（深色 `#0B0B0C/#111113/#161618`、浅色 `#FAFAFA/#FFFFFF/#F2F2F3`）与 `1px` 发丝边框，致敬 [UI Moments](https://github.com/guanmo-ai/ui-moments)（MIT），落地 **Breath Orb + Tide Ring** 主连接按钮、**Ink Switch** 墨水扩散开关、**Plan Picker** 选中卡片、**Odometer** 滚动数字、**Level Bars** 动态信号条、**Signal Return** 测速动效、**Inline Copy** 内联复制、**Hold to Confirm** 长按退出与可选 **Swipe to Confirm** 滑动断开防误触。
- **分应用代理（应用绕过）**：支持按应用名称/包名搜索、筛选已选/系统应用，勾选应用直连不走 VPN（`com.f1ow.slike.app` 始终强制绕过以防环路）。
- **下拉通知栏快捷开关 & 切网自动重连**：内置 Android `TileService` 实时同步连接状态与节点名，支持一键唤起切换；Wi-Fi 与蜂窝网络切换时自动防抖重连。
- **隐私与安全**：账号及连接密码保存在 `flutter_secure_storage`；日志输出前自动对敏感信息脱敏。

### 协议支持矩阵（v1.3.0）

| 协议 | 传输方式 | 状态 | 说明 |
|---|---|---|---|
| **TLS HTTPS** | TLS `443` + HTTP CONNECT → OpenVPN | ✅ 推荐首选 | 兼容性与稳定性最佳，适合日常及受限网络 |
| **OpenVPN** | 直连 TCP `1194`（`openvpn_flutter` / `ics-openvpn`） | ✅ 可用 | 网络畅通时效率较高；部分网络可能封锁 `1194` |
| **TLS SMTP** | TLS `465` + 伪 SMTP → OpenVPN | ✅ 可用 | TLS HTTPS 不可用时的备用方案 |
| **SSH** | `dartssh2` `direct-tcpip` → `127.0.0.1:1194` | ✅ 可用 | 适用于限制较严格的网络环境 |
| **IPSec（IKEv2）** | 内置 `strongSwan 6.0.3`（`android/ikev2`） | ✅ 已接入 | 握手速度与稳定性受具体节点影响 |
| **WireGuard** | 原生 `WireGuardController` 桥接 | ⏸ 暂不开放 | 官方节点吞吐限速明显，v1.0.0 暂不开放选择 |

### 构建与验证

环境要求：Flutter stable `3.38+`（本项目基于 `3.50.0` / Dart `3.14.0`），Android SDK（`minSdk 26`、`targetSdk 36`）。

```bash
flutter pub get
flutter analyze
flutter test --concurrency=1
flutter run                                                # 需连接 Android 设备或模拟器
flutter build apk --release --target-platform android-arm64
```

**v1.0.0 最新验证结果**：
- `flutter analyze`：`No issues found!`
- `flutter test --concurrency=1`：`78` 项通过，`1` 项跳过（`test/live_login_test.dart`，未配置 `FLOWVPN_TEST_EMAIL` / `FLOWVPN_TEST_PASSWORD` 时按设计跳过）。
- Release arm64 APK 构建成功（`48.2 MB`）。

### 许可证

本项目自身源码采用 **MIT 许可证**，详见 [`LICENSE`](LICENSE)。  
集成的第三方组件（`openvpn_flutter` / `ics-openvpn`、`strongSwan 6.0.3`、`sshj`、`WireGuard` 等）各自保留其原有许可证（包含 GPLv2 / GPL-3.0），分发与合规说明详见 [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md)。

> **免责声明**：F1ow 为独立开发的第三方客户端，与 FlowVPN 及 FlClash 官方无从属或背书关系。
