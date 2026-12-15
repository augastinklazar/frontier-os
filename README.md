# FrontierOS

> Production-grade, hardware-optimized **Red Dead Redemption** themed interactive OS layer for **Windows 11 26H2** (`8 GB RAM` · `Intel Iris Xe iGPU` + `NVIDIA MX330 2 GB dGPU`).

---

## 4-Layer Architecture

FrontierOS keeps Windows clean and reversible by separating visual atmosphere, interactive tooling, native shell styling, and recovery scripts into four independent layers:

```text
+-------------------------------------------------------------------------+
| Layer 4: Tactile Assets & Safety Net (system/)                          |
|   Fonts (Chinese Rocks / Hapna Slab / JetBrains Mono), Cursors,         |
|   16-cue Acoustic Foley WAVs, System Restore & Registry Kill Switch     |
+-------------------------------------------------------------------------+
| Layer 3: Native Surface Styling (system/windhawk/ & system/nilesoft/)   |
|   Windhawk (Taskbar, Start, Notifications) + Nilesoft Shell (.nss)      |
|   Zero system DLL / uxtheme patching                                    |
+-------------------------------------------------------------------------+
| Layer 2: Interactive Shell Overlay (apps/frontier-shell/)               |
|   Tauri v2 + Rust: Weapon-Wheel Launcher, Camp Telemetry HUD,           |
|   Dead Eye Focus Mode, WASAPI Auto-Muting Foley Player                  |
+-------------------------------------------------------------------------+
| Layer 1: Living Canvas (apps/frontier-wallpaper/)                       |
|   Lively Wallpaper WebGL2/HTML5: Time-of-day frontier vista,            |
|   dust motes, campfire embers, auto-pause on fullscreen & battery       |
+-------------------------------------------------------------------------+
```

Full color, typography, spring motion, and foley specifications live in [`docs/DESIGN_TOKENS.md`](docs/DESIGN_TOKENS.md).

---

## 8 GB RAM / Intel Iris Xe Optimization Rules

Every layer is engineered around a strict hardware envelope so the host stays responsive during daily work and gaming:

1. **Combined Hardware Ceiling:** `< 60 MB VRAM` (`< 38 MB` wallpaper + `< 22 MB` shell) and `< 70 MB` resident RAM across all active FrontierOS layers.
2. **iGPU Pinning (Leave MX330 Untouched):** `FrontierShell.exe` and `Lively` WebGL renderers are explicitly pinned to the **Intel Iris Xe** integrated GPU in Windows Graphics Settings so the **NVIDIA MX330 2 GB** stays `100%` free for games and GPU workloads.
3. **60 fps Active / 0 fps Paused:** Rendering halts immediately (`requestAnimationFrame` cancelled) when a fullscreen app/game is focused, the desktop is occluded, or the system switches to battery power.
4. **No Electron / No Heavy Blur:** Built with Tauri v2 (shared Edge WebView2) and Rust—no bundled Chromium. Avoid multi-pass `backdrop-filter: blur()` over animated WebGL surfaces; use opaque Charcoal Slate (`#1D1A17`) panels with crisp Burnished Brass (`#C89F5D`) borders.
5. **Compositor-Only Motion:** Animate only `transform`, `opacity`, and GPU `clip-path` masks using weighted physical springs (no bouncy SaaS easing, no layout thrash).
6. **Zero System File Patching:** Never modify `uxtheme.dll` or protected Windows binaries. All native shell tweaks use reversible userspace hooks (Windhawk + Nilesoft Shell).

---

## Phased Roadmap

| Phase | Scope | Status |
| :--- | :--- | :--- |
| **Phase 0** | Monorepo scaffold, unified design tokens (`docs/DESIGN_TOKENS.md`), Windows System Restore & registry backup (`00-backup-windows.ps1`), emergency kill switch (`99-emergency-restore.ps1`). | **Complete** |
| **Phase 1** | `frontier-wallpaper` — Lively WebGL2 frontier vista, dynamic time-of-day cycle, dust/ember particles, `livelyPropertyListener` controls, Iris Xe GPU pinning & deploy script (`01-deploy-wallpaper.ps1`). | **Complete** |
| **Phase 2** | `frontier-shell` — Tauri v2 + Rust overlay (`FrontierShell.exe`), radial weapon wheel, Camp Telemetry HUD (`JetBrains Mono`), Dead Eye focus mode, Win32 click-through, global hotkeys, system tray & `02-setup-frontiershell.ps1`. | **Complete** |
| **Phase 3** | Native Windows polish — Windhawk Taskbar/Start/Notifications/Explorer/Clock JSONs, Nilesoft Shell `.nss` context menus, custom Western cursors (`build_cursors.py`), font notes & `03-apply-native-shell.ps1`. | **Complete** |
| **Phase 4** | Tactile OS-wide sound engine — 48kHz acoustic foley pack (`build_foley_pack.py`), Rust `rodio` + `SetWinEventHook` OS foley daemon, `SHQueryUserNotificationState` + foreground-app smart auto-mute, Windows sound scheme (`04-apply-foley-scheme.ps1`). | **Complete** |

---

## Safety Net & Recovery Scripts

Run **before** installing any Phase 1–3 components (requires **Administrator** PowerShell):

```powershell
powershell -ExecutionPolicy Bypass -File .\system\scripts\00-backup-windows.ps1
```

- Enables System Protection on `C:` if disabled and creates a System Restore Point named `FrontierOS-PreInstall-Baseline`.
- Exports Themes, Personalize, DWM, Cursors, Sound Schemes, Explorer Accent/Advanced, and Desktop registry keys to `system/backups/baseline-<timestamp>/` (git-ignored).

Emergency kill switch (stops `FrontierShell.exe`, `Lively.exe`, and Windhawk, restarts `explorer.exe`, and prints baseline restore commands):

```powershell
powershell -ExecutionPolicy Bypass -File .\system\scripts\99-emergency-restore.ps1
```

---

## Monorepo Layout

```text
frontier-os/
├── docs/
│   └── DESIGN_TOKENS.md          # Palette, typography, springs, budgets, 16-cue foley spec
├── apps/
│   ├── frontier-wallpaper/       # Phase 1: Lively WebGL2 atmospheric canvas
│   └── frontier-shell/           # Phase 2: Tauri v2 + Rust interactive overlay
├── system/
│   ├── scripts/
│   │   ├── 00-backup-windows.ps1     # Pre-install System Restore + registry snapshot
│   │   ├── 01-deploy-wallpaper.ps1   # Lively install, Iris Xe pin & wallpaper zip
│   │   ├── 02-setup-frontiershell.ps1# FrontierShell Iris Xe pin & Startup shortcut
│   │   ├── 03-apply-native-shell.ps1 # Windhawk, Nilesoft Shell & Frontier cursors
│   │   ├── 04-apply-foley-scheme.ps1 # Windows acoustic foley sound scheme
│   │   └── 99-emergency-restore.ps1  # Kill switch, cursor/sound reset & Explorer restart
│   ├── windhawk/                 # Phase 3: Windhawk mod JSON exports
│   ├── nilesoft/                 # Phase 3: Nilesoft Shell .nss context menu config
│   ├── assets/
│   │   ├── fonts/                # Display, UI slab-serif, and telemetry mono fonts
│   │   ├── cursors/              # Custom Western pointer set
│   │   └── foley/                # 16 short (40-180ms) mono PCM WAV foley cues
│   └── backups/                  # Local git-ignored baseline registry snapshots
├── .gitignore
└── README.md
```
