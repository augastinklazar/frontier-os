# FrontierOS Design Tokens & Hardware Specification

Unified visual, motion, hardware, and acoustic foley contract shared across `frontier-wallpaper` (Lively WebGL2), `frontier-shell` (Tauri v2 + Rust), Windhawk, and Nilesoft Shell on **Windows 11 26H2** (8 GB RAM, Intel Iris Xe + NVIDIA MX330 2 GB).

---

## 1. Color Palette

All surfaces derive from aged paper, cast iron, gunmetal brass, and crimson wax/Dead Eye overlays. Avoid pure `#000000` or `#FFFFFF` to prevent harsh digital glare.

| Token | Name | Hex | RGB | Semantic Role & Usage Rules |
| :--- | :--- | :--- | :--- | :--- |
| `--color-ink-black` | Ink Black | `#11100E` | `17, 16, 14` | Deepest canvas backdrop, engraved ink shadow, modal scrim base (`rgba(17, 16, 14, 0.86)`). |
| `--color-charcoal-slate` | Charcoal Slate | `#1D1A17` | `29, 26, 23` | Elevated panels, taskbar, weapon wheel body, Nilesoft menus, telemetry cards. |
| `--color-aged-parchment` | Aged Parchment | `#E6D9BE` | `230, 217, 190` | Primary typography, active glyphs, ledger highlights, crisp vector strokes. |
| `--color-burnished-brass` | Burnished Brass | `#C89F5D` | `200, 159, 93` | Borders (`1px`–`1.5px`), focus rings, ornamental dividers, active sector highlights. |
| `--color-dead-eye-crimson` | Dead Eye Crimson | `#B81D24` | `184, 29, 36` | Destructive actions, critical system alerts, active Dead Eye focus state, notification badges. |
| `--color-sepia-wash` | Sepia Wash | `#A86E32` | `168, 110, 50` | Secondary warm accents, hover washes (`rgba(168, 110, 50, 0.18)`), atmospheric vignette. |

### Contrast & Surface Rules
- **Minimum text contrast:** `Aged Parchment` (`#E6D9BE`) on `Ink Black` (`#11100E`) exceeds `13.4:1` (WCAG AAA); on `Charcoal Slate` (`#1D1A17`) exceeds `11.6:1`.
- **Muted/secondary labels:** Use `Aged Parchment` at `68%` opacity (`rgba(230, 217, 190, 0.68)`) or `Burnished Brass` (`#C89F5D`) for captions and telemetry labels—never cold gray (`#888`).
- **No heavy acrylic/backdrop blur:** On Intel Iris Xe, avoid multi-pass `backdrop-filter: blur()` over animated WebGL canvases; use solid or `92%`–`95%` opaque `#1D1A17` surfaces with subtle SVG/CSS paper grain instead.

---

## 2. Typography

Three complementary typefaces separate **Frontier display headings**, **ledger/UI copy**, and **live system telemetry**.

| Role | Family | Fallback Stack | Tracking / Numerics | Usage |
| :--- | :--- | :--- | :--- | :--- |
| **Display** | `Chinese Rocks` | `'Chinese Rocks', 'Cinzel', Georgia, serif` | `uppercase`, `0.06em`–`0.12em` | Wheel sector titles, toast headers, Dead Eye banner, greeting stamp. |
| **UI / Body** | `Hapna Slab Serif` | `'Hapna Slab Serif', 'Crimson Pro', 'Rockwell', Georgia, serif` | `0.01em`–`0.02em` | Menu items, tooltips, journal notes, context menus, button labels. |
| **Editorial Alt** | `Crimson Pro` | `'Crimson Pro', Georgia, serif` | `0.005em` | Long-form ledger descriptions and fallback when Hapna Slab is absent. |
| **Telemetry** | `JetBrains Mono` | `'JetBrains Mono', 'Cascadia Mono', Consolas, monospace` | `font-variant-numeric: tabular-nums` | CPU %, RAM MB, VRAM MB, FPS, battery %, clock, hotkeys. |

### Type Scale & Asset Budget
| Token | Size | Line Height | Weight | Font Family |
| :--- | :--- | :--- | :--- | :--- |
| `--text-display-lg` | `28px` | `1.10` | `400` | `Chinese Rocks` |
| `--text-display-sm` | `18px` | `1.15` | `400` | `Chinese Rocks` |
| `--text-ui-lg` | `16px` | `1.35` | `500` | `Hapna Slab Serif` / `Crimson Pro` |
| `--text-ui-md` | `14px` | `1.40` | `400` | `Hapna Slab Serif` / `Crimson Pro` |
| `--text-ui-sm` | `12px` | `1.35` | `500` | `Hapna Slab Serif` / `Crimson Pro` |
| `--text-mono-md` | `13px` | `1.25` | `500` | `JetBrains Mono` |
| `--text-mono-sm` | `11px` | `1.20` | `400` | `JetBrains Mono` |

- **Font Subsetting:** Subset `.woff2` files for `frontier-shell` to Basic Latin + Latin-1 Supplement (`U+0020–00FF`, `< 45 KB` per face) to keep WebView2 memory under budget.

---

## 3. Motion Curves & Hardware Budget

FrontierOS motion feels like **heavy leather, cast brass, and wet ink on parchment**—weighted, damped, and deliberate. **Never use bouncy SaaS springs (no overshoot `> 1.0` on chrome).**

### Weighted Physical Springs & Easing Curves
| Motion Class | Spring (`stiffness / damping / mass`) | CSS Fallback Curve | Duration | Usage |
| :--- | :--- | :--- | :--- | :--- |
| **Weighted Unfurl** | `stiffness: 240, damping: 28, mass: 1.15` | `cubic-bezier(0.19, 1.0, 0.22, 1.0)` | `240ms` (`220–280ms`) | Weapon wheel open, drawer slide, context menu entrance. |
| **Tactile Latch** | `stiffness: 420, damping: 34, mass: 0.85` | `cubic-bezier(0.22, 0.9, 0.30, 1.0)` | `110ms` (`90–130ms`) | Sector hover snap, toggle switch, brass detent click. |
| **Fast Dismiss** | `stiffness: 360, damping: 32, mass: 0.90` | `cubic-bezier(0.4, 0.0, 0.85, 1.0)` | `160ms` (`140–180ms`) | Wheel close, toast exit, overlay dismissal. |

### Ink-Bleed Reveal Timings
Ink-bleed transitions use GPU-composited `clip-path` or pre-rendered radial alpha masks paired with subtle `opacity` (`0 -> 1`) and `scale(0.985 -> 1)`:
- **Micro-glyph reveal:** `160ms` (`--ease-tactile-latch`) — icon stamps, hotkey badges, active tick indicators.
- **Banner / card ink mask:** `320ms` (`cubic-bezier(0.16, 1.0, 0.30, 1.0)`) — notification banners, telemetry cards.
- **Dead Eye / atmospheric wash:** `480ms` (`cubic-bezier(0.25, 0.8, 0.25, 1.0)`) — full-viewport Dead Eye crimson/sepia tint and time-of-day crossfade.

### Compositor & Accessibility Constraints
- **Compositor-only properties:** Animate only `transform`, `opacity`, and GPU-accelerated `clip-path` / `mask-position`. Never animate `width`, `height`, `top`, `left`, `margin`, or `box-shadow` spread.
- **Reduced motion (`prefers-reduced-motion: reduce`):** Collapse spatial translations and spring scales to `0px`; retain `120ms` linear opacity fades only.

### Hardware Budget (Windows 11 26H2 — 8 GB RAM / Intel Iris Xe + MX330 2 GB)
| Metric | Budget Ceiling | Allocation & Enforcement |
| :--- | :--- | :--- |
| **Frame Rate** | **60 fps** active / **0 fps** paused | Wallpaper and idle shell pause rendering (`requestAnimationFrame` cancelled) when fullscreen app runs, desktop is occluded, or laptop runs on battery. |
| **VRAM** | **`< 60 MB`** combined | `< 38 MB` `frontier-wallpaper` + `< 22 MB` `frontier-shell`. Both explicitly pinned to **Intel Iris Xe** iGPU in Windows Graphics Settings; **NVIDIA MX330 2 GB** stays 100% free for games/compute. |
| **System RAM** | **`< 70 MB`** resident | `< 45 MB` `frontier-shell` (Tauri v2 + shared WebView2) + `< 25 MB` active wallpaper delta. No Electron, no Node background daemons. |
| **CPU (Idle)** | **`< 1.5%`** | Event-driven telemetry polling (`2000ms` interval, paused when HUD hidden). |

---

## 4. Audio Spec — Acoustic Foley System

### Audio Format & Pitch Rules
- **Format:** `44.1 kHz`, `16-bit`, Mono PCM `.wav` stored in `system/assets/foley/`.
- **Duration:** Strictly `40ms`–`180ms` per cue (`< 400 KB` total memory bank preloaded into Rust/WebAudio buffer).
- **Pitch Randomization:** Every cue plays with **`±4%` playback-rate jitter** (`0.96` to `1.04` uniform random) to eliminate mechanical repetition on rapid interactions.
- **Loudness Ceiling:** Normalized to `-14 LUFS` peak `-12 dBFS` default (`-6 dBFS` user override max).

### 16-Cue Foley Matrix
| # | Cue ID | Filename | Duration | Acoustic Character | Trigger Event |
| :-: | :--- | :--- | :---: | :--- | :--- |
| 01 | `foley.hover.brass` | `01-hover-brass.wav` | `45ms` | Soft dry brass brush tick | Weapon wheel sector / menu item hover |
| 02 | `foley.select.latch` | `02-select-latch.wav` | `85ms` | Crisp cylinder detent click | Primary button / sector confirm |
| 03 | `foley.back.leather` | `03-back-leather.wav` | `90ms` | Muted saddle-leather thud | Cancel, Escape, dismiss overlay |
| 04 | `foley.wheel.open` | `04-wheel-open.wav` | `140ms` | Weighted revolver cylinder spin | Radial weapon-wheel summon |
| 05 | `foley.wheel.close` | `05-wheel-close.wav` | `110ms` | Holster snap + soft cloth settle | Radial weapon-wheel release |
| 06 | `foley.wheel.notch` | `06-wheel-notch.wav` | `40ms` | Micro mechanical ratchet tick | Crossing radial sector boundary |
| 07 | `foley.drawer.unfurl` | `07-drawer-unfurl.wav` | `160ms` | Parchment unroll + light crease | Camp HUD / ledger drawer open |
| 08 | `foley.drawer.fold` | `08-drawer-fold.wav` | `130ms` | Quick paper fold + tap | Camp HUD / ledger drawer close |
| 09 | `foley.toggle.on` | `09-toggle-on.wav` | `75ms` | Brass hammer cock | Setting enabled / pin active |
| 10 | `foley.toggle.off` | `10-toggle-off.wav` | `70ms` | Hammer uncock / soft damp | Setting disabled / unpinned |
| 11 | `foley.notify.chime` | `11-notify-chime.wav` | `175ms` | Warm muted acoustic harmonic + paper | Standard toast / reminder arrival |
| 12 | `foley.alert.crimson` | `12-alert-crimson.wav` | `180ms` | Low resonant iron strike + Dead Eye swell | Critical alert / thermal or battery warning |
| 13 | `foley.journal.page` | `13-journal-page.wav` | `150ms` | Crisp heavy-stock page turn | Tab / view switch |
| 14 | `foley.stamp.copy` | `14-stamp-copy.wav` | `95ms` | Wood-handle ink stamp press | Clipboard copy / action saved |
| 15 | `foley.error.jam` | `15-error-jam.wav` | `105ms` | Dull metallic misfire click | Invalid hotkey / blocked action |
| 16 | `foley.boot.chime` | `16-boot-chime.wav` | `180ms` | Subtle spurs + warm low chord pluck | `FrontierShell.exe` ready on startup |

### Smart Auto-Mute Rules
`frontier-shell` evaluates these guards **before** playing any foley cue:
1. **Fullscreen App / Game Guard:** Query Windows `SHQueryUserNotificationState`; auto-mute if state is `QUNS_BUSY`, `QUNS_RUNNING_D3D_FULL_SCREEN`, or `QUNS_PRESENTATION_MODE`.
2. **Active Third-Party Media Duck/Mute:** Inspect Windows Audio Session API (`IAudioMeterInformation` / `IAudioSessionManager2`) for non-FrontierOS active sessions outputting audio (`peak > 0.01`); auto-mute non-critical cues (`01`–`10`, `13`–`14`) while music/video plays.
3. **Active Microphone / Call Guard:** Mute **all** foley cues when any capture session is active (prevents feedback/bleed during voice calls).
4. **Windows Focus Assist / Quiet Hours:** Respect Windows DND / Focus Assist (`WNF_SHEL_QUIET_MOMENT_SHELL_MODE_CHANGED` or user schedule); silence `11-notify-chime.wav` and ambient cues.
5. **Hover Cooldown:** Rate-limit `01-hover-brass.wav` and `06-wheel-notch.wav` with a `>= 35ms` debounce so fast pointer sweeps never stack voices.
6. **Instant Kill Toggle:** Global master mute persisted in shell config and toggleable via weapon wheel.

---

## 5. Copy-Ready Token Exports

### CSS Custom Properties (`tokens.css`)
```css
:root {
  /* Colors */
  --color-ink-black: #11100E;
  --color-charcoal-slate: #1D1A17;
  --color-aged-parchment: #E6D9BE;
  --color-burnished-brass: #C89F5D;
  --color-dead-eye-crimson: #B81D24;
  --color-sepia-wash: #A86E32;

  /* Semantic Aliases */
  --surface-canvas: var(--color-ink-black);
  --surface-panel: rgba(29, 26, 23, 0.94);
  --text-primary: var(--color-aged-parchment);
  --text-muted: rgba(230, 217, 190, 0.68);
  --border-brass: rgba(200, 159, 93, 0.55);
  --wash-hover: rgba(168, 110, 50, 0.18);
  --state-critical: var(--color-dead-eye-crimson);

  /* Typography */
  --font-display: 'Chinese Rocks', 'Cinzel', Georgia, serif;
  --font-ui: 'Hapna Slab Serif', 'Crimson Pro', 'Rockwell', Georgia, serif;
  --font-mono: 'JetBrains Mono', 'Cascadia Mono', Consolas, monospace;

  /* Motion */
  --ease-weighted-unfurl: cubic-bezier(0.19, 1, 0.22, 1);
  --ease-tactile-latch: cubic-bezier(0.22, 0.9, 0.3, 1);
  --ease-fast-dismiss: cubic-bezier(0.4, 0, 0.85, 1);
  --ease-ink-bleed: cubic-bezier(0.16, 1, 0.3, 1);

  --dur-latch: 110ms;
  --dur-dismiss: 160ms;
  --dur-unfurl: 240ms;
  --dur-ink-card: 320ms;
  --dur-dead-eye: 480ms;
}
```

### JSON Token Snippet (`tokens.json`)
```json
{
  "colors": {
    "inkBlack": "#11100E",
    "charcoalSlate": "#1D1A17",
    "agedParchment": "#E6D9BE",
    "burnishedBrass": "#C89F5D",
    "deadEyeCrimson": "#B81D24",
    "sepiaWash": "#A86E32"
  },
  "typography": {
    "display": "Chinese Rocks",
    "ui": ["Hapna Slab Serif", "Crimson Pro"],
    "telemetry": "JetBrains Mono"
  },
  "budget": {
    "targetFps": 60,
    "idleFps": 0,
    "maxVramMb": 60,
    "maxRamMb": 70
  },
  "audio": {
    "cueCount": 16,
    "durationRangeMs": [40, 180],
    "pitchJitterPct": 4
  }
}
```
