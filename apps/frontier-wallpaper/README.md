# Frontier Wallpaper (Phase 1)

Lively Wallpaper WebGL2 / HTML5 atmospheric canvas for **FrontierOS**.

## Planned Capabilities
- Real-time Red Dead Redemption-inspired frontier vista with dynamic time-of-day cycle (dawn, high noon, dusk, night campfire).
- Subtle volumetric dust motes, drifting ember sparks, and parallax silhouette layers driven by mouse/idle drift.
- `livelyPropertyListener(name, val)` contract for live tuning of time-of-day, fog density, ember intensity, and Dead Eye tint.

## Hardware Budget & Rules
- **VRAM cap:** `< 38 MB` (pinned to **Intel Iris Xe** iGPU via Windows Graphics Settings; leaves NVIDIA MX330 2 GB untouched).
- **Frame rate:** 60 fps active; **0 fps** auto-paused when occluded, fullscreen app/game focused, or running on battery power.
- **No heavy post-processing:** Pre-baked LUTs and single-pass shaders only; max `1024x1024` compressed textures.

> Status: Placeholder scaffold (Phase 0). Implementation begins in Phase 1.
