# Frontier Shell (Phase 2B)

Tauri v2 + Rust transparent desktop overlay (`FrontierShell.exe`) for **FrontierOS** on **Windows 11 26H2**.

## Capabilities
- **Transparent Click-Through Overlay (`?mode=overlay`):** Fits primary monitor work area (`alwaysOnTop`, `skipTaskbar`, borderless, zero shadow). Reports live interactive DOM rects to Rust, which runs a `30ms` DPI-aware Win32 `GetCursorPos` hitbox check and toggles `set_ignore_cursor_events`.
- **Real Windows Telemetry (`sysinfo` + `GetSystemPowerStatus`):** Streams live CPU %, RAM used/8 GB, Battery % & charging state, and Network throughput every `1500ms`.
- **Weapon Wheel, Dead Eye & Arthur's Ledger:** Launches real Windows 11 apps/URIs (`wt.exe`, `explorer.exe`, default browser, `spotify:`, `ms-settings:`, `ms-screenclip:`, `LockWorkStation`, `SetSuspendState`) backed by user-editable `%APPDATA%\FrontierOS\frontier-actions.json`.
- **Global Hotkeys & System Tray:**
  - `Alt+Space` — Toggle Weapon Wheel
  - `Ctrl+Shift+D` — Toggle Dead Eye Mode
  - `Ctrl+Shift+J` — Toggle Arthur's Ledger
  - `Ctrl+Alt+Shift+R` — Kill Switch (unregisters shortcuts and exits cleanly)
  - System Tray menu: Show/Hide HUD, Toggle Foley Mute, Reload Actions Config, Quit.

## Development, Test & Build
Use `npm.cmd` / `npx.cmd` in Windows PowerShell when `.ps1` script execution is restricted:

```powershell
cd apps\frontier-shell
npm.cmd install
npm.cmd test                      # Runs src/utils/frontier.test.ts (7 tests)
npm.cmd run lint                  # TypeScript typecheck (tsc --noEmit)
npm.cmd run build                 # Production frontend bundle -> dist/
npm.cmd run tauri dev             # Launch transparent overlay dev window
npm.cmd run tauri build -- --no-bundle  # Compile release FrontierShell.exe
```

## Windows 11 GPU Pinning & Startup Setup
Run from the repository root after building `FrontierShell.exe`:

```powershell
powershell -ExecutionPolicy Bypass -File .\system\scripts\02-setup-frontiershell.ps1 -RegisterStartup
```

- Pins `FrontierShell.exe` to **Power Saving GPU (Intel Iris Xe)** in `HKCU:\Software\Microsoft\DirectX\UserGpuPreferences` (`GpuPreference=1;`).
- Optionally registers or removes (`-RemoveStartup`) a Startup shortcut.
