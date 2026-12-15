# Frontier Shell (Phase 2)

Tauri v2 + Rust lightweight interactive desktop overlay (`FrontierShell.exe`) for **FrontierOS**.

## Planned Capabilities
- **Radial Weapon-Wheel Launcher:** Weighted spring radial menu triggered by global hotkey (`Alt+Space` / customizable), launching pinned apps, tools, and system actions.
- **Camp Telemetry HUD:** Tabular-numeric (`JetBrains Mono`) live CPU, RAM, VRAM, battery, and clock ledger rendered with zero layout thrash.
- **Dead Eye Focus Mode:** Instant desktop dimming / sepia-crimson vignette + focus timer & DND toggle.
- **Acoustic Foley Engine:** Preloaded 16-cue WAV audio bank (40–180 ms, ±4% pitch randomization) with WASAPI media-ducking and fullscreen auto-mute.

## Architecture & Hardware Budget
- **Window model:** Click-through transparent WebView2 overlay (`WS_EX_TRANSPARENT` / `WS_EX_LAYERED` toggleable on hotkey).
- **RAM cap:** `< 45 MB` resident footprint (shared WebView2 runtime, no Electron).
- **VRAM cap:** `< 22 MB` (compositor-only `transform` / `opacity` animations).

> Status: Placeholder scaffold (Phase 0). Implementation begins in Phase 2.
