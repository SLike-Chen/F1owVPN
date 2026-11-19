# FlowVPN 官方客户端协议调查报告（docs/protocol-notes.md）

> 阶段一交付物。分析对象：用户提供的官方安装包 `FlowVPN_2.31.208.apks`（由 `flow.zip` 解出，密码 123）。
> 原则：只记录可从 APK 代码 / 资源 / 原生库直接取证的事实；凡推测一律标注「未验证」。
> 本文件为后续协议实现（阶段三）的唯一参数依据，未在本文中标记为「已确认」的参数不得写入连接内核。

---

## 0. 结论速览（TL;DR）

- 官方 App **不是自研 VPN 内核**，而是 **strongSwan（IKEv2/IPSec）+ ics-openvpn(OpenVPN3) + sshj** 的二次封装，包名 `uk.co.bewhere.flow.android.ipsec`，版本 `2.31.208`（versionCode 208）。
- 官方「协议入口」实际只有 **5 个**，其内部枚举为：`IPSec`、`OpenVPN`、`TLSHTTPS`、`TLSSMTP`、`SSH`（`MainActivity.showProtocolPicker()` 硬编码，见 §5）。**官方 App 内不存在 WireGuard**（全量字符串 0 命中）——WireGuard 是本项目要新增的第 6 种。
- 其中 `OpenVPN / TLSHTTPS / TLSSMTP / SSH` 共用 **同一套 OpenVPN 内核**，区别只在“外层传输”：
  - `OpenVPN`：OpenVPN(TCP) 直连 `<host>:1194`；
  - `TLSHTTPS`：外层 TLS→`<host>:443` + HTTP `CONNECT` 隧道，再承载 OpenVPN TCP；
  - `TLSSMTP`：外层 TLS→`<host>:465` + 伪 SMTP(`EHLO/DATA`) 隧道，再承载 OpenVPN TCP；
  - `SSH`：sshj 登录 `<host>:2222`，`direct-tcpip` 转发到服务器 `127.0.0.1:1194`，再承载 OpenVPN TCP。
- `IPSec` 走 strongSwan，使用 **IKEv2 + EAP 用户名/密码**；具体 IKE/ESP 提案、远端 ID、证书等参数由服务端 `ss.php` 下发（**动态配置**，非写死）。
- 登录、节点、IPSec 配置均来自 BeWhere 自建后端（`01fibre.com` / `configuredevice.com` / `ssh3cdn.com` 等）。
- **`bewhereprojects` 在 APK 中 0 命中** → 它不是本 App 的 IKEv2 PSK，符合提示词“L2TP/IPSec 专用”的说明；且本 App **不支持 L2TP/IPSec**（只有 strongSwan charon 的 IKEv2/IKEv1 IPsec）。
- **没有 `flow.host` 字面量** → 提示词中“Server Identity = flow.host”在本 APK 中**无法证实**；APK 逻辑是 `server_identity = 网关地址(gateway)`（`CharonVpnService`）。见 §4.2。

---

## 1. 官方 APK 基本信息

| 项 | 值 | 状态 |
|---|---|---|
| 应用名 | FlowVPN | 已确认 |
| 包名 | `uk.co.bewhere.flow.android.ipsec` | 已确认 |
| versionName | `2.31.208` | 已确认 |
| versionCode | `208` | 已确认 |
| compileSdk | 34 | 已确认 |
| minSdk | 23 | 已确认 |
| targetSdk | 36 | 已确认 |
| 启动 Activity | `org.strongswan.android.ui.MainActivity` | 已确认 |
| 登录 Activity | `org.strongswan.android.ui.login.LoginActivity` | 已确认 |
| 分发形态 | `.apks`（Split APK 集合）：`base.apk` + `split_config.arm64_v8a.apk` + `split_config.{zh,ja,xxxhdpi}.apk` | 已确认 |
| 服务商 | BeWhere（英国） | 已确认（字符串/域名） |

**拆分包说明**：`base.apk` 不含 `lib/`，全部原生 `.so` 在 `split_config.arm64_v8a.apk` 中。单装 `base.apk` 无法运行，需整套 split 一起安装（或用 `bundletool`/`.apks` 安装器）。

### 1.1 原生库（来自 split_config.arm64_v8a.apk）

| 库 | 归属 | 用途 |
|---|---|---|
| `libcharon.so` `libipsec.so` `libstrongswan.so` `libandroidbridge.so` `libimcv.so` `libtnccs.so` `libtncif.so` `libtpmtss.so` | strongSwan | IKEv2/IPSec 内核（charon） |
| `libopenvpn.so` `libovpn3.so` `libovpnexec.so` `libovpnutil.so` `libosslutil.so` `libosslspeedtest.so` | OpenVPN3 / ics-openvpn | OpenVPN 内核 |
| `assets/pie_openvpn.{arm64-v8a,armeabi-v7a,x86,x86_64}` | ics-openvpn | 非 PIE 设备兜底可执行体 |

### 1.2 关键第三方组件（DEX 证据）

- `org.strongswan.*`：strongSwan 官方 Android 客户端框架（被深度改造）。
- `de.blinkt.openvpn.*`：ics-openvpn。
- `net.schmizz.sshj` / `com.hierynomus.sshj`：SSH 库（`sshj.version=0.40.0`）。
- `com.android.volley`：HTTP 请求（登录/节点接口）。
- `okhttp3`、`androidx.work`、`androidx.webkit`、`com.google.crypto.tink`（随依赖带入）。
- `com.github.javiersantos.appupdater`：应用自更新。
- `com.anonymous.ethervpn.*`：从某开源 VPN 模板带入的 UI 辅助类（`TimerService`、`CheckInternetConnection`、`SharedPreference`、`Server` 等），仅用于 UI/计时。

---

## 2. APK 版本与分析环境

- 分析样本：`FlowVPN_2.31.208.apks`（44,707,507 B）→ `base.apk`（45,133,141 B）+ splits。
- 静态工具：
  - `aapt` / `aapt2`（Android build-tools 34.0.0）：badging、Manifest、资源。
  - `jadx 1.5.6`：Java 反编译（关键类人工通读）。
  - `androguard 4.1.4` + 自写 DEX 字符串提取：全量字符串（126,795 条）检索。
  - JDK 17。
- 说明：本报告全部结论来自**静态分析**。凡需联网/真机才能确认的行为，一律标注「未验证」，未做任何真机/联网验证（详见 §13、§14）。

---

## 3. Android 权限与 VPN Service

### 3.1 权限（`aapt dump permissions`）

```
android.permission.INTERNET
android.permission.ACCESS_NETWORK_STATE
android.permission.FOREGROUND_SERVICE
android.permission.FOREGROUND_SERVICE_SYSTEM_EXEMPTED
android.permission.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS
android.permission.SYSTEM_ALERT_WINDOW
android.permission.READ_EXTERNAL_STORAGE
android.permission.RECEIVE_BOOT_COMPLETED
android.permission.POST_NOTIFICATIONS
android.permission.WAKE_LOCK
uk.co.bewhere.flow.android.ipsec.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION
```
状态：已确认。

### 3.2 三个 VPN 相关 Service / 结构

| 组件 | 类型 | 说明 | 状态 |
|---|---|---|---|
| `org.strongswan.android.logic.CharonVpnService` | `android.net.VpnService` | strongSwan 的 IKEv2/IPSec TUN 服务 | 已确认 |
| `de.blinkt.openvpn.core.OpenVPNService` | `android.net.VpnService` | ics-openvpn 的 OpenVPN TUN 服务；同时承载 TLS/SSH 隧道代理 | 已确认 |
| `org.strongswan.android.logic.VpnStateService` | Service | VPN 状态广播/绑定 | 已确认 |
| `de.blinkt.openvpn.api.ExternalOpenVPNService` | Service(`IOpenVPNAPIService`) | 对外 AIDL 接口；新增 `startTlsTunnel/stopTlsTunnel/startSshTunnel/stopSshTunnel` | 已确认 |

- `CharonVpnService` 前台服务 subtype 声明为 `android.app.PROPERTY_SPECIAL_USE_FGS_SUBTYPE`（Android 14+ 前台服务类型适配）。
- 权限与 Service 结论：**已确认**。

---

## 4. IPSec / IKEv2 参数

### 4.1 协议类型

- 使用 strongSwan `charon`，`VpnType` 枚举（`org/strongswan/android/data/VpnType.java`）为：
  `IKEV2_EAP("ikev2-eap")`、`IKEV2_CERT("ikev2-cert")`、`IKEV2_CERT_EAP("ikev2-cert-eap")`、`IKEV2_EAP_TLS("ikev2-eap-tls")`、`IKEV2_BYOD_EAP("ikev2-byod-eap")`。
- 状态：**已确认**（IKEv2，非 L2TP/IPSec；支持 EAP 用户名密码 / 证书 / BYOD-EAP 变体）。

### 4.2 连接参数来源（关键）

- `CharonVpnService` 组装 profile 时（`settingsWriter`）写入：
  - `connection.type = <vpnType.identifier>`
  - `connection.server = <解析后的 gateway 地址>`
  - `connection.port = <profile.port>`
  - `connection.username / connection.password`
  - `connection.local_id = profile.getLocalId()`
  - `connection.remote_id = profile.getRemoteId()`
  - `connection.server_identity = mGatewayIdentity`，而 **`mGatewayIdentity` 默认取自 `mCurrentProfile.getGateway()`**（`if (mGatewayIdentity == null) mGatewayIdentity = mCurrentProfile.getGateway();`）。
- 结论：
  - 「IKEv2 使用 EAP-MSCHAPv2 用户名/密码」——**部分确认**：APK 使用 strongSwan 的 `ikev2-eap` 类型 + `connection.username/password`，EAP 具体方法（MSCHAPv2 等）由 strongSwan EAP 协商决定，APK 未显式写死算法。
  - 「Server Identity = `flow.host`」——**未验证/不成立**：APK 无 `flow.host` 字面量，`server_identity` 直接等于网关地址；除非服务器列表返回的主机名恰好是 `*.flow.host`，否则不是固定 `flow.host`。
  - 「不要把 `bewhereprojects` 当作 IKEv2 PSK」——**已确认**：APK 内 `bewhereprojects` 0 命中，IPSec 配置中也无 PSK 字段；IKEv2 profile 只有 EAP 或证书认证。

### 4.3 IPSec profile 的具体参数（动态下发）

- IPSec 的 profile **不是写死**，而是点击服务器后向服务端拉取：`https://configuredevice.com/ss.php?name=<serverName>&host=<serverHost>&username=<flowUsername>`（`VpnProfileImportActivity.onCreate`）。
- 返回 JSON（`parseProfile`）字段：
  - `uuid`、`name`、`type`（→ `VpnType.fromIdentifier`）
  - `remote.addr`（网关）、`remote.port`、`remote.id`（→ remote_id）、`remote.cert`（服务端证书）、`remote.certreq`
  - `remote.revocation.{crl,ocsp,strict}`
  - `local.id`、`local.eap_id`（EAP 身份）、`local.p12`、`local.rsa-pss`
  - `ike-proposal`、`esp-proposal`、`dns-servers`、`mtu`、`nat-keepalive`
  - `split-tunneling.{subnets,excluded,block-ipv4,block-ipv6}`、`apps`、`excluded-apps`
- 结论：IKE SA / Child SA 加密套件、DPD、MOBIKE、NAT-T、PFS、Server Identity、证书等**均由 `ss.php` 下发的 profile 决定**。
- 状态：**已确认**（下发通道与字段 schema）；**具体取值 = 未验证**（需实际请求 `ss.php` 或真机抓包，见 §13）。

### 4.4 未确认项（IKEv2）

- `ike-proposal` / `esp-proposal` 具体加密/PRF/DH 组合 —— 未验证（服务端下发）。
- DPD / MOBIKE / NAT-T / 重连机制 —— 未验证（strongSwan 默认行为，无 APK 显式覆盖）。
- 实际远端 ID / Server Identity 字符串 —— 未验证（取决于 `ss.php` 的 `remote.id` 与网关主机名）。

---

## 5. 协议入口枚举（官方 UI）

- `MainActivity.showProtocolPicker()` 硬编码（**已确认**）：
  - 显示名：`{"IPSec", "OpenVPN", "TLS HTTPS", "TLS SMTP", "SSH"}`
  - 内部值：`{"IPSec", "OpenVPN", "TLSHTTPS", "TLSSMTP", "SSH"}`
  - 默认值：`IPSec`（`SharedPreferences "vpnProtocol"`）；若系统地区为 `RU`，强制切到 `OpenVPN`（`MainActivity.onCreate`）。
- 官方 **无 WireGuard**（全量字符串 `\bWireGuard\b` 0 命中）——状态：**不支持**（需本项目新增）。

---

## 6. OpenVPN 参数

### 6.1 内核与入口

- 内核：ics-openvpn 封装 OpenVPN3（`libovpn3.so` / `libopenvpn.so`）。
- 通过 AIDL `IOpenVPNAPIService.startVPN(String config)` 启动，配置为**运行时拼接的完整 .ovpn 文本**（`OpenVPNFragment.startVpn()`，**已确认**）。

### 6.2 直连 OpenVPN 的配置模板（已确认，逐字来自 `startVpn`）

```
client
remote <primaryAddress(vpnhost)> 1194 tcp-client
dev tun
sndbuf 0
rcvbuf 0
socket-flags TCP_NODELAY
auth-user-pass
verb 1
connect-retry-max 5
connect-retry 3
resolv-retry 3
persist-key
persist-tun
<auth-user-pass>
<FlowVPN 账号 email>
<FlowVPN 账号 password>
</auth-user-pass>
<cert> ... Fort-Funston client 证书 ... </cert>
<key> ... RSA-1024 client 私钥 ... </key>
<ca> ... Fort-Funston CA ... </ca>
```

要点：
- 传输：**TCP**，`tcp-client`，默认端口 **1194**（`remote ... 1194 tcp-client`）。
- 认证：**TLS 客户端证书（内置静态 Fort-Funston client 证书 + RSA-1024 私钥 + Fort-Funston CA）+ `auth-user-pass`（FlowVPN 账号）**。
  - 该客户端证书/私钥是**全 App 共用、硬编码在代码字符串中**的（不是每用户下发）——状态：**已确认**。
- 无 `tls-auth` / `tls-crypt` 出现在生成的直连配置里（相关关键字仅存在于 ics-openvpn 通用解析器代码）。
- 状态：**已确认**（配置文本级）。是否实际连通 = **未验证**。

### 6.3 `assets/Node` 模板（备用/默认）

- `assets/Node` 内含一份 OpenVPN 模板：`remote nl.vpn.bewhere.co.uk 1194 tcp`、`management /data/data/de.blinkt.openvpn/cache/mgmtsocket unix`、Fort-Funston CA。可作为“默认/兜底节点”参考。状态：**已确认**（资源存在）。

### 6.4 OpenVPN 未确认项

- 服务端实际下发的 CA / 证书指纹、是否启用 `tls-crypt`（若服务端强制）——未验证。
- UDP 是否可用——APK 只用 TCP（`tcp-client`），UDP 未验证/未使用。

---

## 7. TLS HTTPS 参数（OpenVPN over TLS/HTTP CONNECT）

实现类：`de.blinkt.openvpn.core.TlsTunnelProxy`（**已确认**）。本质是“内置 stunnel + HTTP CONNECT 代理”。

### 7.1 调用参数（`OpenVPNFragment.startVpn`）

- 外层服务器：`SharedPreferences "tlsTunnelHost"`，缺省 = 选中节点 `vpnhost`。
- 外层端口：**固定 443**（`startTlsTunnel(addr, 443, sni, MODE_HTTP=1)`）。
- SNI：`SharedPreferences "tlsTunnelSni"`，**缺省 `www.domain.com`**（`SettingsFragment.DEFAULT_TLS_TUNNEL_SNI`）。
- OpenVPN 侧：`remote 127.0.0.1 <本地临时端口> tcp-client`（隧道代理监听在 `127.0.0.1:0` 随机端口）。

### 7.2 握手流程（`TlsTunnelProxy`，已确认）

1. 本机 `ServerSocket` 绑定 `127.0.0.1:0`，OpenVPN 连入。
2. 对外建立 `SSLSocket` 连接 `tlsTunnelHost:443`，SNI=配置值，协议限定 **TLSv1.2/1.3**。
3. 证书校验：**`TrustAllManager`（不校验证书/主机名）**——已确认。
4. 发送 HTTP 代理请求：
   `CONNECT 127.0.0.1:1194 HTTP/1.1` + `Host: 127.0.0.1:1194` + `Proxy-Connection: keep-alive`。
5. 期望响应首行 `HTTP/1.1 200` 或 `HTTP/1.0 200`，之后进入**双向裸字节转发**（TLS 内承载 OpenVPN TCP）。

- 结论：TLS HTTPS = 外层 TLS(443) + HTTP CONNECT，内层仍是 OpenVPN TCP。状态：**已确认**（实现层）。实连 = **未验证**。

---

## 8. TLS SMTP 参数（OpenVPN over TLS/伪 SMTP）

实现类：同一 `TlsTunnelProxy`，`MODE_SMTP=2`（**已确认**）。

### 8.1 调用参数（`OpenVPNFragment.startVpn`）

- 外层服务器：`tlsTunnelHost`（缺省 = 节点 host）。
- 外层端口：**固定 465**（隐式 TLS SMTP 端口；`startTlsTunnel(addr, 465, sni, MODE_SMTP=2)`）——**已确认**。
  - 注意：**不是 25 端口**，也不是 STARTTLS（不是明文 25 升级），而是**连上即 TLS（465 隐式 TLS）后再走伪 SMTP 文本**。
- SNI：`tlsTunnelSni`，缺省 `www.domain.com`。

### 8.2 握手流程（`TlsTunnelProxy.doSmtpHandshake`，已确认）

1. 同上：本机 ServerSocket ← OpenVPN；对外 SSLSocket→host:465（TrustAll，TLS1.2/1.3，SNI）。
2. 读取服务器欢迎行，期望 **220**。
3. 发送 `EHLO localhost`，期望 **250**。
4. 发送 `DATA`，期望 **354**。
5. 之后进入双向裸字节转发（伪 SMTP 正文里实际跑 OpenVPN TCP）。

- 结论：TLS SMTP = 外层 TLS(465) + 伪 SMTP 握手，内层 OpenVPN TCP。状态：**已确认**（实现层）。实连 = **未验证**。

---

## 9. SSH 参数（OpenVPN over SSH 端口转发）

实现类：`de.blinkt.openvpn.core.SshTunnelProxy`（sshj 0.40.0，**已确认**）。

### 9.1 调用参数（`OpenVPNFragment.startVpn`）

- `startSshTunnel(addr, port, username, password, targetPort)`：
  - 外层 SSH 主机：`SharedPreferences "sshTunnelHost"`，缺省 = 节点 `vpnhost`。
  - 外层 SSH 端口：`"sshTunnelPort"`，**缺省 2222**。
  - SSH 用户名：`"sshUsername"`，**缺省 = FlowVPN 账号 email**。
  - SSH 密码：`"sshPassword"`，**缺省 = FlowVPN 账号 password**。
  - 远端目标端口：`"sshTargetPort"`，**缺省 1194**。
- OpenVPN 侧：`remote 127.0.0.1 <本地临时端口> tcp-client`。

### 9.2 流程（已确认）

1. `SSHClient` 连接 `sshHost:sshPort`（超时 15s）。
2. 主机密钥校验：**`PromiscuousVerifier`（接受任意主机密钥，不校验 known_hosts）**——已确认（与提示词“不得关闭 Host Key 验证”相反，官方实现是关闭的；本项目应更严格）。
3. `authPassword(username, password)` 密码认证。
4. 本机 `ServerSocket(127.0.0.1:0)` ← OpenVPN 连入。
5. 每个本地连接 → `ssh.newDirectConnection("127.0.0.1", targetPort)`，即把字节通过 SSH 通道转发到**服务器本机 127.0.0.1:1194**（OpenVPN 服务端监听处）。
6. 双向转发。

- 结论：SSH = OpenVPN over SSH direct-tcpip 端口转发。状态：**已确认**（实现层）。实连 = **未验证**。

---

## 10. 登录接口

实现：`org.strongswan.android.data.LoginDataSource.login(email, password)`（**已确认**）。

```
POST https://01fibre.com/vpn/android/login.php?LoginDataSource&email=<URLEnc(email)>&v=<appVersionName>
Body(form): username=<email>&password=<password>
```
- 返回内容仅 `Log.d("flowVPN", ...)` 打印，登录成功与否的判断在 `LoginActivity` 侧（`Result`），未直接体现在本方法返回。
- 另有历史入口字符串：`https://01fibre.com/vpn/android/login.php?email=`（无 `LoginDataSource` 变体）。
- 状态：**已确认**（端点、方法、参数）。返回体结构与校验规则 = **未验证**。

> **2026-11 实测**：使用 `LoginViewModel` 的完整签名参数（`c/e/he/pe/ue`，含正确 RSA 加密与 ROT13 摘要）请求上述两个变体，均为 `HTTP 200 + Content-Length: 0`，UA 不影响结果；同环境 `getServers.php` 正常返回 95 个节点。结论：**该接口当前不可用，无法取得 `pe`**。
>
> 因此本项目改为在 App 内调用网页客户区 `/vpn/client/index.php`（带 10 图动物验证码），从返回 HTML 的 `id="pwdtext"` 读取 VPN 密码。该流程已在真机模拟器验证成功。

---

## 11. 节点接口（getServers）

实现：`FlowServerRepository` / `MainActivity.refreshServers()`（**已确认**）。

### 11.1 端点与主机失败切换

- 路径：`/vpn/android/getServers.php`
- 失败切换主机列表 `API_HOSTS`（依次尝试）：
  ```
  ssl3cdn.com, configuredevice.com, 01fibre.com,
  131.143.242.95, 51.178.141.165, 140.235.11.153, 51.79.87.148
  ```
  即 `https://<host>/vpn/android/getServers.php`。

### 11.2 请求参数（POST form）

| 参数 | 值 |
|---|---|
| `anydomain` | `true` |
| `ue` | `RSA_encrypt(username)` |
| `ue2` | `RSA_encrypt(username + "flowflowflowyourboat")` |
| `local` | `Locale.getDefault().toString()` |

- RSA 加密：`MainActivity.encryptByPublic()` = `RSA/ECB/PKCS1Padding`，公钥为**内置 1024-bit RSA 公钥**（字符串 `RSA_PUBLICE`，含占位干扰串，`.replaceAll` 去除后为 162 字节 SPKI DER）。状态：**已确认**（公钥已还原，见 `analysis/rsa_pub.der`）。

### 11.3 响应格式

- 返回 JSON，取字段 **`"s"`**（字符串）；`"s"` 为 **CSV**，每行：
  ```
  name,host,country,latitude,longitude
  ```
  （`FlowServerCatalog.parse`：按 `\n` 分行、`,` 分列；`host` 必需且去重；lat∈[-90,90]、lon∈[-180,180] 可选）。
- `countryCode` 由 `host` 推断：按 `.` 分割，段数>3 取第 2 段，否则取第 1 段，转大写。
  - 例：`dc1.hk.flow.host`（4 段）→ 第 2 段 `hk` → `HK`。**这与提示词给出的 `dc1.hk.flow.host / dc4.kr.flow.host / dc7.hk.flow.host` 格式吻合**。
- 原始 `"s"` 缓存到 `SharedPreferences["servers"]`，可用主机缓存到 `"serverApiHost"`。
- 状态：**已确认**（字段与解析）。**实际节点列表内容 = 未验证**（需带账号请求 getServers.php）。

### 11.4 延迟测速（ServerLatencyProbe）

- 先 `InetAddress.isReachable(1800ms)`（ICMP/系统 ping），失败再 `TCP connect host:443 (1800ms)`；测得毫秒数即延迟。状态：**已确认**。

---

## 12. 配置下发格式

| 用途 | 端点 | 形式 | 状态 |
|---|---|---|---|
| 登录 | `01fibre.com/vpn/android/login.php?LoginDataSource&email=...&v=...` | POST form `username/password` | 已确认 |
| 节点列表 | `https://<API_HOST>/vpn/android/getServers.php` | POST form → JSON `{"s": "csv"}` | 已确认 |
| IPSec profile | `https://configuredevice.com/ss.php?name=&host=&username=` | JSON（strongSwan profile schema，见 §4.3） | 已确认（端点/schema） |
| 注册/账户 | `configuredevice.com/url-in.php?in=https://www.flowvpn.com/androidRegister/?d=` ；`.../client/?email=` | 重定向包装 | 已确认（字符串） |
| 账户门户(WebView) | `https://01fibre.com/vpn/androidApp/?c=<len>&v=208&locale=<>&tz=<>&u=<username>` | 网页 | 已确认（`MainActivity.updateView`） |

---

## 13. 各协议验证情况汇总

> “已确认”= 有 APK 代码/资源直接证据；“部分确认”= 掌握部分参数；“未验证”= 无可靠证据；“不支持”= 已确认官方无此功能。

| 协议/项 | 参数/实现 | 实连验证 |
|---|---|---|
| IPSec / IKEv2（strongSwan） | 部分确认（IKEv2-EAP 类型、EAP 用户名密码、profile 由 ss.php 下发） | 未验证 |
| IKEv2 Server Identity = `flow.host` | 未验证（APK 无此字面量；= 网关地址） | — |
| IKEv2 PSK = `bewhereprojects` | 不支持/不适用（APK 无 PSK；属 L2TP/IPSec） | — |
| L2TP/IPSec | 不支持（APK 无 L2TP 实现） | — |
| OpenVPN（直连 TCP 1194） | 已确认（模板+内置 Fort-Funston 证书/CA+auth-user-pass） | 未验证 |
| TLS HTTPS（TLS 443 + HTTP CONNECT） | 已确认（实现层） | 未验证 |
| TLS SMTP（TLS 465 + 伪 SMTP） | 已确认（实现层，非 25 端口） | 未验证 |
| SSH（sshj 2222 → direct-tcpip 1194） | 已确认（实现层，PromiscuousVerifier） | 未验证 |
| WireGuard | 不支持（官方无）——本项目新增 | — |
| 登录/节点/ss.php 接口 | 已确认（端点+参数+解析） | 未验证（返回内容） |

---

## 14. 未解决的问题（需动态/真机验证）

1. `ss.php` 实际返回的 IKEv2 提案、`remote.id`/Server Identity、服务端证书 —— 需带账号请求或抓包。
2. `getServers.php` 实际节点主机名/端口（确认是否为 `dcN.cc.flow.host` 或 `*.vpn.bewhere.co.uk`）—— 需带账号请求。
3. 各协议服务端**是否真的监听** 443/465/2222/1194，及 TLS/SSH 服务端具体实现 —— 需实测。
4. 登录返回体格式与成功判定 —— 需抓包。
5. strongSwan 在 API 26–29 的可用性、以及 IKEv2 在本机网络的连通性 —— 需真机。
6. 证书固定/防抓包：APK 未见明显证书固定（登录/节点走 Volley 默认 TLS），但 `ss.php` 走默认 https —— 需实测。

---

## 15. 实现建议（供阶段三）

1. **统一 Backend 抽象**：`TunnelBackend`（connect/disconnect/status/statistics/testLatency/dispose），6 个实现：WireGuard / OpenVPN / IKEv2 / TlsHttps / TlsSmtp / SshSocksTun。
2. **OpenVPN 系（OpenVPN/TLSHTTPS/TLSSMTP/SSH）**：复用同一 OpenVPN 内核；TLSHTTPS/TLSSMTP/SSH 用小型的“本地环回隧道代理”（Java/Kotlin 原生或平台通道）承接 OpenVPN 的 `remote 127.0.0.1:<port>`，与官方架构一致。注意官方是 **TCP**，本项目建议同样默认 TCP，UDP 作为可选增强。
3. **TLS 隧道**：外层 `SSLContext("TLS")`，启用 TLS1.2/1.3；**本项目应做真正的证书/主机名校验**（官方 TrustAll 是安全缺陷，本项目改为可配置的严格校验 + 可选固定指纹），SNI 可配置（默认沿用 `www.domain.com` 仅作占位，实际以服务端为准）。
4. **SSH 隧道**：`dartssh2`（Flutter 侧）或原生 sshj；**必须开启 Host Key 校验**（记录首次指纹，TOFU）；`direct-tcpip` 到 127.0.0.1:1194。
5. **IKEv2**：Android 30+ 用系统 `Ikev2VpnProfile`（EAP 用户名密码）；26–29 明确标注“系统 API 不支持”，或研究 strongSwan 库集成（较重）。**不要**把 `bewhereprojects` 写入 IKEv2。
6. **WireGuard**：`com.wireguard.android:tunnel` + GoBackend，导入 `.conf`，私钥进 `flutter_secure_storage`。
7. **凭据**：账号/密码/私钥全部 `flutter_secure_storage`，源码零硬编码；日志脱敏。
8. **数据真实性**：速率/延迟/时长全部来自真实统计；未验证协议在 UI 明确标「未验证」，绝不伪造“已连接”。
9. **许可证**：ics-openvpn 系 GPLv2/OpenVPN3 相关义务、strongSwan GPLv2、sshj Apache-2.0、WireGuard MIT/Apache —— 在 `THIRD_PARTY_NOTICES.md` 与关于页声明。

---

## 附：关键取证文件索引（analysis/ 目录）

- `AndroidManifest.xmltree.txt`、`permissions.txt`：Manifest/权限。
- `dex_strings_all.txt`：全量 DEX 字符串（126,795 条）。
- `jadx_out/sources/…`：反编译源码。关键类：
  - `org/strongswan/android/ui/MainActivity.java`（协议选择/登录/节点刷新/公钥加密）
  - `org/strongswan/android/ui/OpenVPNFragment.java`（**OpenVPN 配置拼接 + 四种传输调度**）
  - `de/blinkt/openvpn/core/TlsTunnelProxy.java`、`SshTunnelProxy.java`（TLS/SSH 隧道实现）
  - `org/strongswan/android/data/{VpnType,FlowServer,FlowServerCatalog,FlowServerRepository,LoginDataSource,ServerLatencyProbe}.java`
  - `org/strongswan/android/ui/{VpnProfileImportActivity,ServerSelectionActivity,SettingsFragment}.java`
  - `org/strongswan/android/logic/CharonVpnService.java`（IKEv2 server_identity 逻辑）
- `base_unzip/assets/Node`：OpenVPN 备用模板。
- `rsa_pub.der`：还原的 getServers 加密公钥（1024-bit RSA SPKI）。
