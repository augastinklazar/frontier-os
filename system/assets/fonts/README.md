# FrontierOS Typography Assets

FrontierOS uses three complementary typefaces defined in [`docs/DESIGN_TOKENS.md`](../../../docs/DESIGN_TOKENS.md). Install them into Windows (`Right-click -> Install for all users`) so Windhawk, Nilesoft Shell, and `FrontierShell.exe` resolve local faces with zero network font latency.

| Role | Typeface | Recommended Source | Notes |
| :--- | :--- | :--- | :--- |
| **Display** | **Chinese Rocks** | Typodermic Fonts (`chineserocks` on DaFont / Fontesk — freeware for desktop) | Used for Weapon Wheel headers, Start Menu pinned header, and Notification titles. |
| **UI / Body** | **Hapna Slab Serif** / **Crimson Pro** | **Crimson Pro** (Google Fonts / SIL OFL, free & open-source); *Hapna Slab Serif* (commercial alternative) | **Crimson Pro** is bundled via Google Fonts in `FrontierShell` and used as the default system UI face in Nilesoft & Windhawk configs. |
| **Telemetry / Mono** | **JetBrains Mono** | [jetbrains.com/lp/mono](https://www.jetbrains.com/lp/mono/) (SIL OFL, free & open-source) | Tabular numerals (`tabular-nums`) for `Taskbar Clock Customization` and Camp Telemetry HUD. |

## Quick Install (Windows 11)
1. Download **Crimson Pro** (`Regular`, `Medium`, `SemiBold`), **JetBrains Mono** (`Regular`, `Medium`), and **Chinese Rocks** (`.ttf` / `.otf`).
2. Select the font files -> Right-click -> **Install for all users** (or copy into `C:\Windows\Fonts`).
3. Restart `explorer.exe` (`powershell -ExecutionPolicy Bypass -File .\system\scripts\99-emergency-restore.ps1` or Task Manager) if Windhawk/Nilesoft do not pick up newly installed fonts immediately.
