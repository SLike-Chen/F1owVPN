# 交付与交接说明 · HANDOFF

> 本文件总结 FlowVPN 独立客户端重构项目的**已完成项（含证据）**与**受环境阻塞的剩余项**及**在有构建环境/真机时的继续步骤**。

## 一、结论概览

- ✅ 阶段一（官方 APK 协议静态调查）**已完成**：`docs/protocol-notes.md`（逐项标注 已确认/部分确认/未验证/不支持）。
- ✅ Flutter 工程骨架 + FlClash v0.9.3 风格 UI **已完成并通过 Web Release 构建 + 真实截图验证**（`docs/screenshot_web.png`）。
- ✅ 六协议 Backend 与解析/适配/传输**大部分完成**：WireGuard/OpenVPN/IKEv2 解析与原生通道桥、TLS HTTPS/TLS SMTP 真实隧道（回环测试+字节计数+真实速率）、SSH 隧道（dartssh2 direct-tcpip）、配置导入数据流、安全存储。
- ✅ 质量：`flutter analyze` 无问题；`flutter test` **40/40 通过**；`flutter build web --release` 成功。
- ⛔ 环境阻塞（本沙箱无法完成）：**Android APK 构建**、**原生内核+TUN 数据面**、**真机连通验收**。

## 二、环境阻塞的具体证据

- `adb devices`：为空（无连接设备）；存在 AVD `today_test`（可启动，但安装 APK 仍需先构建）。
- Android 构建依赖下载：JVM 直连测速显示 **mavenCentral 6MB/s、aliyun google 6.5MB/s（缓存命中）、Huawei 4–5MB/s（缓存命中）** 都很快；但 **Gradle 对“镜像未缓存的冷门 artifact”的下载会在 `SocketInputStream.read` 长时间挂起**（jstack 证实 DownloadAction 线程卡读；`~/.gradle` 缓存 60s 零增长），`dl.google.com` 大文件在 JVM 中也读取超时。已尝试 dl.google / services.gradle / downloads.gradle / Tencent / Aliyun / Huawei 多镜像 + IPv4 + 超时参数，均无法在合理时间完成。

## 三、在有「正常网络构建机 + 真机」时的继续步骤

1. 构建环境：Flutter 3.50+ / Dart 3.14+ / JDK17 / Android SDK（android-36, build-tools 36）。
2. 构建：
   ```bash
   cd flowvpn
   flutter pub get
   flutter build apk --release --split-per-abi   # 产物: build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
   ```
   - 若依赖下载慢：将 `android/settings.gradle.kts` 与 `android/build.gradle.kts` 的仓库改为可达的 Google/Central 镜像（当前已配置 Huawei 单镜像，可按网络调整）。
3. 原生实现：按 `docs/native-integration-spec.md` 把 `MainActivity.kt` 的三个诚实桩通道（`com.f1pw.slike.app/{wireguard,ikev2,openvpn}`）替换为真实实现（WireGuard GoBackend / 系统 Ikev2VpnProfile / ics-openvpn），并实现 TUN/前台服务。
4. 真机验收：按 `docs/native-integration-spec.md §9` 与 `implementation-status.md` 逐协议验证；**未实测一律标「未验证」，禁止伪造连通**。
5. 许可合规：见 `THIRD_PARTY_NOTICES.md`（ics-openvpn/strongSwan 的 GPLv2 义务在分发 APK 时需履行）。

## 四、交付物清单

- 源码：`FlowVPN-source.zip`（不含构建产物；含 lib/android/test/docs/assets/pubspec）。
- 文档：
  - `docs/protocol-notes.md`（阶段一调查，核心）
  - `docs/architecture.md`、`docs/implementation-status.md`
  - `docs/native-integration-spec.md`（原生对接规格）
  - `docs/ui-comparison.md`（含真实截图 `docs/screenshot_web.png`）
  - `docs/testing-report.md`（逐轮验证记录）
  - `README.md`、`THIRD_PARTY_NOTICES.md`、`LICENSE`
- 分析中间产物：`../analysis/`（jadx 反编译、DEX 字符串、Manifest、`rsa_pub.der` 等）。

## 五、诚实声明

本项目中**没有任何协议被标记为“已连接/已验证”**；TLS HTTPS/TLS SMTP 的“外层传输”经真实回环测试，但完整 VPN 数据面未接入。所有协议状态均如实标注「未验证」。
