# Windhawk XAML Theme Pack (Phase 3)

Modular JSON theme presets styled with **FrontierOS** tokens (`#11100E` Ink Black, `#1D1A17` Charcoal Slate, `#E6D9BE` Aged Parchment, `#C89F5D` Burnished Brass, `#B81D24` Dead Eye Crimson) for **Windows 11 26H2**.

## Mod Mapping

| Preset File | Windhawk Mod Name | Mod ID |
| :--- | :--- | :--- |
| [`taskbar-clock-frontier.json`](taskbar-clock-frontier.json) | Taskbar Clock Customization | `taskbar-clock-customization` |
| [`notifications-frontier.json`](notifications-frontier.json) | Windows 11 Notification Center Styler | `windows-11-notification-center-styler` |
| [`taskbar-frontier.json`](taskbar-frontier.json) | Windows 11 Taskbar Styler | `windows-11-taskbar-styler` |
| [`start-menu-frontier.json`](start-menu-frontier.json) | Windows 11 Start Menu Styler | `windows-11-start-menu-styler` |
| [`explorer-frontier.json`](explorer-frontier.json) | Windows 11 File Explorer Styler | `windows-11-file-explorer-styler` |

## Windows 11 26H2 Safety Order (Enable One Mod at a Time)
Windows 11 26H2 periodically updates XAML visual trees. Always install and enable these mods **one by one**, verifying Explorer stability after each step:

1. **Taskbar Clock Customization** -> Open mod -> **Settings** -> paste `taskbar-clock-frontier.json` -> Save.
2. **Windows 11 Notification Center Styler** -> **Advanced** -> **Mod settings** -> paste `notifications-frontier.json` -> Save.
3. **Windows 11 Taskbar Styler** -> **Advanced** -> **Mod settings** -> paste `taskbar-frontier.json` -> Save.
4. **Windows 11 Start Menu Styler** -> **Advanced** -> **Mod settings** -> paste `start-menu-frontier.json` -> Save.
5. **Windows 11 File Explorer Styler** -> **Advanced** -> **Mod settings** -> paste `explorer-frontier.json` -> Save.

## Safety & Rollback
- **Zero system DLL / `uxtheme` patching.** All tweaks run through reversible userspace Windhawk hooks.
- If Explorer ever freezes or visually misbehaves, run:
  ```powershell
  powershell -ExecutionPolicy Bypass -File .\system\scripts\99-emergency-restore.ps1
  ```
