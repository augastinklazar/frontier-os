# Frontier Wallpaper (Phase 1)

Lively Wallpaper WebGL2 / HTML5 atmospheric canvas for **FrontierOS**.

## Features
- **Dynamic Time-of-Day Cycle:** Continuous transitions across *Valentine Dawn*, *Heartlands Noon*, *New Austin Dusk*, and *Campfire Night* (local clock or manual Lively override).
- **2.5D Parallax & Campfire Embers:** Multi-layered ridge silhouettes, flickering ember particles, 2.5% film grain, and spring-damped pointer parallax.
- **Lively Wallpaper Hooks:** `livelySystemInformation` (storm intensity above 65% CPU/GPU load), `livelyAudioListener` (sub-bass reactivity), `livelyCurrentTrack` (Aged Parchment Now Playing strip), `livelyWallpaperPlaybackChanged`, and `livelyPropertyListener` (`public/LivelyProperties.json`).

## Development, Test & Build
Run from `apps/frontier-wallpaper/` (use `npm.cmd` in Windows PowerShell when `.ps1` script execution is restricted):

```powershell
cd apps\frontier-wallpaper
npm.cmd install
npm.cmd test       # Runs atmosphere.test.ts + livelyBridge.test.ts (10 tests)
npm.cmd run lint   # TypeScript typecheck (tsc --noEmit)
npm.cmd run build  # Outputs dist/ with relative ./assets/* paths for Lively
npm.cmd run preview -- --port 4173 --strictPort --host 127.0.0.1
```

Press `H` in browser preview to toggle the Studio Debug Drawer (auto-disabled inside Lively).

## Lively Wallpaper Deployment (Windows 11 26H2)
Run from the repository root after `npm.cmd run build`:

```powershell
powershell -ExecutionPolicy Bypass -File .\system\scripts\01-deploy-wallpaper.ps1
```

This script:
1. Verifies Lively Wallpaper is installed (or installs `rocksdanister.LivelyWallpaper` via `winget`).
2. Pins `Lively.exe`, `Lively.PlayerCefSharp.exe`, and `Lively.PlayerWebView2.exe` to **Power Saving GPU (Intel Iris Xe)** via `HKCU:\Software\Microsoft\DirectX\UserGpuPreferences` (`GpuPreference=1;`) so the NVIDIA MX330 remains idle.
3. Packages `apps/frontier-wallpaper/dist/*` into `apps/frontier-wallpaper/frontier-wallpaper.zip` for drag-and-drop import into Lively Wallpaper.

### Hardware Budget
- **VRAM cap:** `< 38 MB` on Intel Iris Xe (`Campfire Eco Mode` toggle available in `LivelyProperties.json`).
- **Frame rate:** `60 fps` active (`30 fps` Battery Saver toggle); `0 fps` when paused by Lively (*Fullscreen/Maximized App -> Pause* and *On Battery Power -> Pause*).
