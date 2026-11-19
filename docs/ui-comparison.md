# 视觉对比说明 · docs/ui-comparison.md

参考对象：FlClash v0.9.3（https://github.com/chen08209/FlClash ，Tag v0.9.3）。
本项目仅作**视觉与交互参考**，所有组件用 Flutter 从零重写，未复制任何 FlClash Dart 源文件，未 Fork，未引入 prue_ui 插件源码。

> 说明：本文件为文字版对比；真机截图待阶段四补充（当前无真机验证，见 testing-report.md）。

| FlClash v0.9.3 视觉元素 | 参考要点 | 本项目对应实现 | 是否复制代码 |
|---|---|---|---|
| 底部四页签导航（views/navigation.dart） | 图标+文字、选中态清晰、切换无闪烁 | `lib/navigation/root_scaffold.dart`：`NavigationBar` + `IndexedStack` | 否（独立实现） |
| 延迟配色（lib/ui/delay_color.dart） | 低绿/中黄/高红/未测灰 | `lib/models/node.dart` 的 `DelayBucket` + `lib/widgets/delay_indicator.dart` | 否 |
| 大圆形连接按钮 + 流光/呼吸动效 | 连接态外圈流光、轻微呼吸 | `lib/widgets/connect_button.dart`：AnimationController 脉动 + 渐变球 + 光晕 | 否 |
| 速率指示（上/下/时长） | 三栏指标 | `lib/widgets/speed_indicator.dart`；数据来自真实统计（当前未连接显示 0） | 否 |
| 当前节点卡片 | 国家/节点/Host/协议/延迟/状态 | `lib/widgets/current_node_card.dart` | 否 |
| 节点按国家分组折叠 | ExpansionTile 分组 | `lib/views/nodes/nodes_view.dart`：按 country 分组 + 搜索 + 长按测速 | 否 |
| Material You 主题 + 连续圆角 | 大圆角 20、Material You | `lib/core/theme/app_theme.dart`：`ColorScheme.fromSeed` + `dynamic_color` + `BorderRadius.circular(20)` | 否 |
| 深色为主 | 深色优先 | 默认 `ThemeMode.system`，深色背景 `#0E1116` | 否 |

## 主要视觉差异

- 本项目徽标/字体沿用系统字体，未使用 FlClash 的自定义品牌资源。
- 代码字体、国旗：本项目当前用国家代码徽标占位（官方用 PNG 旗帜资源），后续可替换为真实旗帜资源。
- 动效强度刻意收敛（呼吸幅度 2%），避免过度动画。

## 独立实现声明

所有 `lib/views`、`lib/widgets`、`lib/navigation` 组件均为本项目原创，仅参考 FlClash 的布局理念与交互方式。

## 实际运行截图（Flutter Web 构建，与本项目 Android UI 同一份 Dart 代码）

![FlowVPN 仪表盘截图](screenshot_web.png)

- 说明：使用 `flutter build web --release` 在无 Gradle 的本机成功编译，并用无头 Edge 截取真实运行画面（430×900 @2x）。
- 截图中可见：FlClash 风格的大圆连接按钮、上传/下载/时长三栏、协议卡片（IPSec/IKEv2 · 未验证）、当前节点卡（香港 DC1 · dc1.hk.flow.host）、以及「实现阶段（诚实标注）」——TLS HTTPS/TLS SMTP/SSH 标「传输已实现」，WireGuard/OpenVPN/IKEv2 标「内核/系统API 待接入」。
- Android APK 构建仍受沙箱 Gradle 下载限制（见 testing-report），但同一 Dart UI 已通过 Web 构建 + 真实渲染验证。
