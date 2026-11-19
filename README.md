# FlowVPN（独立 Android 客户端）

FlowVPN 的独立 Android 客户端重构项目。视觉参考 FlClash v0.9.3，**协议内核完全独立实现**，不 Fork FlClash、不引入 Mihomo / Clash Meta。

> 目标：保留 FlowVPN 账号体系与服务器资源，提供更现代、清晰的客户端；以官方 APK（`FlowVPN 2.31.208`）为唯一协议分析对象。

## 状态（阶段性）

- ✅ 阶段一：官方 APK 协议静态分析完成 → [`docs/protocol-notes.md`](docs/protocol-notes.md)
- ✅ 阶段二：Flutter 工程骨架 + FlClash 风格 UI（仪表盘/节点/配置/日志/设置、6 套主题、动态取色）——已用 `flutter build web --release` 构建并截图验证（见 `docs/screenshot_web.png`）
- 🟡 阶段三/四：六协议 Backend + 解析/适配/传输已就绪（TLS HTTPS / TLS SMTP 传输经真实回环测试验证）；原生内核 + TUN 待接入。详见 [`docs/implementation-status.md`](docs/implementation-status.md)
- ✅ 阶段五(部分)：Release APK 已构建（arm64 18.6MB，桌面 FlowVPN-arm64-v1.0.0.apk），并在雷电模拟器安装运行、UI 验证通过；协议真实连通仍「未验证」

**诚实声明**：原生隧道尚未全部接入；任何协议入口均标注「未验证」，不会伪造「已连接」。

## 关键事实（来自 APK 分析）

- 官方 App = strongSwan(IKEv2) + ics-openvpn(OpenVPN3) + sshj 的二次封装，包名 `uk.co.bewhere.flow.android.ipsec`。
- 官方 5 个入口：`IPSec / OpenVPN / TLS HTTPS / TLS SMTP / SSH`；**无 WireGuard**（本项目新增）。
- OpenVPN 直连 `host:1194 tcp`，内置 Fort-Funston 客户端证书 + 账号 `auth-user-pass`。
- TLS HTTPS = 外层 TLS 443 + HTTP CONNECT；TLS SMTP = 外层 TLS 465 + 伪 SMTP；SSH = sshj `direct-tcpip` 到 `127.0.0.1:1194`。
- 登录 / 节点 / IPSec profile 分别来自 `login.php / getServers.php / ss.php`（详见 protocol-notes.md）。

## 开发

```bash
flutter pub get
flutter analyze
flutter test
flutter run            # 需要连接的 Android 设备/模拟器
flutter build apk --release --split-per-abi
```

- Flutter stable 3.38+（本项目用 3.50.0 / Dart 3.14.0）
- Android minSdk 26 / targetSdk 36，包名 `com.yg.flowvpn.app`

## 目录

见 [`docs/architecture.md`](docs/architecture.md) 与 [`docs/implementation-status.md`](docs/implementation-status.md)。

## 已知环境限制

- 本机构建 APK 时 Gradle 依赖下载被沙箱限速（约 7KB/s），`flutter build apk` 未能完成；`flutter analyze` 无问题、`flutter test` 全部通过。换正常网络即可继续构建。

## 许可证

第三方组件许可证见 [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md)。
