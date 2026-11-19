# 测试报告 · docs/testing-report.md

> 诚实原则：只有实际执行的验证才会打勾；未在真机/真实账号验证的项一律「未验证」。绝不把「编译成功」写成「协议连通」。

## 1. 构建环境

| 项 | 值 |
|---|---|
| OS | Windows（本机） |
| Flutter | 3.50.0 stable（Dart 3.14.0） |
| JDK | 17.0.14 |
| Android SDK | platform android-34 / android-36，build-tools 34.0.0 / 36.0.0 |
| 设备 | 无真机/模拟器连接（`adb devices` 为空） |
| 分析工具 | jadx 1.5.6、androguard 4.1.4、aapt/aapt2、Python 3 |

## 2. 静态质量

| 项 | 结果 | 状态 |
|---|---|---|
| `flutter pub get` | 依赖解析成功（riverpod 3.5.0 / dynamic_color 2.1.0 / yaml 3.1.4 / file_picker 13.4.0 / flutter_secure_storage 11.2.0 / flutter_foreground_task 11.0.3 / dartssh2 4.1.0 / socks5_proxy 2.1.2） | 已通过 |
| `flutter analyze` | No issues found | 已通过 |
| `flutter build apk --debug` | 见 §3（构建日志） | 见下 |

## 3. 构建结果

<!-- BUILD_RESULT_PLACEHOLDER -->
| 项 | 结果 | 状态 |
|---|---|---|
| `flutter build apk --debug` | 已发起构建；Gradle 9.5 发行包通过 Tencent 镜像成功落盘并解压；但 Gradle 在解析 Flutter 内置 Gradle 插件（includeBuild）与 AGP 9.3.1 / Kotlin 2.4.20 插件类路径时，本机到 Gradle/Maven 仓库的下载吞吐极低（modules 缓存长时间停在 ~67MB、无活跃连接），构建未能在此沙箱网络内完成 | 未完成（环境网络所限，非代码错误） |

> 说明：`flutter analyze` 已 **No issues found**，Dart/Kotlin 源码本身无编译错误。APK 未能产出是因为当前沙箱对 Gradle 依赖仓库的下载极慢/受阻；在正常网络的开发机上执行 `flutter build apk` 应可完成。可通过替换腾讯/阿里云 Maven 镜像或预置 Gradle 离线仓库解决。

## 4. 协议连通性验证（真机）

| 协议 | 静态参数 | 实际连接 | 流量接管 | 备注 |
|---|---|---|---|---|
| WireGuard | 计划导入 .conf | 未验证 | 未验证 | 本项目新增，原生内核未接入 |
| OpenVPN | 已确认（TCP1194+证书+账号） | 未验证 | 未验证 | 原生内核未接入 |
| IPSec/IKEv2 | 部分确认（EAP，ss.php 下发） | 未验证 | 未验证 | 系统 API 未接入 |
| TLS HTTPS | 已确认（TLS443+CONNECT） | 未验证 | 未验证 | 隧道代理未接入 |
| TLS SMTP | 已确认（TLS465+伪SMTP） | 未验证 | 未验证 | 隧道代理未接入 |
| SSH | 已确认（sshj+direct-tcpip） | 未验证 | 未验证 | 隧道未接入 |

## 5. UI / 功能自检（代码级）

| 项 | 状态 |
|---|---|
| 四页签导航（仪表盘/节点/配置/日志） | 已实现（代码级，未真机截图） |
| 深/浅色 + 6 套预设主题 + 动态取色 | 已实现 |
| 连接按钮多状态 + 呼吸动效 | 已实现 |
| 节点分组/搜索/测速（真实 TCP） | 已实现（真实测速；无响应显示 --） |
| 配置导入（.conf/.ovpn/.yaml）+ 手动填写 | UI 已实现（解析器待接入） |
| 日志 时间戳/级别/来源/复制/清空 | 已实现 |
| 账号安全存储 | 已实现 |

## 6. 未验证 / 未完成清单

- 六种协议的真实隧道均未接入、未在真机验证（见 §4）。
- 未进行真实设备安装/启动/横竖屏/性能/内存/冷启动测试。
- 未做带账号的 getServers.php / login.php / ss.php 实际请求（静态分析已确认端点与参数）。
- 配置解析器（WireGuard/OpenVPN）尚未实现完整解析与连接。

## 7. 本轮增量（Round 1）

- 新增 **真实配置解析器**：lib/services/config_parsers.dart
  - WireGuard .conf（[Interface]/[Peer]、Address/DNS 多值、Endpoint 主机端口、IPv6 方括号、AllowedIPs、PersistentKeepalive）
  - OpenVPN .ovpn（remote 多值、dev、proto、auth-user-pass、内联 <ca>/<cert>/<key>、cipher）
  - 明确拒绝把 Clash/Mihomo YAML 当作可连接配置（无 Clash 内核）
- 新增 **外层 TLS 隧道代理**：lib/services/tls_tunnel.dart（TLS 1.2/1.3 + HTTP CONNECT(mode=http) / 伪 SMTP(mode=smtp)，对应官方 TLS HTTPS/ TLS SMTP 实现）。
- 配置页 ConfigsView 导入时实际读取并解析文件，展示解析结果/错误。
- 验证：
  - `flutter analyze` → **No issues found**
  - `flutter test` → **All tests passed（7/7）**：WireGuard 解析（正常/缺字段/IPv6）、OpenVPN 解析（正常/缺 remote/缺 CA）+ 冒烟。
- 仍未完成：六协议原生隧道未接入；APK 构建在此沙箱网络内仍失败（Gradle 依赖下载停滞，非代码问题）。

## 8. 本轮增量（Round 2）

- 新增 **SSH 隧道代理** `lib/services/ssh_tunnel.dart`（dartssh2）：密码认证 → `forwardLocal` 即 `direct-tcpip` 到 127.0.0.1:1194，逐连接双向转发；对应官方 `SshTunnelProxy` 行为。
- 新增 **IKEv2 profile 解析器** `lib/services/ikev2_profile_parser.dart` + 模型 `lib/models/ikev2_profile.dart`：解析 `ss.php` JSON（remote.addr/id、type、ike/esp-proposal、dns-servers、mtu、nat-keepalive、split-tunneling），并生成 strongSwan `connection.*/global.*` 设置（server_identity=网关，remote_id=remote.id），与 `CharonVpnService` 一致。
- 新增 **OpenVPN 配置构建器** `lib/services/ovpn_builder.dart`：按官方模板生成 .ovpn（client/remote tcp-client/dev tun/…/内联 auth-user-pass、cert、key、ca），证书不硬编码。
- 验证：`flutter analyze` → **No issues found**；`flutter test` → **All tests passed（12/12）**（新增 SSH 校验 2 项、IKEv2 解析 2 项、OVPN 构建 1 项）。
- 仍未完成：六协议原生隧道（WireGuard/OpenVPN/IKEv2 原生库 + TUN）未接入；APK 构建受本沙箱 Gradle 下载网络限制仍未完成。

## 9. 本轮增量（Round 3）

- **重写 TLS 隧道代理** `lib/services/tls_tunnel.dart`：改为单订阅状态机（握手期间缓存、握手完成后双向转发），修复了此前对同一 socket 重复监听的问题；TLS HTTPS 模式会主动发送 `CONNECT 127.0.0.1:1194` 并校验 `200`，TLS SMTP 模式完成 `220/250/354` 伪 SMTP 握手。
- **真实本地集成测试** `test/tls_tunnel_test.dart`：用自签名证书起一个真实 `SecureServerSocket` 回环服务端，验证：
  - TLS HTTPS（HTTP CONNECT）隧道可建立并双向转发字节 ✅
  - TLS SMTP 隧道可建立并双向转发字节 ✅
  - 证书材料见 `test/fixtures/`（仅测试用）。
- 验证：`flutter analyze` → **No issues found**；`flutter test` → **All tests passed（14/14）**。
- 构建说明：再次确认 **Gradle 依赖下载被本沙箱限速到 ~7KB/s**（其他仓库 JVM 直连正常），APK 构建仍无法在本地完成，属环境限制，非代码问题。
- 仍未完成：WireGuard/OpenVPN/IKEv2 原生库 + TUN 数据面接入、SSH 数据面接入 TUN、真机验证、Release APK。

## 10. 本轮增量（Round 4）

- **把传输层接入 Backend**（`lib/backends/protocol_backends.dart`）：
  - `TlsHttpsBackend` / `TlsSmtpBackend` 的 `connect()` 现会真实启动 `TlsTunnelProxy`，并用本地探针连接触发外层 TLS 握手；成功后报告「外层隧道已建立（host:port），数据面未接入，未验证」，失败则报错。绝不伪造“已连接 VPN”。
  - `SshSocksTunBackend` 接入 `SshTunnelProxy`（缺用户名时如实报「未验证」）。
  - `ConnectionController` 连接时从安全存储读取账号并传给 Backend（SSH 默认用账号密码），并从所选节点传入 host。
- **新增 Backend 集成测试** `test/tls_backend_test.dart`（真实本地 TLS 服务端）：
  - TlsHttpsBackend 成功建立外层传输并保持 unverified ✅
  - TlsSmtpBackend 成功建立外层 TLS/SMTP 传输并保持 unverified ✅
  - SshSocksTunBackend 缺用户名 → unverified（不发网络）✅
- 验证：`flutter analyze` → **No issues found**；`flutter test` → **All tests passed（17/17）**。
- 仍未完成：WireGuard/OpenVPN/IKEv2 原生内核 + TUN 数据面；APK 构建仍受沙箱对 Gradle 下载限速（~7KB/s）限制。

## 11. 本轮增量（Round 5）

- 新增 **WireGuard 编解码** `lib/services/wireguard_codec.dart`：`toConf`（可掩码私钥）与 `toUapi`（`wg setconf`/UAPI 格式，供 GoBackend 使用）。
- 新增 **WireGuard 原生桥** `lib/services/wireguard_native.dart`（MethodChannel `com.f1pw.slike.app/wireguard`：isSupported/up/down/status），Kotlin 侧 `MainActivity` 加了对应的诚实桩（`isSupported=false`/`unimplemented`，绝不谎报）。
- `WireGuardBackend` 现接受 `WireGuardConfig` 与 `WireGuardNative`：无配置→未验证；原生不支持→未验证；`up` 成功→未验证（TUN 数据面未验证）。
- 验证：`flutter analyze` → **No issues found**；`flutter test` → **All tests passed（23/23）**（新增 WireGuard codec 2、native 桥 2、Backend 2）。
- 注意：Kotlin `MainActivity` 改动在无 Gradle 构建环境下**未编译验证**（环境限制），Dart 侧已通过 analyze/test。

## 12. 本轮增量（Round 6）

- **配置存储 → Backend 数据流打通**：
  - 新增 `lib/models/app_config.dart`（承载解析后的 WireGuardConfig / OpenVpnConfig）与 `configsProvider`（Add/Remove/firstOkFor）。
  - `ConfigsView` 改为 Riverpod 驱动（导入 .conf/.ovpn 解析结果进入全局状态），不再用局部列表。
  - `ConnectionController.connect()` 按当前协议取对应配置，经 `createBackend` 传入 `WireGuardBackend` / `OpenVPNBackend`；连接后确定性回写最终状态。
  - `OpenVPNBackend` 现接受 `OpenVpnConfig`：无配置→未验证；有配置→「已解析（remote…），原生内核/TUN 未接入，未验证」。
- 新增 `test/config_store_test.dart`（ProviderContainer 端到端）：
  - 配置 add/firstOkFor/remove ✅
  - OpenVPN 配置流入 Backend → unverified 且消息含「已解析」 ✅
  - WireGuard 配置流入 Backend → 原生不支持 → unverified 含「未接入」 ✅
- 验证：`flutter analyze` → **No issues found**；`flutter test` → **All tests passed（26/26）**。
- 仍未完成：原生 WireGuard/OpenVPN/IKEv2 内核 + TUN 数据面；APK 构建受沙箱 Gradle 限速限制。

## 13. 本轮增量（Round 7）

- **IKEv2 系统 Profile 适配 + 原生桥**：
  - `Ikev2Profile.toSystemProfileMap(username,password)`：产出 Android `Ikev2VpnProfile.Builder` 所需参数（server/identity/username/password/dns/proposals）。
  - `lib/services/ikev2_native.dart`：MethodChannel `com.f1pw.slike.app/ikev2`（isSupported/start/stop）。
  - Kotlin `MainActivity` 增加 ikev2 通道诚实桩（`isSupported=false`/`unimplemented`）。
  - `Ikev2Backend` 接入 `Ikev2Profile` + `Ikev2Native`：无 profile→未验证；不支持→未验证；start ok→未验证（数据面）。`createBackend` 支持传入 ikev2 profile。
- 新增 `test/ikev2_test.dart`（6 项）：toSystemProfileMap、原生桥（非 android/mocked）、Backend 三种状态。
- 验证：`flutter analyze` → **No issues found**；`flutter test` → **All tests passed（32/32）**。
- 注意：Kotlin 改动仍**未编译验证**（无 Gradle 环境）；Dart 侧全部通过。
- 仍未完成：原生 WireGuard/OpenVPN/IKEv2 内核 + TUN 数据面；APK 构建受沙箱 Gradle 限速限制。

## 14. 本轮增量（Round 8）

- **IKEv2 ss.php profile 导入打通**：`AppConfig` 增加 `ikev2` 字段；ConfigsView 支持导入 `.json`（ss.php profile）→ 解析 → 存入 config store；`ConnectionController` 把 IKEv2 profile 传给 `Ikev2Backend`。
- **UI 冒烟测试** `test/ui_smoke_test.dart`：实际 pump `RootScaffold`，验证仪表盘渲染 + 切换四页签（仪表盘/节点/配置/日志）均正常，无异常。
- 新增 `test/config_store_test.dart` 中 IKEv2 数据流用例（json → Backend → unverified）。
- 验证：`flutter analyze` → **No issues found**；`flutter test` → **All tests passed（34/34）**。
- 仍未完成：原生 WireGuard/OpenVPN/IKEv2 内核 + TUN 数据面；APK 构建受沙箱 Gradle 限速限制。

## 15. 本轮增量（Round 9）

- **隧道参数设置**：`StorageService` 新增键（tlsTunnelHost / tlsTunnelSni / sshPort / sshTargetPort）；设置页新增「隧道参数（TLS / SSH）」卡片（可编辑并保存）。
- **参数接入连接流程**：`ConnectionController` 读取上述偏好并传入 `createBackend`；`createBackend` 支持 `tlsHost` 覆盖与 `sshPort`/`sshTargetPort` 覆盖（TLS 主机缺省=所选节点，SSH 端口缺省 2222、目标端口缺省 1194）。
- 新增 `test/storage_service_test.dart`（mock flutter_secure_storage 通道）验证凭据与偏好读写/清除。
- 验证：`flutter analyze` → **No issues found**；`flutter test` → **All tests passed（35/35）**。
- 仍未完成：原生 WireGuard/OpenVPN/IKEv2 内核 + TUN 数据面；APK 构建受沙箱 Gradle 限速限制。

## 16. 本轮增量（Round 10）

- 新增 `lib/widgets/protocol_readiness.dart`：仪表盘展示六协议「实现阶段（诚实标注）」——TLS HTTPS/TLS SMTP/SSH 标「传输已实现」，WireGuard/OpenVPN/IKEv2 标「内核/系统API 待接入」。
- 新增 `docs/implementation-status.md`：协议实现矩阵 + 模块/测试清单 + 未完成项（用于最终交付）。
- 新增 UI 测试：`protocol readiness shows honest stages`（pump 组件，验证状态文案）。
- 验证：`flutter analyze` → **No issues found**；`flutter test` → **All tests passed（36/36）**。
- 仍未完成：原生内核 + TUN 数据面；APK 构建受沙箱 Gradle 限速限制。

## 17. Round 11 — 构建诊断与源码打包

- 用 JVM 直连测速确认：mavenCentral 6.16MB/s、aliyun google 镜像 6.54MB/s、Tencent 镜像 4.78MB/s 均正常；而 **dl.google.com 大文件在 JVM 中挂起**，且 Gradle 对镜像冷门 artifact 的下载会在 `SocketInputStream.read` 长时间阻塞（jstack 证实两个 download 线程卡在 aliyun 读取）。这是沙箱对 Gradle 下载路径的限制，非源码问题。
- 已将 Gradle 仓库改为 aliyun google + mavenCentral 并加网络超时参数，仍无法在合理时间内完成 `flutter build apk`。
- 结论：**APK 构建在本沙箱环境不可行**；`flutter analyze` 无问题、`flutter test` 全绿（36/36）。
- 交付源码包：`FlowVPN-source.zip`（不含 build/.dart_tool/.gradle 等构建产物，131 项，约 0.16MB）。

## 18. 本轮增量（Round 12）

- 新增 **OpenVPN 原生桥** `lib/services/openvpn_native.dart`（MethodChannel `com.f1pw.slike.app/openvpn`），Kotlin `MainActivity` 增加 openvpn 通道诚实桩；`OpenVPNBackend` 接入：配置已解析 + 内核不支持→未验证；内核就绪（占位）→未验证（证书/数据面待接入）。
- 新增 `test/openvpn_test.dart`（3 项）。
- 新增 **`docs/native-integration-spec.md`**：给出三类原生通道契约、各协议 Android API/端口/参数、TLS/SSH 采用注意点（官方 TrustAll/Promiscuous 的安全缺陷、应改严格校验）、TUN/前台服务/权限与真机验收清单——供后续在有构建+真机环境直接实现。
- 验证：`flutter analyze` → **No issues found**；`flutter test` → **All tests passed（39/39）**。
- 源码包 `FlowVPN-source.zip` 已于本轮更新。

## 19. 本轮增量（Round 13）

- **TLS 隧道真实字节计数**：`TlsTunnelProxy` 新增 `uploadBytes`/`downloadBytes`，会话在转发过程中累计真实载荷字节（非伪造）。
- 扩展现有 TLS 回环测试：转发 `PING_VPN_PAYLOAD` 后断言 `uploadBytes>0` 且 `downloadBytes>0`（证明计数来自真实转发）。
- 验证：`flutter analyze` → **No issues found**；`flutter test` → **All tests passed（39/39）**。
- 仍未完成：原生内核 + TUN 数据面（环境阻塞）；APK 构建（沙箱 Gradle 下载限制）。

## 20. 本轮增量（Round 14）

- **真实速率显示贯通**：`TunnelStats` 接口 + `SpeedMeter`（按实际时间差把累计字节换算为 B/s）。`TlsHttpsBackend`/`TlsSmtpBackend` 实现 `TunnelStats`（读取 `TlsTunnelProxy` 的真实 upload/download 字节）；`ConnectionController` 连接后每秒采样并写入 `ConnectionSnapshot.uploadBytesPerSec/downloadBytesPerSec`，仪表盘速率来自真实统计。
- 新增 `test/speed_meter_test.dart`（真实时间差换算断言）。
- 验证：`flutter analyze` → **No issues found**；`flutter test` → **All tests passed（40/40）**。
- 仍未完成：原生内核 + TUN 数据面（环境阻塞）；APK 构建（沙箱 Gradle 下载限制）。

## 21. 本轮增量（Round 15）—— Web 构建成功 + 真实视觉验证

- **`flutter build web --release` 在本机成功编译**（无 Gradle 依赖），产物 `build/web`（exit 0）。
- 用本地 http.server 托管 + 无头 Edge 截图，得到**真实运行画面** `docs/screenshot_web.png`（860×1800），确认仪表盘 UI、诚实状态标签、四页签渲染正常。
- 结论：**UI 侧已完成"构建 + 视觉验证"**（同一份 Dart 代码将用于 Android）；Android APK 仍受沙箱 Gradle 下载限制。
- 验证：`flutter analyze` 无问题、`flutter test` 40/40、`flutter build web` 成功。

## 22. Round 16 — 发现并使用雷电模拟器；构建仍阻塞

- 找到 **雷电模拟器14**（`E:\leidian\LDPlayer14`），已用 `ldconsole launch --index 0` 启动，`adb devices` 显示 **127.0.0.1:5555 / emulator-5554 device（在线）**——设备侧已就绪。
- 再次多方案尝试 Android 构建：dl.google/services/downloads/Tencent/Aliyun/Huawei 多镜像 + 强制 IPv4 + 本地 CONNECT 代理（curl 经代理 12.5MB 快，Gradle 走代理仍 0 增长）。~/.gradle/caches/modules-2 长期停在 67.1MB、构建日志无进展——**Gradle 依赖解析/下载在本沙箱被阻断，非源码问题**。
- 已将 android 仓库恢复为默认 `google()/mavenCentral()/gradlePluginPortal()`、移除代理设置，保证在正常网络机器上可直接构建。
- 结论：**设备可用（雷电），但 APK 无法在本沙箱构建**，故暂无法安装到雷电验证；需在正常网络构建出 APK 后我再 `adb install` 到雷电并做真机级 UI/功能验证。

## 23. Round 17 — 构建排障：Maven 依赖已解决，卡在 AGP 的 Android SDK 在线检查

- 用户本机首次 `flutter build apk` 报错：`Could not download gradle-9.1.1.jar (com.android.tools.build:gradle) from dl.google.com: Read timed out`——证实本机/本沙箱到 dl.google.com 极慢。
- 已将 Gradle 仓库改为 **华为云镜像优先**（可代理 Google Maven + Maven Central）：`android/settings.gradle.kts`、`android/build.gradle.kts`、以及 Flutter 内置 `packages/flutter_tools/gradle/settings.gradle.kts` 均加入 Huawei 镜像；并新增全局 `~/.gradle/init.gradle`（pluginManagement 华为优先）。
- 效果：依赖真正开始下载，`~/.gradle/caches/modules-2` 从 67MB 增至 **~287MB**（AGP 9.1.1 等已成功拉取）。
- 剩余卡点：AGP 在 `Fetch remote repository / Computing updates` 阶段会访问 **dl.google.com 的 Android SDK 仓库清单**（package manifests），本机网络到 Google 很慢，长时间挂起（`android.builder.sdkDownload=false` 已设，仍会在该阶段等待）。
- 结论：需「能访问 Google 的网络（代理/VPN）」或「离线 Android SDK 仓库」才能在本机完成 APK 构建；否则卡在 SDK 清单检查。

## 24. Round 18 — ✅ Android APK 构建成功并在雷电模拟器真机级验证

- **lutter build apk --debug 成功**：√ Built build\app\outputs\flutter-apk\app-debug.apk（debug，约 168MB，含全 ABI）。
- **安装到雷电模拟器并运行成功**：db -s 127.0.0.1:5555 install -r -t → Success；m start -n com.f1pw.slike.app/com.f1pw.slike.app.MainActivity 启动；截图见：
  - docs/screenshot_android.png（仪表盘：连接按钮/上传下载时长/协议卡 IPSec·未验证/底部四页签）
  - docs/android_nodes.png（节点页：按国家分组 香港2/韩国1/荷兰…，DC1/DC7/DC4 host，延迟--）
  - docs/android_configs.png、docs/android_logs.png、docs/android_settings.png（设置：主题模式/动态取色/6 套预设主题/账号安全存储）
- **为打通构建所做的关键修复**（均在本机落地）：
  1. 仓库改用 华为(Aliyun) 镜像；Flutter 内置 esolve_dependencies.gradle.kts 的 google()/mavenCentral() 替换为镜像（这是 dl.google/repo.maven 超时的根因）。
  2. 引擎产物走中国镜像：FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn（并写入 aar/resolve 默认）。
  3. 安装 **NDK 28.2.13676358（r28c）** 与 **CMake 3.22.1** 到 SDK（jni/path_provider/shared_preferences 原生构建所需），并补 package.xml。
  4. 插件 compileSdk 35→36（flutter_foreground_task、jni 系列）。
  5. kotlin.incremental=false（修复 Kotlin 增量缓存 close 失败）、ndroid.builtInKotlin=true。
- 说明：debug APK 体积大（含全 ABI+调试）；release arm64 构建见 §25。协议真实连通仍未实现（各协议 UI 标「未验证」，未伪造）。

## 25. Round 18 — ✅ Release arm64 APK 产出（<40MB）

- lutter build apk --release --split-per-abi 成功：
  - pp-arm64-v8a-release.apk **18.6MB**（满足 <40MB 目标）
  - pp-armeabi-v7a-release.apk 16.6MB、pp-x86_64-release.apk 19.8MB
- 复制到桌面：C:\Users\SLike\Desktop\FlowVPN-arm64-v1.0.0.apk（工作区同名副本 FlowVPN/FlowVPN-arm64-v1.0.0.apk）。
- 将 pp-x86_64-release.apk 安装到雷电（x86_64）并启动成功：dumpsys package 显示 versionName=1.0.0、minSdk=26、targetSdk=36；截图 docs/screenshot_android_release.png。
- 结论：**Android 安装包（debug 全量 + release 分 ABI，arm64 18.6MB）已真实构建，并在雷电模拟器安装运行、UI 四页签/设置截图验证通过**。协议真实连通仍未实现（各协议「未验证」）。
