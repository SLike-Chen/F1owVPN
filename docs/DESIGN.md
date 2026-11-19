---
version: alpha
name: F1ow-mobile
description: "A calm, tactile VPN client for Android. The dashboard is one continuous dark-or-light canvas of soft 24px cards, a single breathing connection blob, and two live traffic tiles whose figures never change width. Motion is short, springy and purposeful: press, morph, count, settle. Nothing bounces for decoration alone."

colors:
  accent: "seeded from the user's Material You wallpaper"
  connected: "#2FBF71"
  warning: "#F5A524"
  danger: "#EF5350"
  upload: "#4C8DFF"
  download: "#2FBF71"
  dark-canvas: "#0B0D12"
  dark-surface: "#14181F"
  dark-field: "#1D232C"
  light-canvas: "#F5F6FA"
  light-surface: "#FFFFFF"
  hairline-dark: "rgba(255,255,255,0.07)"
  hairline-light: "rgba(0,0,0,0.08)"

typography:
  brand:
    fontSize: 22
    fontWeight: 900
    letterSpacing: -0.4
  status:
    fontSize: 11.5
    fontWeight: 700
    letterSpacing: 0.2
  node-title:
    fontSize: 13
    fontWeight: 700
  figure:
    fontSize: 26
    fontWeight: 800
    letterSpacing: -0.8
    fontFeature: "tnum"
  unit:
    fontSize: 11
    fontWeight: 600
  caption:
    fontSize: 10.5
    fontWeight: 500
  section-title:
    fontSize: 15
    fontWeight: 800

geometry:
  card-radius: 24
  block-radius: 18
  chip-radius: 12
  page-padding: 18
  card-padding: 16
  gap: 12
  hero-button: 184
  bottom-bar-height: 62

motion:
  fast: 150ms
  normal: 260ms
  slow: 420ms
  figure: 620ms
  enter-curve: easeOutCubic
  spring-curve: easeOutBack
  press-scale: 0.94-0.97

components:
  card:
    background: dark-surface / light-surface
    border: 1px hairline
    shadow: "0 8 22 rgba(17,24,39,0.05)"
    behavior: "tap → spring press to 0.97, release with easeOutBack"
  status-pill:
    shape: full pill
    content: "pulsing dot + label, tinted 10% with the status colour"
  connect-button:
    idle: "circle"
    connected: "nine-lobed cookie, morph 760ms"
    busy: "three-arc rotating track"
    glow: "status colour at 20-40% alpha, breathing 3.6s"
  speed-tile:
    layout: "label row, 26px figure, total, sparkline bleeding to the bottom edge"
    figure: "always one decimal, tabular figures, 620ms count animation"
    chart: "48 one-second samples, colour gradient fill, newest point dot"
  node-tile:
    layout: "flag 38, name + host, delay pill, chevron"
    surface: "one tone above the card"
  bottom-bar:
    layout: "floating 62px bar, 22px radius, four equal items"
    selection: "44x26 tinted pill behind the icon, label turns primary"

rules:
  - "One accent per screen. Status colour only appears on the connection action and its pill."
  - "Every number that ticks uses tabular figures and a fixed precision."
  - "Cards are never nested more than one level deep."
  - "Do not animate more than two properties on the same element."
  - "Respect reduced-motion: state must remain legible without animation."
  - "Chinese labels stay short; secondary text is 10.5-11.5px and muted."
---

# F1ow Design System

F1ow is a FlowVPN client. It should feel like a finished native app: one
obvious action, honest live figures, and quiet surfaces that get out of the
way. The reference point is FlClash 0.9.3's restraint — not its code.

## Hierarchy

1. Connection state and the connect action.
2. Live upload / download figures.
3. Current node and protocol.
4. Account, settings, logs.

## Dashboard

- Header: 42px brand tile, wordmark, account line, one circular settings action.
- Hero card: status pill and protocol chip on top, 184px morphing blob in the
  middle, message line, then a node tile pinned to the bottom.
- Speed row: two equal cards, 148px tall, 12px apart. The sparkline is part of
  the card background, so the tile never grows when traffic arrives.
- Footer: one muted trust line. No buttons.

## Surfaces

Dark mode uses `#0B0D12` for the canvas and `#14181F` for cards. Light mode
uses `#F5F6FA` and pure white. Borders carry the edge in dark mode; shadows
carry it in light mode. Never use pure black or pure grey.

## Motion

Motion communicates state, not decoration:

- Press: 150ms to 0.94-0.97, release on `easeOutBack` in 260ms.
- Connect: circle morphs to a nine-lobed cookie in 760ms, burst ring 760ms.
- Figures: 620ms count to the new value; never snap.
- Lists: 260ms fade + 12px slide.
- Status changes: 260ms fade + 0.88→1 scale.

## Copy

Use short Chinese labels. Prefer "已连接 / 未连接 / 正在连接" over sentences.
Explain only when the user must act: "需要网页验证", "未选择节点".
