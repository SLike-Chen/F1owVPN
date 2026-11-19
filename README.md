# F1ow（FlowVPN 独立 Android 客户端）

F1ow 是 FlowVPN 的独立 Android 客户端重构项目。视觉参考 FlClash v0.9.3，**协议内核完全独立实现**，不 Fork FlClash、不引入 Mihomo / Clash Meta。

> 目标：保留 FlowVPN 账号体系与服务器资源，提供更现代、清晰的客户端；以官方 APK（`FlowVPN 1.0.0`，包名 `uk.co.bewhere.flow.android.ipsec`）为唯一协议分析对象。

> 当前版本 **0.1**（`v0.1.0`）。应用名 `F1ow`，包名 `com.f1pw.slike.app`；与旧版 `com.yg.flowvpn.app` 独立安装、互不覆盖。

## 状态（阶段性）

- ✅ 阶段一：官方 APK 协议静态分析完成 → [`docs/protocol-notes.md`](docs/protocol-notes.md)
- ✅ 阶段二：Flutter 工程骨架 + FlClash 风格 UI（仪表盘/节点/配置/日志/设置、6 套主题、动态取色、页面转场与连接动效）
- ✅ 阶段三：账号登录 + 真实节点列表（`getServers.php`，实测 95 个节点 / 69 个地区）
- ✅ 阶段四：**OpenVPN 真实连通**（`openvpn_flutter` / ics-openvpn + 官方 Fort-Funston 证书 + 账号认证）。日本 `dc1.jp.01transport.com` 已实测连接成功，出口 IP 位于东京 `103.200.30.0/24`，`google.com` / `youtube.com` 均返回 200
- ✅ 阶段五：APK 构建 + 模拟器安装 + 前后台稳定性验证通过

**连接密码说明**：FlowVPN 的 Android 登录接口（`login.php`）当前对官方客户端也只返回 `200 + 空 body`，拿不到 `pe`（VPN 密码）。因此 App 在首次登录后会打开一次**原生网页验证**：展示 FlowVPN 客户区的 10 张动物图片，选对后自动从客户区读取连接密码并保存到本机安全存储；之后打开 App 直接连接，不再询问。

**UI 诚实声明**：连接状态只反映真实隧道状态；节点无响应会在 40 秒后超时提示，不会长期停在「正在连接」。

## 关键事实（来自 APK 分析）

- 官方 App = strongSwan(IKEv2) + ics-openvpn(OpenVPN3) + sshj 的二次封装，包名 `uk.co.bewhere.flow.android.ipsec`。
- 官方 5 个入口：`IPSec / OpenVPN / TLS HTTPS / TLS SMTP / SSH`；**无 WireGuard**（本项目新增）。
- OpenVPN 直连 `host:1194 tcp`，内置 Fort-Funston 客户端证书 + 账号 `auth-user-pass`。
- TLS HTTPS = 外层 TLS 443 + HTTP CONNECT；TLS SMTP = 外层 TLS 465 + 伪 SMTP；SSH = sshj `direct-tcpip` 到 `127.0.0.1:1194`。
- 节点 / IPSec profile 分别来自 `getServers.php / ss.php`（详见 protocol-notes.md）。
- **OpenVPN 的 password 是账号客户区里的「VPN Password」，不是账号登录密码**；PSK 为 `bewhereprojects`（仅 IKEv2 使用）。
- 官方 App 的 `login.php` 目前不可用（200 空响应）。连接密码改由 App 内嵌的客户区验证流程获取（见上）。

## 首次使用流程

1. 输入 FlowVPN 邮箱 + 账号密码登录（节点列表无需密码校验即可下发）。
2. 首次连接前会弹出「启用 VPN 连接」：按提示选一张动物图片（FlowVPN 网页端的人机验证）。
3. 选对后自动读取并保存连接密码，显示「连接密码已获取」。
4. 选择节点 → 点连接 → 首次会弹出系统 VPN 授权 → 状态变为「已连接」。
5. 之后重启 App 会保留登录态、节点选择和连接密码，直接连接即可。

> 说明：客户区登录依赖 `www.flowvpn.com`。部分网络会把这个域名污染到社交网络 IP，App 会自动检测并改用固定真实 IP + 正确 SNI 访问；普通网络下仍走系统 DNS。

## 界面

| 仪表盘 | 已连接（日本，实测 40.5 MB） | 节点 |
|---|---|---|
| ![仪表盘](docs/dashboard_v3.png) | ![已连接](docs/connected-japan.png) | ![节点](docs/nodes_v3.png) |

- UI 采用统一设计系统（24px 卡片、弹簧按压、数字平滑计数、实时速率曲线），规范见 [`docs/DESIGN.md`](docs/DESIGN.md)。
- 连接按钮在未连接时为圆形，连接成功后 morph 为九瓣 cookie；上传/下载始终保留一位小数与等宽数字。
- 日志中的账号、密码会先脱敏再进入界面。

## 开发

```bash
flutter pub get
flutter analyze
flutter test
flutter run            # 需要连接的 Android 设备/模拟器
flutter build apk --release --split-per-abi
```

本地调试要覆盖模拟器里版本号更高的旧包时，可临时设置 `F1OW_VERSION_CODE`
（仅影响 Gradle 构建，不改变正式版本 `0.1`），避免卸载丢失登录态。

- Flutter stable 3.38+（本项目用 3.50.0 / Dart 3.14.0）
- Android minSdk 26 / targetSdk 36，包名 `com.f1pw.slike.app`，当前版本 `0.1`

## 目录

见 [`docs/architecture.md`](docs/architecture.md) 与 [`docs/implementation-status.md`](docs/implementation-status.md)。

## 已知环境限制

- 模拟器内存紧张时，Android LMKD 可能以 `exit 137` 杀掉 OpenVPN 子进程（日志：`lowmemorykiller ... reason: device is not responding`）。App 已加入最多 3 次自动重连；真机上通常不会触发。
- 个别节点（如 `dc21.jp`、部分 `al`/`kr` 节点）TCP 1194 不可达，会在 40 秒后提示「该节点无响应，请更换节点」。
- 首次获取连接密码需要人工选一次图片，这是 FlowVPN 网页端的限制，无法在客户端静默绕过。

## 许可证

第三方组件许可证见 [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md)。
