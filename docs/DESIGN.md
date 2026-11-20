---
version: 0.2
name: F1ow-mobile
description: "A quiet iOS-style VPN client for Android. Inset grouped surfaces, one system-blue accent, a single large connection action and two live traffic tiles. Motion is short and physical: press, morph, count, settle. No decorative colour themes."

colors:
  accent: "#007AFF light / #0A84FF dark"
  connected: "#34C759"
  warning: "#FF9F0A"
  danger: "#FF3B30"
  canvas-light: "#F2F2F7"
  canvas-dark: "#000000"
  surface-light: "#FFFFFF"
  surface-dark: "#1C1C1E"
  field-light: "#EFEFF4"
  field-dark: "#2C2C2E"
  separator-light: "rgba(60,60,67,0.14)"
  separator-dark: "rgba(84,84,88,0.60)"

typography:
  large-title: "30 / w700 / -0.6 tracking"
  section-caption: "12.5 / w600 / muted"
  row-title: "15.5 / w500 / -0.2 tracking"
  row-subtitle: "12 / regular / muted"
  figure: "26 / w800 / tabular"
  caption: "11.5 / regular / muted"

geometry:
  card-radius: 22
  control-radius: 14
  chip-radius: 10
  page-gutter: 18
  row-padding: "16 / 12"
  hero-button: 184
  bottom-bar: "64 tall, 26 radius, blurred"

motion:
  fast: 140ms
  normal: 240ms
  slow: 380ms
  figure: 560ms
  enter: easeOutCubic
  spring: easeOutBack
  press-scale: "0.94-0.97"

components:
  grouped-list:
    background: surface
    divider: "0.6px hairline, inset 16"
    behaviour: "rows are 46-56 tall; chevron only when navigable"
  bottom-bar:
    layout: "3 equal items: 首页 / 节点 / 设置"
    surface: "82% card colour over a 22px backdrop blur"
    selection: "tinted rounded pill slides between items"
  segmented-control:
    track: field colour, 10 radius
    thumb: "white (dark: #636366), slides in 240ms"
  connect-button:
    idle: "blue circle"
    connected: "nine-lobed cookie, 760ms morph"
    busy: "three-arc rotating track"
    glow: "only while busy or connected"
  speed-tile:
    layout: "label, fixed-width figure, total, sparkline to the bottom edge"
    figure: "always one decimal, tabular figures, 560ms count"
  node-row:
    layout: "34 flag, Chinese name, latency pill, star"
    actions: "tap selects, star pins, long-press flag favourites the region"
    sorting: "latency ascending after a full probe; unmeasured rows sink"

rules:
  - "One accent: system blue. Status colours appear only on status and traffic."
  - "Light and dark only — no theme picker, no wallpaper colour extraction."
  - "Numbers that tick use tabular figures and a fixed precision."
  - "Cards never nest more than one level deep."
  - "Never animate more than two properties on one element."
  - "Chinese labels stay short; secondary text is muted and 11.5-12px."
---

# F1ow Design System

F1ow is a FlowVPN client. It should feel like a finished iOS app that happens
to run on Android: large titles, inset grouped lists, hairline separators, a
single blue accent and one obvious action.

## Information architecture

1. 首页 — connection state, connect action, live upload/download, recent activity.
2. 节点 — searchable flat node list; favourites pinned; latency sorting.
3. 设置 — account, configuration import, logs, appearance, protocol status.

Configuration and logs are pushed pages from settings, not tab destinations.

## Surfaces

Light: `#F2F2F7` canvas, white cards, almost no shadow.
Dark: pure black canvas, `#1C1C1E` cards, no shadows — contrast carries depth.
Hairline separators replace borders inside grouped lists.

## Nodes

The list is flat by node, not grouped by country. Rows show the flag, the
Chinese node name, a latency pill and a star; hosts are never shown. Favourites
live in their own pinned section. A full latency probe automatically switches
the list to latency order; the sort chip can switch back.

## Motion

- Press: 140ms to 0.94-0.97, release on `easeOutBack`.
- Connect: circle morphs to a nine-lobed cookie in 760ms; success ring.
- Figures: 560ms count to the new value.
- Tabs: 240ms cross-fade plus a 1.2% vertical settle.
- Segmented control: thumb slides in 240ms with `easeOutCubic`.

## Copy

Short Chinese labels. Prefer "已连接 / 未连接 / 正在连接" over sentences.
Explain only when the user must act: "需要网页验证", "未选择节点".
