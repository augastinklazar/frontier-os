# FrontierOS v2.0.0 — The Living Camp

> Production-grade, hardware-optimized **Red Dead Redemption** themed interactive OS layer & **2.5D Living Camp Dashboard** for **Windows 11 26H2** (`8 GB RAM` · `Intel Iris Xe iGPU` + `NVIDIA MX330 2 GB dGPU`).

---

## 4-Layer Architecture

FrontierOS keeps Windows reversible and modular by separating living atmosphere, interactive tooling, native shell restyling, and tactile audio/recovery assets into four independent layers:

```text
+-------------------------------------------------------------------------+
| Layer 4: Tactile Assets, OS Foley & Safety Net (system/)                |
|   Fonts, Revolver Cursors (.cur/.ani), 48 kHz Foley WAVs,               |
|   Windows Sound Scheme, System Restore Backup & Emergency Kill Switch   |
+-------------------------------------------------------------------------+
| Layer 3: Native Surface Styling (system/windhawk/ & system/nilesoft/)   |
|   Windhawk v2.0 XAML Themes (Floating Ink Taskbar, Explorer Nav Pane)   |
|   Engraved Leather/Brass Folder Icons (.ico) & Nilesoft Context Menu    |
+-------------------------------------------------------------------------+
| Layer 2: Interactive Shell Overlay & Living Camp (apps/frontier-shell/) |
|   Tauri v2 + Rust: Unified Single-WebView Living Camp Dashboard (Alt+C),|
|   6 Interactive Camp Stations + Real Windows CampBridge (camp.rs),      |
|   Weapon-Wheel, Corner-Hysteresis Cores HUD, Dead Eye, Arthur's Ledger, |
|   30ms Click-Through, SetWinEventHook/rodio Foley & GSMTC Auto-Ducking  |
+-------------------------------------------------------------------------+
| Layer 1: Living Canvas (apps/frontier-wallpaper/)                       |
|   Lively Wallpaper WebGL2/HTML5: Time-of-day frontier vista,            |
|   dust motes, campfire embers, auto-pause on fullscreen & battery       |
+-------------------------------------------------------------------------+
```

Full color, typography, spring motion, and foley specifications live in [`docs/DESIGN_TOKENS.md`](docs/DESIGN_TOKENS.md).

---

## Hotkey Cheat Sheet

| Shortcut | Action | Layer |
| :--- | :--- | :--- |
| `Alt + C` | Toggle **Living Camp Home Mode** (0% GPU click-through when closed) | `FrontierShell` (Global) |
| `Alt + Space` | Toggle Radial **Weapon Wheel** (Arsenal / Camp / Provisions) | `FrontierShell` (Global) |
| `Ctrl + Shift + D` | Toggle **Dead Eye** Focus Mode & Brass Pocket Watch | `FrontierShell` (Global) |
| `Ctrl + Shift + J` | Toggle **Arthur's Ledger** (Bounties, Telemetry, Camp) | `FrontierShell` (Global) |
| `Ctrl + Alt + Shift + R` | **Emergency Kill Switch** (Unregister hotkeys & exit shell) | `FrontierShell` (Global) |
| `Shift + Right-Click` | Temporarily reveal decluttered Windows 11 context items | `Nilesoft Shell` |
| `Tab` / `D` / `J` / `1-6` / `Esc` | Local Wheel, Dead Eye, Ledger, Station Quick-Open, Close Camp | `FrontierShell` |

---

## 1-Command Install, Health Check & Rollback

### 1. Dry-Run Preview (Non-Destructive)
```powershell
powershell -ExecutionPolicy Bypass -File .\system\scripts\install-frontier-os.ps1 -DryRun
```

### 2. Full Production Install (Run from Administrator PowerShell)
```powershell
powershell -ExecutionPolicy Bypass -File .\system\scripts\install-frontier-os.ps1 -RegisterStartup
```
Runs `00-backup-windows.ps1` → `01-deploy-wallpaper.ps1` → `02-setup-frontiershell.ps1` → `03-apply-native-shell.ps1` → `04-apply-foley-scheme.ps1`.

### 3. Live Health & Hardware Budget Check
```powershell
powershell -ExecutionPolicy Bypass -File .\system\scripts\verify-health.ps1
```
Verifies live RAM/CPU for `FrontierShell` + `Lively` (`<= 220 MB` combined ceiling), Intel Iris Xe GPU pinning (`GpuPreference=1;`), and active Windhawk / Nilesoft / Cursor / Sound scheme status.

### 4. Emergency Kill Switch & Rollback
```powershell
powershell -ExecutionPolicy Bypass -File .\system\scripts\99-emergency-restore.ps1
```
Stops `FrontierShell.exe`, `Lively.exe`, and Windhawk, restores default Windows cursors and sound scheme, restarts `explorer.exe`, and prints baseline registry / System Restore recovery commands.

---

## 8 GB RAM / Intel Iris Xe Optimization Rules

1. **Combined Hardware Ceiling:** `< 60 MB VRAM` (`< 38 MB` wallpaper + `< 22 MB` shell) and `< 220 MB` combined working-set ceiling (`< 70 MB` target shell footprint).
2. **iGPU Pinning (Leave MX330 Untouched):** `FrontierShell.exe`, `Lively.exe`, `Lively.PlayerCefSharp.exe`, and `Lively.PlayerWebView2.exe` are pinned to **Power Saving GPU (Intel Iris Xe)** via `HKCU:\Software\Microsoft\DirectX\UserGpuPreferences` (`GpuPreference=1;`), leaving **NVIDIA MX330 2 GB** 100% free.
3. **Automatic Campfire Eco Mode:** When running on battery (`!batteryCharging && batteryPercent <= 25`), `FrontierShell` disables film grain, pulse loops, and SVG glow filters automatically.
4. **Smart Audio Auto-Mute & Camp Ambience Ducking:** Rust `audio_guard` suppresses OS-wide foley during fullscreen apps/games (`SHQueryUserNotificationState`) or while voice/audio apps (`discord.exe`, `zoom.exe`, `teams.exe`, `obs64.exe`, `audacity.exe`, `fl64.exe`) are focused, and automatically ducks `campAmbience.ts` when Windows GSMTC detects active external media.
5. **Single-WebView 0% GPU Unmount:** Closing Camp Home Mode (`Alt+C`, `Esc`, or launching any app/folder/URL from a camp station) unmounts the Three.js WebGL canvas completely (`0%` GPU overhead) and restores 100% transparent desktop click-through.
6. **Compositor-Only Motion:** All UI animations use `transform` and `opacity` only—no layout thrash, no Electron, and zero `uxtheme.dll` patching.

---

## Phased Roadmap

| Phase | Scope | Status |
| :--- | :--- | :--- |
| **Phase 0** | Monorepo scaffold, unified design tokens (`docs/DESIGN_TOKENS.md`), Windows System Restore & registry backup (`00-backup-windows.ps1`), emergency kill switch (`99-emergency-restore.ps1`). | **Complete** |
| **Phase 1** | `frontier-wallpaper` — Lively WebGL2 frontier vista, dynamic time-of-day cycle, dust/ember particles, `livelyPropertyListener` controls, Iris Xe GPU pinning & `01-deploy-wallpaper.ps1`. | **Complete** |
| **Phase 2** | `frontier-shell` — Tauri v2 + Rust overlay (`FrontierShell.exe`), Weapon Wheel, Diegetic Cores HUD, Dead Eye watch, Arthur's Ledger, DPI-aware 30ms click-through, hotkeys, tray & `02-setup-frontiershell.ps1`. | **Complete** |
| **Phase 3** | Native Windows polish — Windhawk Taskbar/Start/Notifications/Explorer/Clock JSONs, Nilesoft Shell `.nss` context menus, custom Western `.cur`/`.ani` cursors & `03-apply-native-shell.ps1`. | **Complete** |
| **Phase 4** | Tactile OS-wide sound engine — 48 kHz acoustic foley pack, Rust `SetWinEventHook` + `rodio` engine, `SHQueryUserNotificationState` + foreground-app auto-mute & `04-apply-foley-scheme.ps1`. | **Complete** |
| **Phase 5** | Production polish & v1.0.0 release — DPI scaling audit, Automatic Campfire Eco Mode, GPU-composited motion audit, release `FrontierShell.exe`, `install-frontier-os.ps1`, and `verify-health.ps1`. | **Complete** |
| **Phase 6 (v2.0)** | **The Living Camp & Deep Native Shell** — Unified single-WebView 2.5D Camp Dashboard (`Alt+C`), 6 interactive stations backed by real Rust `camp.rs` + GSMTC media + Git/Vault scanners, engraved leather/brass folder icons, and Windhawk v2.0 Taskbar & Explorer refinements. | **Complete** |

---

## Monorepo Layout

```text
frontier-os/
├── docs/
│   └── DESIGN_TOKENS.md              # Palette, typography, springs, budgets & audio spec
├── apps/
│   ├── frontier-wallpaper/           # Phase 1: Lively WebGL2 atmospheric canvas
│   └── frontier-shell/               # Phase 2 & 4: Tauri v2 + Rust overlay & foley daemon
├── system/
│   ├── scripts/
│   │   ├── 00-backup-windows.ps1     # Pre-install System Restore + registry snapshot
│   │   ├── 01-deploy-wallpaper.ps1   # Lively install, Iris Xe pin & wallpaper zip
│   │   ├── 02-setup-frontiershell.ps1# FrontierShell Iris Xe pin & Startup shortcut
│   │   ├── 03-apply-native-shell.ps1 # Windhawk, Nilesoft Shell & Frontier cursors
│   │   ├── 04-apply-foley-scheme.ps1 # Windows acoustic foley sound scheme
│   │   ├── install-frontier-os.ps1   # Master installer (-DryRun / -SkipBackup)
│   │   ├── verify-health.ps1         # Live RAM/CPU, GPU pin & layer health verifier
│   │   └── 99-emergency-restore.ps1  # Kill switch, cursor/sound reset & Explorer restart
│   ├── windhawk/                     # Phase 3: Windhawk mod JSON presets
│   ├── nilesoft/                     # Phase 3: Nilesoft Shell .nss context menu config
│   ├── assets/
│   │   ├── fonts/                    # Display, UI slab-serif, and telemetry mono guides
│   │   ├── cursors/                  # Custom Western .cur / .ani pointer set
│   │   ├── icons/                    # Engraved leather & brass Windows folder .ico set
│   │   └── foley/                    # 48 kHz 16-bit mono PCM WAV foley cues
│   └── backups/                      # Local git-ignored baseline registry snapshots
├── .gitignore
└── README.md
```
