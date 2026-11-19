# FlowVPN 独立客户端 — 交接给 Codex 的完整进度说明

> 生成时间：2026-11-19。本文件汇总「已完成 / 如何构建 / 未完成 / 坑点」，供 Codex 继续。
> 工程根：`D:\DSH_Workspace\FlowVPN\flowvpn`（Flutter）；分析产物：`D:\DSH_Workspace\FlowVPN\analysis`；源码包：`D:\DSH_Workspace\FlowVPN\FlowVPN-source.zip`。

---

## 0. TL;DR

- 已完成：官方 APK 协议**静态调查**；Flutter 工程 + FlClash v0.9.3 风格 UI；六协议 Backend/解析/传输骨架；`flutter analyze` 无问题；`flutter test` **40/40** 通过；**Android APK 已真实构建成功**（debug 168MB；release arm64 **18.6MB**），并**安装到雷电模拟器运行、UI 截图验证通过**。
- 未完成（Codex 继续）：**六种协议的真实 VPN 连通**——原生内核（WireGuard GoBackend / OpenVPN ics-openvpn / IKEv2 系统 Profile）+ TUN/VpnService 数据面尚未接入；协议在 UI 中均如实标「未验证」，**未伪造连通**。

---

## 1. 交付物与路径

| 内容 | 路径 |
|---|---|
| Flutter 工程 | `D:\DSH_Workspace\FlowVPN\flowvpn` |
| 源码包（不含构建产物） | `D:\DSH_Workspace\FlowVPN\FlowVPN-source.zip` |
| Release arm64 APK（18.6MB） | `C:\Users\SLike\Desktop\FlowVPN-arm64-v1.0.0.apk` 及 `D:\DSH_Workspace\FlowVPN\FlowVPN-arm64-v1.0.0.apk` |
| 其它 release APK | `flowvpn\build\app\outputs\flutter-apk\{app-arm64-v8a,app-armeabi-v7a,app-x86_64}-release.apk`（16.6/19.8MB 等）；`app-debug.apk` 168MB |
| 实机截图 | `flowvpn\docs\screenshot_android.png`、`android_nodes.png`、`android_configs.png`、`android_logs.png`、`android_settings.png`、`screenshot_android_release.png` |
| Web 构建截图 | `flowvpn\docs\screenshot_web.png` |
| 协议调查 | `flowvpn\docs\protocol-notes.md`（核心） |
| 其它文档 | `docs/architecture.md` `docs/implementation-status.md` `docs/native-integration-spec.md` `docs/ui-comparison.md` `docs/testing-report.md` `docs/HANDOFF.md` `README.md` `THIRD_PARTY_NOTICES.md` `LICENSE` |

---

## 2. 环境与版本（本机已就绪）

- Flutter **3.50.0 stable**（Dart 3.14.0），路径 `D:\Programs\flutter`。
- JDK 17（`C:\Program Files\Java\jdk-17`）。
- Android SDK：`C:\Android\sdk`；已装 **platform android-34、android-36**；**build-tools 34.0.0、36.0.0**；**platform-tools**。
- 已额外安装（jni/path_provider 等原生构建需要）：
  - **NDK 28.2.13676358 (r28c)** → `C:\Android\sdk\ndk\28.2.13676358`（含 package.xml/source.properties）
  - **CMake 3.22.1** → `C:\Android\sdk\cmake\3.22.1`（含 package.xml/source.properties）
- 模拟器：**雷电模拟器14** `E:\leidian\LDPlayer14`（x86_64），已启动，adb 设备 `127.0.0.1:5555` / `emulator-5554`。用 `E:\leidian\LDPlayer14\adb.exe`。
- 用户级环境变量已设：`FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn`、`PUB_HOSTED_URL=https://pub.flutter-io.cn`。

---

## 3. 如何构建（本机可直接跑）

```powershell
cd D:\DSH_Workspace\FlowVPN\flowvpn
$env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'
$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'
D:\Programs\flutter\bin\flutter.bat build apk --debug
# 或 release 分 ABI（产出 arm64 约 18.6MB）
D:\Programs\flutter\bin\flutter.bat build apk --release --split-per-abi
```
- 产物：`flowvpn\build\app\outputs\flutter-apk\`。
- 安装到雷电并启动：
  ```powershell
  $adb='E:\leidian\LDPlayer14\adb.exe'
  & $adb -s 127.0.0.1:5555 install -r -t flowvpn\build\app\outputs\flutter-apk\app-x86_64-release.apk
  & $adb -s 127.0.0.1:5555 shell am start -n com.f1pw.slike.app/com.f1pw.slike.app.MainActivity
  ```
  （雷电是 x86_64，装 `app-x86_64-release.apk`；真机装 `app-arm64-v8a-release.apk`。）

### 3.1 已做的「构建打通」改动（重要，换机器需重做）
这些坑是这台机器/网络特有的，**代码本身没问题**；换到正常网络（能访问 dl.google.com / repo.maven.apache.org / plugins.gradle.org）时可回退为默认配置。
1. 依赖仓库走国内镜像（仓库文件内已改）：
   - `android/settings.gradle.kts`、`android/build.gradle.kts`：仓库改为 **华为 `https://repo.huaweicloud.com/repository/maven/` + 阿里云 `https://maven.aliyun.com/repository/public`**（pluginManagement 里再加 `gradlePluginPortal()`）。
   - **Flutter SDK 内** `D:\Programs\flutter\packages\flutter_tools\gradle\`：
     - `resolve_dependencies.gradle.kts`：把 `google()/mavenCentral()` 改成华为/阿里云镜像（**这是最初 dl.google/repo.maven 超时的根因**）；`storageUrl` 默认改为 `https://storage.flutter-io.cn`。
     - `settings.gradle.kts`：pluginManagement/dependencyResolution 也加华为/阿里云 + gradlePluginPortal。
     - `aar_init_script.gradle`：storageUrl 默认改为 `https://storage.flutter-io.cn`。
2. `android/gradle.properties`：`android.newDsl=false`、`android.builtInKotlin=true`、`android.builder.sdkDownload=false`、`kotlin.incremental=false`。
3. `android/app/build.gradle.kts`：`applicationId="com.f1pw.slike.app"`、`compileSdk=36`、`minSdk=26`、`targetSdk=36`；**删除了 `ndkVersion` 行**；`plugins` 为 `com.android.application` + `dev.flutter.flutter-gradle-plugin`（不显式加 kotlin 插件，靠 builtInKotlin；`kotlin { compilerOptions { jvmTarget = JVM_17 } }` 保留）。
4. pub 缓存插件补丁（临时修复，建议 Codex 用「升级/替换插件版本」或 `dependency_overrides` 方式固化，避免依赖缓存）：
   - `flutter_foreground_task-11.0.3/android/build.gradle`：`compileSdk 35`→`36`
   - `jni-1.0.3`、`jni-1.1.2`、`jni_flutter-*`：`compileSdk 35`→`36`
5. 若换机且网络正常：最省事是把上面 1~4 回退为官方默认（`google()/mavenCentral()/gradlePluginPortal()`、`ndkVersion=flutter.ndkVersion`、恢复 `flutter_foreground_task`/`jni` 为官方版本），并安装对应 NDK/CMake。或直接装 `platforms;android-35` 以避免插件 compileSdk 冲突。

---

## 4. 代码结构与已实现内容

分层：`lib/views|widgets|navigation`（UI）→ `lib/providers`（Riverpod 状态）→ `lib/services`（解析/传输/存储）→ `lib/backends`（协议内核抽象）→ `android/`（Kotlin 原生桥，当前为诚实桩）。

- **UI（已实现，实机验证）**：四页签（仪表盘/节点/配置/日志）+ 设置页；仪表盘大圆连接按钮（呼吸动效）、上传/下载/时长、当前节点卡、「实现阶段（诚实标注）」；节点按国家分组/搜索/真实 TCP 测速；配置导入；日志；6 套预设主题 + Material You 动态取色；账号安全存储；隧道参数（TLS host/SNI、SSH 端口/目标端口）。
- **模型**：`protocol_type` `node` `connection_state` `log_entry` `tunnel_config` `ikev2_profile` `app_config`。
- **Backends**（`lib/backends/`）：`TunnelBackend`/`BaseBackend`/`TunnelStats`；`WireGuardBackend` `OpenVPNBackend` `Ikev2Backend` `TlsHttpsBackend` `TlsSmtpBackend` `SshSocksTunBackend` + `createBackend()`。统一状态机（disconnected/connecting/connected/disconnecting/reconnecting/error/unverified）。
- **Services**：
  - `config_parsers.dart`：WireGuard `.conf`、OpenVPN `.ovpn` 解析（含错误校验）。
  - `wireguard_codec.dart`：`.conf` ↔ UAPI。
  - `wireguard_native.dart` / `ikev2_native.dart` / `openvpn_native.dart`：MethodChannel 桥（`com.f1pw.slike.app/{wireguard,ikev2,openvpn}`；Kotlin 侧为诚实桩 `isSupported=false`/`unimplemented`）。
  - `ikev2_profile_parser.dart`：解析 `ss.php` profile + charon 设置/系统 Profile 映射。
  - `ovpn_builder.dart`：生成官方样式 `.ovpn`。
  - `tls_tunnel.dart`：**真实**外层 TLS 隧道（HTTP CONNECT 模式 / 伪 SMTP 模式，含真实字节计数）。
  - `ssh_tunnel.dart`：dartssh2 `direct-tcpip` 隧道。
  - `network_probe.dart`（真实延迟）、`speed_meter.dart`（真实速率换算）、`storage_service.dart`（flutter_secure_storage）。
- **Kotlin**：`android/app/src/main/kotlin/com/yg/flowvpn/MainActivity.kt` 注册三个 MethodChannel 诚实桩（待替换为原生实现）。

---

## 5. 协议调查结论（详见 docs/protocol-notes.md）

- 官方 App `uk.co.bewhere.flow.android.ipsec` v2.31.208 = **strongSwan(IKEv2) + ics-openvpn(OpenVPN3) + sshj** 二次封装。
- 官方 5 入口：`IPSec / OpenVPN / TLS HTTPS / TLS SMTP / SSH`；**无 WireGuard**（本项目新增第 6 种）。
- OpenVPN：`tcp-client` 直连 `<host>:1194`，内置 Fort-Funston 客户端证书/私钥/CA + `auth-user-pass`（账号）。
- TLS HTTPS：外层 TLS `host:443` + `CONNECT 127.0.0.1:1194 HTTP/1.1`。TLS SMTP：外层 TLS `host:465` + 伪 SMTP（220/EHLO/250/DATA/354）。（**不是 25**）
- SSH：sshj 登录 `host:2222`，`direct-tcpip` 到 `127.0.0.1:1194`。
- IPSec：strongSwan `ikev2-eap`（EAP 用户名密码）；具体 proposal/远端 ID/证书由服务端 `ss.php` JSON 下发。
- 接口：登录 `POST https://01fibre.com/vpn/android/login.php?LoginDataSource&email=...&v=...`（form username/password）；节点 `https://<API_HOST>/vpn/android/getServers.php`（`anydomain=true&ue=RSA(username)&ue2=RSA(username+"flowflowflowyourboat")&local=...`，返回 JSON `{"s":"name,host,country,lat,lon"}`；失败切换 hosts：ssl3cdn.com / configuredevice.com / 01fibre.com 等）；IPSec profile `https://configuredevice.com/ss.php?name=&host=&username=`。
- 澄清：**`bewhereprojects` 不在 APK 中**（属 L2TP/IPSec PSK）；**无 `flow.host` 字面量**，`server_identity` = 网关地址。

---

## 6. 测试与验证记录（本机已跑）

- `flutter analyze` → No issues found。
- `flutter test` → **40/40 通过**，覆盖：WireGuard/OpenVPN 解析、WireGuard codec、IKEv2 profile、OVPN builder、**TLS 隧道真实回环（HTTP CONNECT + SMTP 握手 + 字节转发/计数）**、各 Backend 状态机、配置→Backend 数据流、安全存储、UI 冒烟、SpeedMeter。
- `flutter build web --release` 成功（UI 视觉截图）。
- `flutter build apk --debug` 成功（168MB）；`--release --split-per-abi` 成功（arm64 18.6MB）。
- 安装到雷电 `127.0.0.1:5555`，`am start` 启动，四页签与设置截图均正常；`dumpsys` 显示 versionName=1.0.0、minSdk26、targetSdk36。

---

## 7. 未完成 / Codex 需要继续做的（核心）

1. **接入原生内核 + TUN/VpnService（真正连通）**：
   - WireGuard：`com.wireguard.android:tunnel:1.0.20260102` + `GoBackend` + 自定义 `VpnService`；`WireGuardCodec.toUapi()` 已产出配置。
   - OpenVPN：`openvpn_flutter:2.0.0`（ics-openvpn 2.6.x，注意 GPLv2）。`OvpnBuilder` 可生成配置；**Fort-Funston 客户端证书/私钥/CA 需从安全存储/导入提供**（官方硬编码在 APK，本项目避免写死）。
   - IKEv2：Android 30+ 用系统 `Ikev2VpnProfile`（`Ikev2Profile.toSystemProfileMap` 已产出参数）；26–29 标注不支持。**不要把 `bewhereprojects` 当 IKEv2 PSK**。
   - TLS HTTPS / TLS SMTP：`TlsTunnelProxy` 已在 Dart 实现并通过回环测试；如需给 OpenVPN 原生 TCP 用，需做成原生传输适配（参考官方 `TlsTunnelProxy`：TLS + HTTP CONNECT / 伪 SMTP；官方用 TrustAll，应改严格校验）。
   - SSH：`SshTunnelProxy`（dartssh2）已实现；做 TUN 时用 tun2socks（`hev-socks5-tunnel`）。
2. **把 Kotlin 诚实桩（`MainActivity.kt` 三个通道）替换为真实实现**，并在方法通道里返回真实状态；`ConnectionController` 已把 host/账号/配置传入 `createBackend`。
3. **真实登录/节点/ss.php 拉取**：用账号调用 `login.php`、`getServers.php`、`ss.php`，把返回填入节点列表与 IKEv2 profile（`flowUsername/flowPassword` 走安全存储；`MainActivity.encryptByPublic` 的 RSA 公钥算法已在 protocol-notes 记录）。
4. **真机/模拟器连通验收**：在雷电上逐协议 `connect → 实际访问互联网 → DNS/IPv4/IPv6 → 速率`；未实测一律标「未验证」。
5. **Release 正式签名**：当前 release 用 debug 签名（仅测试）。生产需配 `signingConfigs`。
6. **体积/兼容**：arm64 18.6MB 已达标；如加原生库会变大，注意 ABI 拆分与 GPL 合规（见 THIRD_PARTY_NOTICES）。

---

## 8. 已知坑（务必看）

- **构建对本机有多处依赖**：Flutter SDK 内脚本被改、pub 缓存插件被改、SDK 装了 NDK/CMake、设了 `FLUTTER_STORAGE_BASE_URL`。换机器/重装 SDK 后需按 §3.1 重做，否则会重新出现 dl.google/repo.maven 超时、NDK/CMake 缺失、Kotlin 增量缓存报错、插件 compileSdk 35 报错等。
- 该网络**无法访问 dl.google.com / repo.maven.apache.org / plugins.gradle.org**（`adb` 之外）；所以必须镜像或离线。雷电自带的 FlowVPN 也不能让构建进程访问 Google。
- 雷电是 **x86_64**：装 `app-x86_64-release.apk`；arm64 给真机。
- 模拟器上 **IKEv2 系统 VPN（charon）可能受限**，需实测标注。
- `android.builtInKotlin=true` + 未显式加 kotlin 插件是本机能编译的关键组合，改动需谨慎。
- `flutter_secure_storage` 在桌面/测试环境调用会 MissingPlugin，已在连接逻辑 try/catch 兜底。

---

## 9. 关键文件索引

- 入口：`lib/main.dart`、`lib/app.dart`、`lib/navigation/root_scaffold.dart`
- 状态：`lib/providers/app_providers.dart`
- Backend：`lib/backends/tunnel_backend.dart`、`lib/backends/protocol_backends.dart`
- 服务：`lib/services/`（见 §4）
- 原生：`android/app/src/main/kotlin/com/yg/flowvpn/MainActivity.kt`
- 协议文档：`docs/protocol-notes.md`；原生对接规格：`docs/native-integration-spec.md`
- 测试：`test/`（config_parser_test / wireguard_test / ikev2_test / openvpn_test / tls_tunnel_test / tls_backend_test / config_store_test / storage_service_test / speed_meter_test / ui_smoke_test）

> 诚实原则：当前没有任何协议被标记为「已连接/已验证」；TLS HTTPS/TLS SMTP 的**外层传输**已真实回环验证，但完整 VPN 数据面未接入。请继续保持「未验证」标注，不要伪造连通。
